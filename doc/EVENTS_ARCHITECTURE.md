<!--
SPDX-FileCopyrightText: Copyright © 2026 technosf <https://github.com/technosf>

SPDX-License-Identifier: GPL-3.0-or-later
-->

# Core Event Architecture

This document describes event and workflow ownership in `tuner-core`. Presentation-specific GTK behavior
belongs to the presentation repository and is intentionally not documented here.

## Composition

`CoreSession` is the composition root. It creates and wires:

- `AppEventBus`
- `NetworkState`
- `ConnectionCoordinator`
- `DirectoryController`
- `PlayerController`
- `JukeboxController`
- `TapeCounterController`
- `StarStore`
- `History` and `HeartedArchive`
- `StationSession`
- startup, playback-recovery, usage-tracking, and history-recording coordinators

A presentation supplies `Host`, which is the reverse boundary used for UI-specific actions.

## Event bus

`AppEventBus` carries cross-component state and one-way notifications:

| Category | Signals |
|---|---|
| Connectivity | `connectivity_changed_sig`, `connection_state_changed_sig` |
| Stars | `starred_stations_changed_sig`, `station_starred_sig` |
| Station | `station_changed_sig` |
| Audio | `volume_changed_sig`, `muted_changed_sig`, `audio_level_sig` |
| Playback | `player_state_changed_sig`, `playback_metadata_changed_sig` |
| Time | `playback_time_tick_sig`, `tape_counter_sig` |
| Jukebox | `shuffle_mode_sig`, `shuffle_requested_sig` |
| Recording | `recording_changed_sig` |

Signals are shared application signals, not presentation widgets. Handlers run on the GLib main loop.

## Connectivity flow

1. `CoreSession` monitors `NetworkMonitor`.
2. `NetworkState` publishes plain network availability and cancels in-flight work when offline.
3. `CoreSession.events.connectivity_changed_sig` announces the network change.
4. `ConnectionCoordinator` changes from OFFLINE to CONNECTING and probes radio-browser servers.
5. On a proven server, it emits `connection_state_changed_sig(READY)`.
6. `CoreSession.start()` loads the directory when READY for the first time.
7. `PlaybackRecoveryCoordinator` uses player and connectivity state to decide whether to restart playback.

A presentation should wait for `READY` before starting directory operations. It may read
`core.connection.state` instead of duplicating that state machine.

## Startup flow

`CoreSession.start()` is idempotent:

1. Call `start_services()` if necessary.
2. Connect the directory loader to connection-state changes.
3. Create `StartupCoordinator`.
4. Run startup presentation:
   - play the host's startup sound, if one exists;
   - choose starred stations if configured;
   - auto-play the saved station after both the startup sound and READY state allow it.

The coordinator does not implement toolkit-specific window behavior. It requests the host to display or
play stations through `Host`.

## Playback flow

`PlayerController` owns playback state and GStreamer stream operations.

- Station selection emits `station_changed_sig`.
- Stream state changes emit `player_state_changed_sig`.
- Stream metadata emits `playback_metadata_changed_sig`.
- Volume changes emit `volume_changed_sig`.
- Playback and per-tape counters emit time signals.
- Failures update `player_state`, `play_error`, and `play_error_message`.

`UsageTrackingCoordinator` translates playback and starring events into radio-browser click/vote calls.
`HistoryRecorder` adds playback metadata to session history.

## Jukebox flow

`JukeboxController` owns shuffle enablement and station selection. On a milestone or explicit shuffle
request, it selects a station and asks `CoreSession` to route it to the presentation through
`Host.play_station_in_ui`.

## Recording flow

`StreamRecorder` reports recording start, stop, and error state through `recording_changed_sig`.
The presentation may observe the event, but the recording implementation remains in the core.

## MPRIS/DBus flow

`DBusMediaPlayer` receives `CoreSession` as `AppContext`. It subscribes to core events and exposes media
player DBus methods.

DBus actions such as raise and quit route back through `AppContext`:

- Raise calls `present_window()`.
- Quit calls `quit_cleanly()`.
- Station selection calls `play_station_in_ui()`.
- Artwork rendering calls `render_icon()`.

## Presentation responsibilities

A presentation should:

- create `CoreSession` and implement `Host`;
- connect to core events;
- read state at startup;
- retain no duplicate copy of core state;
- invoke core controllers to change state;
- keep toolkit widgets and local widget signals outside the core.

The presentation may translate core events into widget updates, menus, actions, and desktop integration,
but it should not move the core workflows described here into widget or application classes.

## Local and service boundaries

Coordinators orchestrate workflows that span core services. Services and models should expose state and
signals but should not depend on a presentation's widgets or application class.

The boundary is enforced by `scripts/check_core_boundary.py`. It checks only `src/` and treats new GTK,
GDK, widget, or `Application` references as violations relative to the baseline.
