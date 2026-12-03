/**
 * SPDX-FileCopyrightText: Copyright © 2020-2024 Louis Brauer <louis@brauer.family>
 * SPDX-FileCopyrightText: Copyright © 2024 technosf <https://github.com/technosf>
 *
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * @file DBusMediaPlayer.vala
 */

using Tuner.Controllers;
using Tuner.Ext;
using Tuner.Models;

/**
 * @brief DBusMediaPlayer namespace for handling MPRIS interface integration.
 *
 * Tuner owns org.mpris.MediaPlayer2.io.github.tuner_labs.tuner on the session bus (Flatpak allows this name
 * because it contains the app id). How the Player interface maps onto Tuner:
 *
 *  - Play starts a stopped station and does nothing if playing; Pause and Stop stop the stream, as a live
 *    stream cannot be paused; PlayPause toggles.
 *  - Next turns on jukebox (shuffle) mode, or moves on if it is already on, and is available while online.
 *    Previous returns to the most recent different station in the History, and is available while online
 *    when there is one. Clients are told when either becomes available or unavailable.
 *  - Volume reads and writes the player volume; Rate and its limits are always 1; PlaybackStatus, Shuffle
 *    and the rate limits are read-only.
 *  - Metadata carries a track id (one per station), title, artist and album (the station name), and artwork:
 *    the image the stream provides, else the station favicon once it has loaded, else the Tuner icon (the jukebox icon in jukebox mode) drawn to a PNG in the cache
 *    folder.
 *  - Raise shows the main window; Quit stops playback, saves state and quits, even if "keep playing when the
 *    window is closed" is on. Fullscreen and OpenUri are not supported.
 */
namespace Tuner.Services.DBus 
{

	const string ServerName     = "org.mpris.MediaPlayer2.io.github.tuner_labs.tuner";
	const string ServerPath     = "/org/mpris/MediaPlayer2";

	/** @brief The MPRIS service has been set up, so it is set up only once */
	private bool is_initialized = false;
	/** @brief The application context the D-Bus objects are given once the bus name is acquired */
	private AppContext? _application = null;

	/**
	 * @brief Initializes and registers the MPRIS DBus service.
	 *
	 * @param application Application context used by DBus handlers.
	 */
	public void initialize (AppContext application)
	{
		if (is_initialized)
		{
			// App is already running, do nothing
			return;
		}
		_application = application;

		var owner_id = Bus.own_name(
			BusType.SESSION,
			ServerName,
			BusNameOwnerFlags.NONE,
			onBusAcquired,
			() => {
			is_initialized = true;
		},
			() => warning (@"Could not acquire name $ServerName, the DBus interface will not be available")
			);

		if (owner_id == 0)
		{
			warning ("Could not initialize MPRIS session.\n");
		}
	} // initialize


	void onBusAcquired (DBusConnection conn)
	{
		if (_application == null)
		{
			warning ("DBus initialized without application context");
			return;
		}

		try
		{
			conn.register_object<IMediaPlayer2> (ServerPath, new MediaPlayer (_application));
			conn.register_object<IMediaPlayer2Player> (ServerPath, new MediaPlayerPlayer (conn, _application, _application.player));
		} catch (IOError e)
		{
			warning (@"Could not acquire path $ServerPath: $(e.message)");
			return;
		}
		info (@"DBus Server is now listening on $ServerName $ServerPath…\n");
	} // onBusAcquired


	/**
	 * @brief MPRIS root object (org.mpris.MediaPlayer2): application identity and window control.
	 */
	public class MediaPlayer : Object, DBus.IMediaPlayer2
	{
		/** @brief The application context: the window and quitting */
		private AppContext _app;

		/**
		 * @brief Creates the root MPRIS media-player object.
		 *
		 * @param app Application context used for raise/present behavior.
		 */
		public MediaPlayer (AppContext app)
		{
			Object ();
			_app = app;
		} // MediaPlayer


		/**
		 * @brief MPRIS Raise: brings the main window to the front.
		 */
		public void raise() throws DBusError, IOError
		{
			debug ("DBus Raise() requested");
			// MPRIS passes no input timestamp, so let GTK use the current time
			_app.present_window ();
		} // raise


		/**
		 * @brief MPRIS Quit: stops playback and quits, even when "keep playing" is set.
		 */
		public void quit() throws DBusError, IOError
		{
			debug ("DBus Quit() requested");

			// Quit after the reply has gone back to the caller
			Idle.add (() => {
				_app.quit_cleanly ("MPRIS Quit");
				return Source.REMOVE;
			});
		} // quit


		/** @brief Quit is supported */
		public bool can_quit {
			get {
				return true;
			}
		} // can_quit


		/** @brief Raise is supported */
		public bool can_raise {
			get {
				return true;
			}
		} // can_raise


		/** @brief Tuner has no track list */
		public bool has_track_list {
			get {
				return false;
			}
		} // has_track_list


		/** @brief The desktop file's basename: the application id */
		public string desktop_entry {
			owned get {
				return AppConstants.ID;
			}
		} // desktop_entry


		/** @brief The name clients show */
		public string identity {
			owned get {
				return "Tuner";
			}
		} // identity


		/** @brief No URI schemes: OpenUri is not supported */
		public string[] supported_uri_schemes {
			owned get {
				return {};     // OpenUri is not supported
			}
		} // supported_uri_schemes


		/** @brief The audio types Tuner plays */
		public string[] supported_mime_types {
			owned get {
				return {"audio/mp3"
						,"audio/aac"
						,"audio/x-vorbis+ogg"
						,"audio/x-flac"
						,"audio/x-wav"
						,"audio/x-m4a"
						,"audio/mpeg"};
			}
		} // supported_mime_types


		/** @brief Never full screen; setting it does nothing */
		public bool fullscreen {
			get { return false; }
			set { }     // Fullscreen is not supported
		} // fullscreen


		/** @brief Full screen is not supported */
		public bool can_set_fullscreen {
			get {
				return false;
			}
		} // can_set_fullscreen

	} // MediaPlayer


	/**
	 * @brief MPRIS player object (org.mpris.MediaPlayer2.Player): playback control and now-playing metadata.
	 */
	public class MediaPlayerPlayer : Object, DBus.IMediaPlayer2Player
	{
		/** @brief The station playing, or null */
		[DBus (visible = false)]
		private Station _station;
		/** @brief Playing, Paused or Stopped, as clients are told */
		private string _playback_status                       	= "Stopped";
		/** @brief The track title clients show */
		private string _current_title                        	= "";
		/** @brief The artist clients show: the station's name, or Tuner */
		private string _current_artist                        	= "Tuner";
		private MprisArtwork _artwork;                                      // Chooses the artwork clients show
		/** @brief Coalesces metadata updates; 0 when none is waiting */
		private uint _update_metadata_source                  	= 0;
		/** @brief Coalesces property change notifications; 0 when none is waiting */
		private uint _send_property_source                    	= 0;
		/** @brief The track id when nothing is playing */
		private const string NO_TRACK 							= "/org/mpris/MediaPlayer2/TrackList/NoTrack";
		/** @brief Each station's track id starts with this, followed by its uuid */
		private const string TRACK_PATH_PREFIX 					= "/io/github/tuner_labs/tuner/station/";
		/** @brief The metadata clients are given */
		private HashTable<string,Variant> _metadata           	= new HashTable<string,Variant> (str_hash, str_equal);
		/** @brief Properties changed since the last notification; null when none */
		private HashTable<string,Variant> _changed_properties 	= null;

		/** @brief The D-Bus connection the object is registered on */
		[DBus (visible = false)]
		public unowned DBusConnection conn { get; construct set; }

		/** @brief The interface the property notifications are for */
		private const string INTERFACE_NAME 					= "org.mpris.MediaPlayer2.Player";
		/** @brief The application context: offline state and the history */
		private AppContext _app;
		/** @brief The player */
		private PlayerController _player;


		/**
		 * @brief Creates the MPRIS player interface object.
		 *
		 * @param conn DBus connection used to emit property changes.
		 * @param app Application context used for app-level signals.
		 * @param player Player controller used for playback and metadata.
		 */
		public MediaPlayerPlayer (DBusConnection conn, AppContext app, PlayerController player)
		{
			Object (conn: conn);
			_app = app;
			_player = player;
			_metadata.set ("mpris:trackid", new Variant.object_path (NO_TRACK));   // Required by MPRIS even with nothing playing
			_artwork = new MprisArtwork (_app.cache_dir, _app.render_icon);
			_artwork.changed.connect (() => { update_metadata (); trigger_metadata_update (); });
			_metadata.set ("mpris:artUrl", _artwork.url ());

			_app.events.player_state_changed_sig.connect ((station, state) =>
			{
				update_navigation_flags ();

				// A station that stops on an error shows the error icon until it plays again or another station is chosen
				var in_error = state == StreamPlayer.State.STOPPED_ERROR;
				if (in_error != _artwork.in_error)
				{
					_artwork.in_error = in_error;
					update_metadata ();
					trigger_metadata_update ();
				}

				switch (state)
				{
					case StreamPlayer.State.PLAYING:
					case StreamPlayer.State.BUFFERING:
						set_playback_status ("Playing");
						break;
					case StreamPlayer.State.PAUSED:
						set_playback_status ("Paused");
						break;
					default:
						set_playback_status ("Stopped");
						break;
				}
			});


			// A new station starts from its own details. Streams that send no tags never raise a metadata
			// event, so without this the previous station's title and artwork would stay up.
			_app.events.station_changed_sig.connect ((station) =>
			{
				_station         = station;
				_current_title   = station.name;
				_current_artist  = station.name;
				_artwork.station_changed (station);
				update_metadata ();
				trigger_metadata_update ();
			});

			_app.events.playback_metadata_changed_sig.connect (( station, metadata) =>
			{
				// Streams repeat their tags, so only update clients when something they show has changed
				var title  = (metadata.title != null && metadata.title != "") ? metadata.title : station.name;
				var artist = (metadata.artist != null && metadata.artist != "") ? metadata.artist : station.name;
				var art_changed = _artwork.metadata_changed (station, metadata.get_image_url ());

				if (_station == station && title == _current_title && artist == _current_artist && !art_changed)
					return;

				_station         = station;
				_current_title   = title;
				_current_artist  = artist;
				update_metadata ();
				trigger_metadata_update ();
			});

			_app.events.shuffle_mode_sig.connect ((shuffle) =>
			{
				_shuffle        = shuffle;
				_artwork.shuffle = shuffle;
				queue_property_for_notification ("Shuffle", new Variant.boolean (shuffle));
				update_navigation_flags ();

				// A station showing the stock icon switches between the Tuner and jukebox icons
				if (_artwork.is_stock_icon ())
				{
					update_metadata ();
					trigger_metadata_update ();
				}
			});

			// Next and Previous depend on connectivity and the station history
			_app.events.connectivity_changed_sig.connect ((is_online) => { update_navigation_flags (); });
			_app.history.entry_added_sig.connect ((entry) => { update_navigation_flags (); });
			_app.history.entry_removed_sig.connect ((entry) => { update_navigation_flags (); });
			_app.history.cleared_sig.connect (() => { update_navigation_flags (); });

			_app.events.volume_changed_sig.connect ((volume) =>
			{
				queue_property_for_notification ("Volume", new Variant.double (volume));
			});
		} // MediaPlayerPlayer


		/** @brief Builds the metadata (track id, title, artist, art) and tells clients what changed */
		private void update_metadata ()
		{
			//  debug ("DBus metadata requested");
			// Each station gets its own track id; object path elements allow only letters, digits and _
			var track_id = _station != null
				? TRACK_PATH_PREFIX + _station.stationuuid.replace ("-", "_")
				: NO_TRACK;
			_metadata.set ("mpris:trackid", new Variant.object_path (track_id));
			_metadata.set ("xesam:title", _current_title);
			_metadata.set ("xesam:artist", get_simple_string_array  (_current_artist));
			_metadata.set ("xesam:album", _station != null ? _station.name : "");   // Always shows which station is playing

			// With no stream image or favicon, this is the Tuner icon, which also replaces any previous station's image
			_metadata.set ("mpris:artUrl", _artwork.url ());
		} // update_metadata


		/**
		 * @brief MPRIS Next: puts Tuner in jukebox (shuffle) mode, or moves on if it already is.
		 *
		 * Does the same as double-clicking Jukebox in the sidebar.
		 */
		public void next() throws DBusError, IOError
		{
			if (!can_go_next)
				return;

			_app.jukebox.enable ();
			_app.events.shuffle_mode_sig (true);
		} // next


		/**
		 * @brief MPRIS Previous: goes back to the station that played before this one.
		 */
		public void previous() throws DBusError, IOError
		{
			if (_app.is_offline)
				return;

			var station = find_previous_station ();
			if (station != null)
				_app.play_station_in_ui (station);
		} // previous


		/**
		 * @brief The most recent station in the history that is not the current one, or null.
		 *
		 * Going back again returns to the station just left, like a "last channel" button.
		 */
		private Station? find_previous_station ()
		{
			var current = _player.station;
			var entries = _app.history.entries;
			for (int index = entries.size - 1; index >= 0; index--)
			{
				var candidate = entries[index].station;
				if (current == null || candidate.stationuuid != current.stationuuid)
					return candidate;
			}
			return null;
		} // find_previous_station


		/**
		 * @brief Tells clients when Next or Previous has become available or unavailable.
		 */
		private void update_navigation_flags ()
		{
			bool next_now     = can_go_next;
			bool previous_now = can_go_previous;

			if (next_now != _last_can_go_next)
			{
				_last_can_go_next = next_now;
				queue_property_for_notification ("CanGoNext", new Variant.boolean (next_now));
			}
			if (previous_now != _last_can_go_previous)
			{
				_last_can_go_previous = previous_now;
				queue_property_for_notification ("CanGoPrevious", new Variant.boolean (previous_now));
			}
		} // update_navigation_flags


		/**
		 * @brief MPRIS Pause: a live stream cannot be paused, so this stops it.
		 */
		public void pause() throws DBusError, IOError
		{
			if (_player.player_state == StreamPlayer.State.PLAYING
				|| _player.player_state == StreamPlayer.State.BUFFERING)
				_player.stop ();
		} // pause


		/**
		 * @brief MPRIS PlayPause: toggles playback.
		 */
		public void play_pause() throws DBusError, IOError
		{
			//  debug ("DBus PlayPause() requested");
			_player.play_pause();
		} // play_pause



		/**
		 * @brief MPRIS Stop: stops playback.
		 */
		public void stop() throws DBusError, IOError
		{
			//  debug ("DBus stop() requested");
			_player.stop();
		} // stop


		/**
		 * @brief MPRIS Play: starts playback; does nothing if it is already playing.
		 */
		public void play() throws DBusError, IOError
		{
			if (_player.player_state != StreamPlayer.State.PLAYING
				&& _player.player_state != StreamPlayer.State.BUFFERING)
				_player.play_pause ();
		} // play


		/**
		 * @brief MPRIS Seek: not supported for live streams, does nothing.
		 */
		public void seek(int64 Offset) throws DBusError, IOError
		{
			//  debug ("DBus Seek() requested");
		} // seek


		/**
		 * @brief MPRIS SetPosition: not supported for live streams, does nothing.
		 */
		public void set_position(ObjectPath TrackId, int64 Position) throws DBusError, IOError
		{
			//  debug ("DBus SetPosition() requested");
		} // set_position


		/**
		 * @brief MPRIS OpenUri: not supported, does nothing.
		 */
		public void open_uri(string uri) throws DBusError, IOError
		{
			//  debug ("DBus OpenUri() requested");
		} // open_uri


		/** @brief Playing, Paused or Stopped */
		public string playback_status {
			owned get {
				return _playback_status;
			}
		} // playback_status


		/**
		 * @brief Records a new playback status and tells clients. Not settable over D-Bus.
		 */
		private void set_playback_status (string status)
		{
			_playback_status = status;
			trigger_metadata_update ();
		} // set_playback_status


		/** @brief None: a stream does not loop */
		public string loop_status {
			owned get {
				return "None";
			}
		} // loop_status


		// A live stream always plays at normal speed
		public double rate {
			get { return 1.0; }
			set { }
		} // rate


		/** @brief The jukebox is on */
		private bool _shuffle = false;
		/** @brief What can_go_next was when clients were last told */
		private bool _last_can_go_next = false;
		/** @brief What can_go_previous was when clients were last told */
		private bool _last_can_go_previous = false;
		/** @brief Whether the jukebox is on: Next then picks a random station */
		public bool shuffle {
			get { return _shuffle; }
		} // shuffle


		/** @brief The metadata of the station and track playing */
		public HashTable<string, Variant>? metadata {
			owned get {
				return _metadata;
			}
		} // metadata


		/** @brief The player's volume, 0.0 to 1.0 */
		public double volume {
			get { return _player.volume; }
			set { _player.volume = double.min (double.max (value, 0.0), 1.0); }
		} // volume


		/** @brief Always 0: a stream has no position */
		public int64 position { get; }
		/** @brief Always normal speed */
		public double minimum_rate { get { return 1.0; } }
		/** @brief Always normal speed */
		public double maximum_rate { get { return 1.0; } }

		/** @brief Next works while online: it starts or advances the jukebox */
		public bool can_go_next {
			get {
				// Next starts or advances the jukebox, which needs a connection
				return !_app.is_offline;
			}
		} // can_go_next


		/** @brief Previous works while online and there is an earlier, different station to go back to */
		public bool can_go_previous {
			get {
				// There has to be an earlier, different station to go back to
				return !_app.is_offline && find_previous_station () != null;
			}
		} // can_go_previous


		/** @brief Play works when there is a station to play */
		public bool can_play {
			get {
				//  debug ("CanPlay() requested");
				return _player.can_play ();
			}
		} // can_play


		/** @brief Pause is always allowed: it stops the stream */
		public bool can_pause {
			get {
				// Pause stops the stream
				return true;
			}
		} // can_pause


		/** @brief A stream cannot seek */
		public bool can_seek {  get; }

		/** @brief Clients may always control the player */
		public bool can_control {
			get {
				//  debug ("CanControl() requested");
				return true;
			}
		} // can_control


		/** @brief Updates the metadata soon, coalescing several requests into one */
		private void trigger_metadata_update ()
		{
			if (_update_metadata_source != 0)
			{
				Source.remove (_update_metadata_source);
			}

			_update_metadata_source = Timeout.add (300, () => {
				Variant variant = playback_status;

				queue_property_for_notification ("PlaybackStatus", variant);
				queue_property_for_notification ("Metadata", metadata);
				_update_metadata_source = 0;
				return false;
			});
		} // trigger_metadata_update


		/**
		 * @brief Queues a property change to tell clients about, sent soon with any others.
		 *
		 * @param property The property's D-Bus name
		 * @param val Its new value
		 */
		private void queue_property_for_notification (string property, Variant val)
		{
			if (_changed_properties == null)
			{
				_changed_properties = new HashTable<string, Variant> (str_hash, str_equal);
			}

			_changed_properties.insert (property, val);

			if (_send_property_source == 0)
			{
				_send_property_source = Idle.add (send_property_change);
			}
		} // queue_property_for_notification


		/**
		 * @brief Tells clients about the queued property changes.
		 *
		 * @return False, so the idle source ends
		 */
		private bool send_property_change ()
		{
			if (_changed_properties == null)
			{
				return false;
			}

			var builder             = new VariantBuilder (VariantType.ARRAY);
			var invalidated_builder = new VariantBuilder (new VariantType ("as"));

			foreach (string name in _changed_properties.get_keys ())
			{
				Variant variant = _changed_properties.lookup (name);
				builder.add ("{sv}", name, variant);
			}

			_changed_properties = null;

			try
			{
				conn.emit_signal (null,
				                  "/org/mpris/MediaPlayer2",
				                  "org.freedesktop.DBus.Properties",
				                  "PropertiesChanged",
				                  new Variant ("(sa{sv}as)",
				                               INTERFACE_NAME,
				                               builder,
				                               invalidated_builder)
				                  );
			} catch (Error e)
			{
				if (Tuner.debug_enabled ())
					debug (@"Could not send MPRIS property change: $(e.message)");
			}
			_send_property_source = 0;
			return false;
		} // send_property_change


		/**
		 * @brief A one-element string array, or an empty one, for metadata fields that are lists.
		 *
		 * @param text The text, or null
		 * @return The array
		 */
		private static string[] get_simple_string_array (string? text)
		{
			if (text == null)
			{
				return new string[0];
			}
			string[] array = new string[0];
			array += text;
			return array;
		} // get_simple_string_array
	} // MediaPlayerPlayer
} // Tuner.Services.DBus
