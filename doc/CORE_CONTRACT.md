<!--
Copyright © 2026 <https://github.com/technosf>
SPDX-FileCopyrightText: © 2026 <https://github.com/technosf>

SPDX-License-Identifier: GPL-3.0-or-later
-->

# Tuner Core Contract

This document describes the integration contract for presentation layers that use `tuner-core`.

The core is toolkit-free. It does not create windows or depend on GTK, GDK, Granite, widgets, or the
`Application` class. A presentation creates `CoreSession`, implements `Host`, and connects to
`CoreSession.events`.

## 1. Session and Host

`CoreSession` is the composition root and is also the implementation of `AppContext`.

```vala
var core = new Tuner.CoreSession (host, app_id);
core.start_services ();
core.start ();
```

The constructor creates every core service but does not show or play anything. `host` receives presentation
requests through `Host`; it is a small, toolkit-independent interface.

| Host method | Core usage |
|---|---|
| `play_station_in_ui (Station)` | Select and play a station in the presentation |
| `present_window ()` | Bring the presentation window to the front, if it exists |
| `choose_starred_stations ()` | Show the starred-station view |
| `render_icon (resource, size_px, png_path)` | Render a presentation resource to a PNG for MPRIS |
| `save_view_state ()` | Save presentation-owned window or view state |
| `startup_sound_uri ()` | Return the presentation's startup sound resource, or `null` |
| `quit_application ()` | End the presentation's main loop |

`Host` calls must be safe before a window exists. Host implementations must not be required for core
construction or for headless tests.

## 2. CoreSession services

| Member | Purpose |
|---|---|
| `events` | Typed application event bus |
| `session` | Per-run broken-station and play state |
| `history` | Tracks played during this session |
| `all_time` | Persisted hearted-track archive |
| `player` | Playback, state, volume, and player errors |
| `jukebox` | Shuffle/jukebox playback |
| `directory` | Paginated station discovery and search |
| `provider` | The configured station-directory provider |
| `stars` | Starred stations, notes, ordering, and saved searches |
| `connection` | Network and directory-server readiness |
| `network` | Network availability and cancellation state |
| `settings` | GSettings-backed preferences |
| `tape_counter` | Continuous station play-time tracking |
| `cache_dir`, `data_dir` | Per-user cache and data directories |
| `is_online`, `is_offline`, `work_offline` | Network state |

## 3. Lifecycle

1. The presentation constructs `CoreSession(host, app_id)`.
2. It may call `start_services()` early to begin directory-server selection and DBus/MPRIS setup.
3. When the presentation window is ready, it calls `start()`.
4. `start()` is idempotent and loads the starred stations and saved searches once the connection becomes
   `READY`.
5. Startup handling may play a startup sound, open the starred view, or auto-play the saved station.

Calling `start()` without calling `start_services()` first is valid; `start()` starts core services itself.

## 4. Events

Presentation code should connect to events through `core.events`. Event names and payloads are the public
integration surface.

| Signal | Payload | Meaning |
|---|---|---|
| `connectivity_changed_sig` | `bool is_online` | Plain network availability changed |
| `connection_state_changed_sig` | `ConnectionState` | OFFLINE, CONNECTING, or READY |
| `starred_stations_changed_sig` | `Station` | Starred-station state changed |
| `station_starred_sig` | `Station` | The user explicitly starred a station |
| `station_changed_sig` | `Station` | The current station changed |
| `volume_changed_sig` | `double` | Volume changed |
| `muted_changed_sig` | `bool` | Desktop application mute changed |
| `audio_level_sig` | `double left_db`, `double right_db` | RMS playback levels |
| `recording_changed_sig` | `bool`, `string` | Recording state or stop reason changed |
| `playback_time_tick_sig` | `Station`, total seconds, station seconds | Every second while playing |
| `tape_counter_sig` | `Station` | Ten-minute playback milestone |
| `shuffle_mode_sig` | `bool` | Jukebox mode changed |
| `shuffle_requested_sig` | - | Jukebox requested a shuffle |
| `player_state_changed_sig` | `Station`, `StreamPlayer.State` | Player state changed |
| `playback_metadata_changed_sig` | `Station`, `StreamMetadata` | Stream metadata changed |

`StreamPlayer.State` values include `BUFFERING`, `PAUSED`, `PLAYING`, `STOPPED`, and `STOPPED_ERROR`.
Signals run on the GLib main loop. There is no ordering guarantee between independent signals, and
presentations should read current state during initialization instead of assuming initial events will fire.

## 5. Controllers

### PlayerController

Key properties: `station`, `player_state`, `volume`, `play_error`, and `play_error_message`.

Key operations: `play_station`, `request_station`, `play_pause`, `stop`, `shuffle`, and `set_volume`.
Non-playing state changes may be debounced briefly to avoid reporting a short buffering interruption.

### DirectoryController

Station discovery returns `StationSet` pagers. A pager's `next_page_async(priority)` returns the next
station set or `null` when no more pages exist. It throws `SourceError.UNAVAILABLE` for an unavailable
directory source.

Directory operations include station lookup, random/trending/popular lists, country/tag/search lists,
random genres, starred stations and order, saved searches, and station UUID lookup.

### JukeboxController

`enable`, `disable`, `request_shuffle`, and `shuffle_to_next_station` control jukebox playback. Jukebox
state changes through `shuffle_state_changed_sig` and station selection through
`Host.play_station_in_ui`.

### TapeCounterController

Emits time ticks and ten-minute milestones. Pausing stops the count and changing stations resets the
station-specific counter.

## 6. Stores and models

- `StarStore` manages starred stations, station notes, ordering, saved searches, M3U8 export, and import.
- `History` owns session-track entries and emitted entry/clear signals.
- `HeartedArchive` persists hearted tracks across sessions.
- `StationSession` tracks broken stations and session play/click state. It is not persisted.
- `Station` is the radio-browser station model. It can contain a favicon URL and cache state; presentation
  code does not need to access a toolkit class to use the station model.
- `StationSet` and `StationListBoxPager` paginate directory results.

## 7. Connection behavior

`ConnectionCoordinator.state` is `OFFLINE`, `CONNECTING`, or `READY`.

- OFFLINE means network connectivity or the user-selected work-offline state prevents directory use.
- CONNECTING means the network is available but no server has answered successfully.
- READY means the directory server has been proven and network operations may proceed.

Presentations must wait for READY before starting directory work. The coordinator cancels and retries
network work as connectivity changes.

## 8. Settings

The core owns application and playback settings through `Settings` and the shared GSettings schema.

Core-owned keys include `auto-play`, `do-not-vote`, `last-played-station`, `start-on-starred`,
`startup-jingle`, `volume`, `play-restart`, `play-in-background`, `inhibit-sleep`, and
`save-all-time-hearted`.

Presentation-owned keys may include theme, language, stream-information display, category expansion,
window geometry, and other visual state.

## 9. Threading

Core async methods run through the GLib main loop. There is no locking requirement for the core API,
but presentation code must not assume state remains unchanged across a `yield` or async continuation.

## 10. Boundary enforcement

`scripts/check_core_boundary.py` scans `src/` and enforces a baseline that prohibits GTK/GDK/Granite,
widgets, and `Application` references. It runs as the Meson `boundary` test suite and should fail on a
new toolkit or application-class dependency.
