/**
 * SPDX-FileCopyrightText: Copyright © 2020-2024 Louis Brauer <louis@brauer.family>
 * SPDX-FileCopyrightText: Copyright © 2024-2026 technosf <https://github.com/technosf>
 *
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * @file Application.vala
 * @brief Contains the main Application class for the Tuner application
 *
 */

/**
 *
 * @brief Tuner application settings management.
 */
public class Tuner.Settings : GLib.Settings 
{  
    /** @brief GSettings key of the setting "Auto-play last station" */
    private const string SETTINGS_AUTO_PLAY = "auto-play";
    /** @brief GSettings key of the setting "Do not participate in Station voting" */
    private const string SETTINGS_DO_NOT_VOTE = "do-not-vote";
    /** @brief GSettings key of the setting "Last played station" */
    private const string SETTINGS_LAST_PLAYED_STATION = "last-played-station";
    /** @brief GSettings key of the setting "Horizontal position" */
    private const string SETTINGS_POS_X = "pos-x";
    /** @brief GSettings key of the setting "Vertical position" */
    private const string SETTINGS_POS_Y = "pos-y";
    /** @brief GSettings key of the setting "Open to the Starred Stations view" */
    private const string SETTINGS_START_ON_STARRED = "start-on-starred";
    /** @brief GSettings key of the setting "Play startup sound" */
    private const string SETTINGS_STARTUP_JINGLE = "startup-jingle";
    /** @brief GSettings key of the setting "Show stream info when playing" */
    private const string SETTINGS_STREAM_INFO = "stream-info";
    /** @brief GSettings key of the setting "Faster cycling through stream info" */
    private const string SETTINGS_STREAM_INFO_FAST = "stream-info-fast";
    /** @brief GSettings key of the setting "Stream metadata image popup" */
    private const string SETTINGS_STREAM_INFO_IMAGE_POPUP = "stream-info-image-popup";
    /** @brief GSettings key of the setting "Keep the image popup behind" */
    private const string SETTINGS_STREAM_INFO_IMAGE_POPUP_STAY_BACK = "stream-info-image-popup-stay-back";
    /** @brief GSettings key of the setting "Shrink metadata title dynamically" */
    private const string SETTINGS_STREAM_INFO_DYNAMIC_SHRINK = "stream-info-dynamic-shrink";
    /** @brief GSettings key of the setting "Theme mode" */
    private const string SETTINGS_THEME_MODE = "theme-mode";
    /** @brief GSettings key of the setting "Display Language" */
    private const string SETTINGS_LANGUAGE = "language";
    /** @brief GSettings key of the setting "Volume control" */
    private const string SETTINGS_VOLUME = "volume";
    /** @brief GSettings key of the setting "Window height" */
    private const string SETTINGS_WINDOW_HEIGHT = "window-height";
    /** @brief GSettings key of the setting "Window width" */
    private const string SETTINGS_WINDOW_WIDTH = "window-width";
    /** @brief GSettings key of the setting "Restart playing after a network interuption" */
    private const string SETTINGS_PLAY_RESTART = "play-restart";
    /** @brief GSettings key of the setting "Keep playing when the window is closed" */
    private const string SETTINGS_PLAY_IN_BACKGROUND = "play-in-background";
    /** @brief GSettings key of the setting "Keep the computer awake while playing" */
    private const string SETTINGS_INHIBIT_SLEEP = "inhibit-sleep";
    /** @brief GSettings key of the setting "Save all hearted tracks for All Time" */
    private const string SETTINGS_SAVE_ALL_TIME_HEARTED = "save-all-time-hearted";
    /** @brief GSettings key of the setting "Source list expansion state" */
    private const string SETTINGS_CATEGORY_EXPANDED_MASK = "category-expanded-mask";
    /** @brief GSettings key of the setting "Station row height" */
    private const string SETTINGS_STATION_ROW_HEIGHT = "station-row-height";
    /** @brief GSettings key of the setting "Show the audio level meter" */
    private const string SETTINGS_SHOW_LEVEL_METER = "show-level-meter";
    /** @brief GSettings key of the setting "Recording folder" */
    private const string SETTINGS_RECORD_FOLDER = "record-folder";

    /** @brief Auto-play last station */
    public bool auto_play { get; set; }
    /** @brief Do not participate in Station voting */
    public bool do_not_vote { get; set; }
    /** @brief Last played station */
    public string last_played_station { get; set; }
    /** @brief Open to the Starred Stations view */
    public bool start_on_starred { get; set; }
    /** @brief Play startup sound */
    public bool startup_jingle { get; set; }
    /** @brief Show stream info when playing */
    public bool stream_info { get; set; }
    /** @brief Faster cycling through stream info */
    public bool stream_info_fast { get; set; }
    /** @brief Stream metadata image popup */
    public bool stream_info_image_popup { get; set; }
    /** @brief Keep the image popup behind */
    public bool stream_info_image_popup_stay_back { get; set; }
    /** @brief Shrink metadata title dynamically */
    public bool stream_info_dynamic_shrink { get; set; }
    /** @brief Theme mode */
    public string theme_mode { get; set; }
    /** @brief Display Language */
    public string language { get; set; }
    /** @brief Volume control */
    public double volume { get; set; }
    /** @brief Restart playing after a network interuption */
    public bool play_restart { get; set; }
    /** @brief Keep playing when the window is closed */
    public bool play_in_background { get; set; }
    /** @brief Keep the computer awake while playing */
    public bool inhibit_sleep { get; set; }
    /** @brief Save all hearted tracks for All Time */
    public bool save_all_time_hearted { get; set; }
    /** @brief Source list expansion state */
    public uint category_expanded_mask { get; set; }
    /** @brief Height in pixels of each station in the station lists (56 to 80) */
    public int station_row_height { get; set; }
    /** @brief Show the audio level meter */
    public bool show_level_meter { get; set; }
    /** @brief Folder recordings are saved in; empty until one is chosen */
    public string record_folder { get; set; }

    /** @brief The saved window position, x */
    private int _pos_x;
    /** @brief The saved window position, y */
    private int _pos_y;
    /** @brief The saved window height */
    private int _window_height;
    /** @brief The saved window width */
    private int _window_width;

    /** 
    * @brief Constructor for the Settings class
    *
    * This constructor initializes the Settings object by calling the parent constructor with the appropriate schema ID.
    * It then loads the settings values from the GSettings backend and assigns them to the corresponding properties of the Settings class. 
    *
    * Settings keyfile file path .var/app/app id/config/glib-2.0/settings/keyfile
    */
    public Settings() 
    {
       Object(
            schema_id : AppConstants.ID
       );

        // Keep simple properties synchronized with GSettings both ways.
        bind (SETTINGS_AUTO_PLAY, this, "auto_play", SettingsBindFlags.DEFAULT);
        bind (SETTINGS_DO_NOT_VOTE, this, "do_not_vote", SettingsBindFlags.DEFAULT);
        bind (SETTINGS_LAST_PLAYED_STATION, this, "last_played_station", SettingsBindFlags.DEFAULT);
        bind (SETTINGS_START_ON_STARRED, this, "start_on_starred", SettingsBindFlags.DEFAULT);
        bind (SETTINGS_STARTUP_JINGLE, this, "startup_jingle", SettingsBindFlags.DEFAULT);
        bind (SETTINGS_STREAM_INFO, this, "stream_info", SettingsBindFlags.DEFAULT);
        bind (SETTINGS_STREAM_INFO_FAST, this, "stream_info_fast", SettingsBindFlags.DEFAULT);
        bind (SETTINGS_STREAM_INFO_IMAGE_POPUP, this, "stream_info_image_popup", SettingsBindFlags.DEFAULT);
        bind (SETTINGS_STREAM_INFO_IMAGE_POPUP_STAY_BACK, this, "stream_info_image_popup_stay_back", SettingsBindFlags.DEFAULT);
        bind (SETTINGS_STREAM_INFO_DYNAMIC_SHRINK, this, "stream_info_dynamic_shrink", SettingsBindFlags.DEFAULT);
        bind (SETTINGS_THEME_MODE, this, "theme_mode", SettingsBindFlags.DEFAULT);
        bind (SETTINGS_LANGUAGE, this, "language", SettingsBindFlags.DEFAULT);
        bind (SETTINGS_VOLUME, this, "volume", SettingsBindFlags.DEFAULT);
        bind (SETTINGS_PLAY_RESTART, this, "play_restart", SettingsBindFlags.DEFAULT);
        bind (SETTINGS_PLAY_IN_BACKGROUND, this, "play_in_background", SettingsBindFlags.DEFAULT);
        bind (SETTINGS_INHIBIT_SLEEP, this, "inhibit_sleep", SettingsBindFlags.DEFAULT);
        bind (SETTINGS_SAVE_ALL_TIME_HEARTED, this, "save_all_time_hearted", SettingsBindFlags.DEFAULT);
        bind (SETTINGS_CATEGORY_EXPANDED_MASK, this, "category_expanded_mask", SettingsBindFlags.DEFAULT);
        bind (SETTINGS_STATION_ROW_HEIGHT, this, "station_row_height", SettingsBindFlags.DEFAULT);
        bind (SETTINGS_SHOW_LEVEL_METER, this, "show_level_meter", SettingsBindFlags.DEFAULT);
        bind (SETTINGS_RECORD_FOLDER, this, "record_folder", SettingsBindFlags.DEFAULT);

        _pos_x = get_int(SETTINGS_POS_X);
        _pos_y = get_int(SETTINGS_POS_Y);
        _window_height = get_int(SETTINGS_WINDOW_HEIGHT);
        _window_width = get_int(SETTINGS_WINDOW_WIDTH);

        // Debug hooks to verify category mask tracking in both directions.
        changed.connect ((key) =>
        {
            if (key == SETTINGS_CATEGORY_EXPANDED_MASK) 
            {
                debug (
                    "Settings changed from backend: %s=%u",
                    SETTINGS_CATEGORY_EXPANDED_MASK,
                    get_uint (SETTINGS_CATEGORY_EXPANDED_MASK)
                );
            } // if
        });

        notify["category-expanded-mask"].connect (() =>
        {
            debug (
                "Settings property updated: category_expanded_mask=%u",
                category_expanded_mask
            );
        });

    } // Settings


    /** @brief Saved window position, x. 0 with y 0 means "centre it" */
    public int window_x { get { return _pos_x; } }

    /** @brief Saved window position, y */
    public int window_y { get { return _pos_y; } }

    /** @brief Saved window width, or 0 for the default size */
    public int window_width { get { return _window_width; } }

    /** @brief Saved window height, or 0 for the default size */
    public int window_height { get { return _window_height; } }


    /**
     * @brief Remembers the window position and size and writes them to the settings.
     *
     * The presentation layer reads the geometry from its window (see WindowGeometry in Widgets) and
     * passes it here, so the settings know nothing about windows. The position is only saved when
     * neither coordinate is 0 (0 is read as "centre" on the next launch); the size only when both
     * are above 0, otherwise the last good size is kept.
     */
    public void remember_window_geometry (int x, int y, int width, int height)
    {
        _pos_x = x;
        _pos_y = y;
        if (width > 0 && height > 0)
        {
            _window_width = width;
            _window_height = height;
        }

        if (_pos_x != 0 && _pos_y != 0)
        {
            set_int(SETTINGS_POS_X, _pos_x);
            set_int(SETTINGS_POS_Y, _pos_y);
        }

        if (_window_width > 0 && _window_height > 0)
        {
            set_int(SETTINGS_WINDOW_WIDTH, _window_width);
            set_int(SETTINGS_WINDOW_HEIGHT, _window_height);
        }
    } // remember_window_geometry


    /** @brief Writes the settings out. */
    public void save()
    {
        sync();
    } // save


    /**
     * @brief Persist the source list expansion mask immediately.
     *
     * @param mask Bitmask representing expanded source list sections.
     */
    public void persist_category_expanded_mask (uint mask)
    {
        category_expanded_mask = mask;
        debug (
            "Persisted category_expanded_mask=%u",
            category_expanded_mask
        );
    } // persist_category_expanded_mask


    /** @brief Whether a collapsible source list section is expanded (bit `section` of the saved mask). */
    public bool is_category_expanded (int section)
    {
        return (category_expanded_mask & (1u << section)) != 0;
    } // is_category_expanded


    /** @brief Saves whether a collapsible source list section is expanded, leaving the others as they are. */
    public void set_category_expanded (int section, bool expanded)
    {
        uint mask = category_expanded_mask;
        mask = expanded ? (mask | (1u << section)) : (mask & ~(1u << section));
        persist_category_expanded_mask (mask);
    } // set_category_expanded

} // Tuner.Settings
