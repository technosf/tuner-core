/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText: 2020-2022 Louis Brauer <louis@brauer.family>
 */


/**
 * @brief D-Bus binding for the MPRIS org.mpris.MediaPlayer2.Player interface.
 */
[DBus (name = "org.mpris.MediaPlayer2.Player", timeout = 120000)]
public interface Tuner.Services.DBus.IMediaPlayer2Player : GLib.Object {

	/** @brief Skips to the next track: in Tuner, the jukebox shuffles to another station */
	[DBus (name = "Next")]
	public abstract void next() throws DBusError, IOError;

	/** @brief Skips to the previous track: in Tuner, the station played before */
	[DBus (name = "Previous")]
	public abstract void previous() throws DBusError, IOError;

	/** @brief Pauses playback: a radio stream stops */
	[DBus (name = "Pause")]
	public abstract void pause() throws DBusError, IOError;

	/** @brief Plays if stopped, stops if playing */
	[DBus (name = "PlayPause")]
	public abstract void play_pause() throws DBusError, IOError;

	/** @brief Stops playback */
	[DBus (name = "Stop")]
	public abstract void stop() throws DBusError, IOError;

	/** @brief Starts playback */
	[DBus (name = "Play")]
	public abstract void play() throws DBusError, IOError;

	/**
	 * @brief Seeks by an offset; streams cannot seek.
	 *
	 * @param Offset The offset, in microseconds
	 */
	[DBus (name = "Seek")]
	public abstract void seek(int64 Offset) throws DBusError, IOError;

	/**
	 * @brief Sets the playback position; streams cannot seek.
	 *
	 * @param TrackId The track
	 * @param Position The position, in microseconds
	 */
	[DBus (name = "SetPosition")]
	public abstract void set_position(ObjectPath TrackId, int64 Position) throws DBusError, IOError;

	/**
	 * @brief Opens a URI to play.
	 *
	 * @param Uri The URI
	 */
	[DBus (name = "OpenUri")]
	public abstract void open_uri(string Uri) throws DBusError, IOError;

	/**
	 * @brief Emitted when the position jumps.
	 *
	 * @param Position The new position, in microseconds
	 */
	[DBus (name = "Seeked")]
	public signal void seeked(int64 Position);

	/** @brief Playing, Paused or Stopped */
	[DBus (name = "PlaybackStatus")]
	public abstract string playback_status { owned get; }

	/** @brief The loop mode: None, Track or Playlist */
	[DBus (name = "LoopStatus")]
	public abstract string loop_status { owned get; }

	/** @brief The playback rate */
	[DBus (name = "Rate")]
	public abstract double rate {  get; set; }

	/** @brief Whether the next track is picked at random: in Tuner, the jukebox is on */
	[DBus (name = "Shuffle")]
	public abstract bool shuffle {  get; }

	/** @brief The track's metadata: title, artist, art URL and track id */
	[DBus (name = "Metadata")]
	public abstract HashTable<string, Variant>? metadata { owned get; }

	/** @brief The volume, 0.0 to 1.0 */
	[DBus (name = "Volume")]
	public abstract double volume {  get; set; }

	/** @brief The playback position, in microseconds */
	[DBus (name = "Position")]
	public abstract int64 position {
	    get;
	}

	/** @brief The slowest playback rate */
	[DBus (name = "MinimumRate")]
	public abstract double minimum_rate {  get; }

	/** @brief The fastest playback rate */
	[DBus (name = "MaximumRate")]
	public abstract double maximum_rate {  get; }

	/** @brief Whether Next does anything */
	[DBus (name = "CanGoNext")]
	public abstract bool can_go_next {  get; }

	/** @brief Whether Previous does anything */
	[DBus (name = "CanGoPrevious")]
	public abstract bool can_go_previous {  get; }

	/** @brief Whether Play does anything */
	[DBus (name = "CanPlay")]
	public abstract bool can_play {  get; }

	/** @brief Whether Pause does anything */
	[DBus (name = "CanPause")]
	public abstract bool can_pause {  get; }

	/** @brief Whether the position can be changed */
	[DBus (name = "CanSeek")]
	public abstract bool can_seek {  get; }

	/** @brief Whether the player can be controlled at all */
	[DBus (name = "CanControl")]
	public abstract bool can_control {  get; }
}

/**
 * @brief D-Bus binding for the MPRIS org.mpris.MediaPlayer2 root interface.
 */
[DBus (name = "org.mpris.MediaPlayer2", timeout = 120000)]
public interface Tuner.Services.DBus.IMediaPlayer2 : GLib.Object {

	/** @brief Brings the player's window to the front */
	[DBus (name = "Raise")]
	public abstract void raise() throws DBusError, IOError;

	/** @brief Quits the player */
	[DBus (name = "Quit")]
	public abstract void quit() throws DBusError, IOError;

	/** @brief Whether Quit does anything */
	[DBus (name = "CanQuit")]
	public abstract bool can_quit {  get; }

	/** @brief Whether the window is full screen */
	[DBus (name = "Fullscreen")]
	public abstract bool fullscreen {  get; set; }

	/** @brief Whether the window can be made full screen */
	[DBus (name = "CanSetFullscreen")]
	public abstract bool can_set_fullscreen {  get; }

	/** @brief Whether Raise does anything */
	[DBus (name = "CanRaise")]
	public abstract bool can_raise {  get; }

	/** @brief Whether the player has a track list */
	[DBus (name = "HasTrackList")]
	public abstract bool has_track_list {  get; }

	/** @brief The player's name, as shown to the user */
	[DBus (name = "Identity")]
	public abstract string identity { owned get; }

	/** @brief The basename of the player's desktop file */
	[DBus (name = "DesktopEntry")]
	public abstract string desktop_entry { owned get; }

	/** @brief The URI schemes Open URI accepts */
	[DBus (name = "SupportedUriSchemes")]
	public abstract string[] supported_uri_schemes { owned get; }

	/** @brief The MIME types Open URI accepts */
	[DBus (name = "SupportedMimeTypes")]
	public abstract string[] supported_mime_types { owned get; }
}
