/**
 * SPDX-FileCopyrightText: Copyright © 2026 technosf <https://github.com/technosf>
 *
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * @file StreamRecorder.vala
 *
 * @brief Records the bytes a station sends, as they arrive on the player's own connection, one file per track.
 */

using Gst;

namespace Tuner.Ext
{
    /**
     * @brief Writes a stream to files, from a probe on the player's network source: one connection, no re-encoding.
     *
     * Shoutcast/Icecast servers interleave title metadata with the audio (every `metadata-interval` bytes a length
     * byte, then that many 16-byte blocks of text). The recorder follows that from the first byte of the stream, so
     * the probe is on the source from the start, recording or not; only the audio goes into the files.
     *
     * MP3 and AAC (ADTS) are frames that stand on their own, so a new file starts at each track change, at the next
     * frame. Ogg and FLAC need their headers at the start of a file, so they are recorded as one file. A playlist
     * (HLS) cannot be recorded this way: the recording stops with an error.
     *
     * `feed` runs on GStreamer's streaming thread; everything else on the main loop. A mutex keeps them apart.
     */
    public class StreamRecorder : GLib.Object
    {
        /** @brief Where the stream is in the ICY layout: audio, the metadata length byte, or the metadata itself */
        private enum Icy { AUDIO, LENGTH, META }

        /** @brief The recording ended by itself (an error, or a stream that cannot be recorded). On the main loop */
        public signal void stopped_sig (string error);

        /** @brief Keeps the streaming thread and the main loop apart */
        private GLib.Mutex _lock = GLib.Mutex ();

        // The stream: metadata layout, followed from its first byte
        private int _metaint = -1;          // -1: not known yet; 0: no interleaved metadata
        /** @brief Where in the ICY layout the next byte is */
        private Icy _icy = Icy.AUDIO;
        private int _left = 0;              // bytes left in the current audio run or metadata block

        // The recording
        private bool _recording = false;
        /** @brief The folder the files go in */
        private string _folder = "";
        /** @brief The station's name, the start of each file name */
        private string _station = "";
        /** @brief The track title, for the next file's name */
        private string _title = "";
        /** @brief The file being written, or null */
        private GLib.FileOutputStream? _out = null;
        private string? _format = null;     // "mp3", "aac", "ogg", "flac", or null until seen
        private bool _split = false;        // close the file at the next frame (the track changed)


        /** @brief A new stream starts (the player made a new connection): follow its layout from the start. */
        public void reset_stream ()
        {
            _lock.lock ();
            _metaint = -1;
            _icy = Icy.AUDIO;
            _left = 0;
            _lock.unlock ();
        } // reset_stream


        /** @brief True while recording */
        public bool is_recording
        {
            get
            {
                _lock.lock ();
                bool recording = _recording;
                _lock.unlock ();
                return recording;
            }
        } // is_recording


        /** @brief Starts recording into the folder; the first file opens with the next audio. */
        public void start (string folder, string station, string? title)
        {
            _lock.lock ();
            close_file ();
            _folder = folder;
            _station = station;
            _title = title != null ? title.strip () : "";
            _format = null;
            _split = false;
            _recording = true;
            _lock.unlock ();
        } // start


        /** @brief Stops recording and closes the file. */
        public void stop ()
        {
            _lock.lock ();
            _recording = false;
            close_file ();
            _lock.unlock ();
        } // stop


        /** @brief The track title changed: a new file starts at the next frame (MP3 and AAC). */
        public void track (string? title)
        {
            var text = title != null ? title.strip () : "";
            _lock.lock ();
            if (text != _title)
            {
                _title = text;
                if (_recording && _out != null && (_format == "mp3" || _format == "aac"))
                    _split = true;
            }
            _lock.unlock ();
        } // track


        /** @brief Bytes from the network source, on the streaming thread. */
        public void feed (uint8[] data, Gst.Caps? caps)
        {
            _lock.lock ();
            if (_metaint < 0)
            {
                _metaint = 0;
                if (caps != null && caps.get_size () > 0)
                {
                    unowned Gst.Structure s = caps.get_structure (0);
                    int interval = 0;
                    if (s.get_name () == "application/x-icy" && s.get_int ("metadata-interval", out interval) && interval > 0)
                        _metaint = interval;
                }
                _icy = Icy.AUDIO;
                _left = _metaint;
            } // if (_metaint < 0)

            if (_metaint == 0)
                write_audio (data, 0, data.length);
            else
            {
                int i = 0;
                while (i < data.length)
                {
                    switch (_icy)
                    {
                        case Icy.AUDIO:
                            int run = int.min (_left, data.length - i);
                            write_audio (data, i, run);
                            i += run;
                            _left -= run;
                            if (_left == 0)
                                _icy = Icy.LENGTH;
                            break;
                        case Icy.LENGTH:
                            _left = data[i++] * 16;
                            if (_left > 0)
                                _icy = Icy.META;
                            else
                            {
                                _icy = Icy.AUDIO;
                                _left = _metaint;
                            }
                            break;
                        case Icy.META:
                            int skip = int.min (_left, data.length - i);
                            i += skip;
                            _left -= skip;
                            if (_left == 0)
                            {
                                _icy = Icy.AUDIO;
                                _left = _metaint;
                            }
                            break;
                    } // switch (_icy)
                } // while (i < data.length)
            } // 
            _lock.unlock ();
        } // feed


        // ------------------------------------------------------------
        // Writing (the lock is held)
        // ------------------------------------------------------------

        /**
         * @brief Writes audio to the file, opening a new one at the first frame when there is none or the track changed.
         *
         * @param data The bytes
         * @param start Where the audio starts in them
         * @param length How many bytes of audio
         */
        private void write_audio (uint8[] data, int start, int length)
        {
            if (!_recording || length <= 0)
                return;

            if (_format == null)
            {
                _format = detect (data, start, length);
                if (_format == "playlist")
                {
                    fail (_("This station sends a playlist, which cannot be recorded"));
                    return;
                } // if (_format == "playlist")
            } // if (_format == null)

            // A file starts at a frame: at the start, and at a track change (MP3 and AAC)
            if (_out == null || _split)
            {
                int from = start;
                if (_format == "mp3" || _format == "aac")
                {
                    from = find_frame (data, start, length, _format);
                    if (from < 0)
                    {
                        if (_out != null)
                            write_bytes (data, start, length);     // the old track goes on until the next frame
                        return;
                    } // if (from < 0)
                } // if (_format == "mp3" || _format == "aac")
                if (_out != null)
                    write_bytes (data, start, from - start);
                close_file ();
                _split = false;
                if (!open_file ())
                    return;
                length -= from - start;
                start = from;
            } // if (_out == null || _split)
            write_bytes (data, start, length);
        } // write_audio


        /**
         * @brief Writes bytes to the file; a failure stops the recording.
         *
         * @param data The bytes
         * @param start Where to start
         * @param length How many
         */
        private void write_bytes (uint8[] data, int start, int length)
        {
            if (_out == null || length <= 0)
                return;
            try
            {
                size_t written;
                _out.write_all (data[start:start + length], out written);
            }
            catch (GLib.Error e)
            {
                // TRANSLATORS: %s is the error from the system, such as "No space left on device"
                fail (_("Recording stopped: %s").printf (e.message));
            }
        } // write_bytes


        /**
         * @brief Opens a new file, named after the station, the title and the time.
         *
         * @return True if it opened
         */
        private bool open_file ()
        {
            string ext = _format != null && _format != "unknown" ? _format : "stream";
            var parts = new string[] { clean (_station) };
            if (_title != "")
                parts += clean (_title);
            parts += new GLib.DateTime.now_local ().format ("%Y-%m-%dT%H%M%S");
            var name = string.joinv (" - ", parts) + "." + ext;
            try
            {
                _out = GLib.File.new_build_filename (_folder, name).create (GLib.FileCreateFlags.NONE);
                return true;
            }
            catch (GLib.Error e)
            {
                // TRANSLATORS: The first %s is the recording folder, the second the error from the system
                fail (_("Cannot record to %s: %s").printf (_folder, e.message));
                return false;
            }
        } // open_file


        /** @brief Closes the file, if one is open */
        private void close_file ()
        {
            if (_out == null)
                return;
            try
            {
                _out.close ();
            }
            catch (GLib.Error e)
            {
                warning ("StreamRecorder: closing the file: %s", e.message);
            }
            _out = null;
        } // close_file


        /**
         * @brief Stops the recording and tells listeners why, on the main loop.
         *
         * @param error Why
         */
        private void fail (string error)
        {
            _recording = false;
            close_file ();
            Idle.add (() => { stopped_sig (error); return Source.REMOVE; });
        } // fail


        // ------------------------------------------------------------
        // Helpers
        // ------------------------------------------------------------

        /** @brief What the audio is, from its first bytes. */
        private static string detect (uint8[] data, int start, int length)
        {
            if (length >= 4)
            {
                if (data[start] == 'O' && data[start + 1] == 'g' && data[start + 2] == 'g' && data[start + 3] == 'S')
                    return "ogg";
                if (data[start] == 'f' && data[start + 1] == 'L' && data[start + 2] == 'a' && data[start + 3] == 'C')
                    return "flac";
                if (data[start] == '#' || data[start] == '<' || data[start] == '[')
                    return "playlist";      // #EXTM3U, an XML playlist or a .pls
            }
            int frame = find_frame (data, start, length, "mp3");
            if (frame >= 0)
                return (data[frame + 1] & 0x06) == 0 ? "aac" : "mp3";
            return "unknown";
        } // detect


        /** @brief The first frame start: an 11-bit sync; ADTS (AAC) has layer 00, MP3 does not. -1 if none */
        private static int find_frame (uint8[] data, int start, int length, string format)
        {
            for (int i = start; i < start + length - 1; i++)
            {
                if (data[i] != 0xFF || (data[i + 1] & 0xE0) != 0xE0)
                    continue;
                bool adts = (data[i + 1] & 0xF6) == 0xF0;
                bool mp3 = (data[i + 1] & 0x06) != 0 && (data[i + 1] & 0x18) != 0x08;
                if ((format == "aac" && adts) || (format == "mp3" && (mp3 || adts)))
                    return i;
            }
            return -1;
        } // find_frame


        /** @brief A file name part: no path separators or control characters, at most 100 characters. */
        private static string clean (string text)
        {
            var builder = new StringBuilder ();
            unichar c;
            int index = 0;
            int count = 0;
            while (text.get_next_char (ref index, out c) && count < 100)
            {
                builder.append_unichar (c == '/' || c == '\\' || c.iscntrl () ? '_' : c);
                count++;
            }
            var result = builder.str.strip ();
            return result != "" ? result : "Tuner";
        } // clean
    } // StreamRecorder
} // Tuner.Ext
