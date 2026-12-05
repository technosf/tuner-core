<!--
Copyright © 2026 <https://github.com/technosf>
SPDX-FileCopyrightText: © 2026 <https://github.com/technosf>

SPDX-License-Identifier: GPL-3.0-or-later
-->

# Tuner Core Behavior Specification

This specification states observable behavior promised by the core to presentation layers. It is tested by
the headless suite in `tests/core-tests.vala`.

Status:

- **required**: a presentation may rely on this behavior;
- **optional**: the behavior is controlled by settings or may be ignored by a presentation.

## 1. Session lifecycle

| ID | Scenario | Test | Status |
|---|---|---|---|
| S1 | Given a `Host`, constructing `CoreSession(host, app_id)` creates the shared services and host-independent state without asking the host or starting playback. | `/session/builds` | required |
| S2 | Calling `start_services()` starts directory connection and MPRIS setup. Calling it again has no effect. | implementation covered; no dedicated GLib test | required |
| S3 | Calling `start()` starts services if needed, loads starred stations and saved searches once the connection is READY, and runs startup presentation flows. | `/startup/starred`, `/startup/autoplay` | required |
| S4 | Auto-play waits for READY and completion of the startup sound, then requests the saved station through the host once per session. | `/startup/autoplay`, `/startup/autoplay-off` | optional |

## 2. Playback

| ID | Scenario | Test | Status |
|---|---|---|---|
| P1 | Playing a station announces `station_changed_sig` immediately and starts the stream after the metadata settling delay. | `/player/plays-a-station` | required |
| P2 | A PLAYING stream report while the network is available leaves the player in PLAYING and announces PLAYING. | `/player/plays-a-station` | required |
| P3 | A station may not start while the network is offline. | `/player/offline` | required |
| P4 | Going offline stops an active player and announces STOPPED. | `/player/stops-going-offline` | required |
| P5 | `play_pause()` toggles between playing and stopped. | `/player/play-pause` | required |
| P6 | Playing a new station while another plays crossfades to the new player. | `/player/crossfade` | required |
| P7 | Stream failure retains the first error and marks the station broken only when the network is available. The next station clears the error. | `/player/failure`, `/player/no-network-no-blame` | required |
| P8 | Changing volume emits `volume_changed_sig`, saves the setting, and reads back the same value. | `/player/volume` | required |
| P9 | Buffering lasting less than the debounce interval is not announced. Buffering lasting longer is announced once. | `/player/buffering-blip`, `/player/buffering-lasts` | required |
| P10 | `request_station()` remembers a new station and rejects another station until the settling delay has elapsed. It rejects stations while offline. | `/player/request-station`, `/player/request-station-offline` | required |

## 3. Directory, paging, and starred stations

| ID | Scenario | Test | Status |
|---|---|---|---|
| D1 | A station set requested while offline returns `null` and makes no provider request. | `/directory/offline-page` | required |
| D2 | Empty pages do not advance the pager offset. A later page can succeed and continue pagination. | `/directory/empty-page-retry` | required |
| D3 | Starring an unstarred station stores it and emits one change signal. Starring it again has no effect. | `/stars/add-remove` | required |
| D4 | Unstarring removes the station and drops its note. | `/stars/add-remove`, `/stars/notes` | required |
| D5 | Reordering starred stations puts requested UUIDs first in the requested order and appends omitted stations. | `/stars/order` | required |
| D6 | Station notes exist only for starred stations, are trimmed, removed when blank, and limited to `NOTE_MAX_CHARS`. | `/stars/notes` | required |
| D7 | Saved searches are unique and removable. | `/stars/saved-searches` | required |
| D8 | Starred stations, order, notes, and saved searches survive a recreated store/restart. | `/stars/survive-restart` | required |

## 4. History

| ID | Scenario | Test | Status |
|---|---|---|---|
| H1 | Appending the same station and title twice creates only one entry. A different title creates another entry. | `/history/append` | required |
| H2 | A title arriving for a titleless entry replaces that entry rather than adding a duplicate. | `/history/titleless-replaced` | required |
| H3 | History counts station runs, distinct tracks, and hearted tracks. | `/history/counts`, `/history/hearts` | required |
| H4 | Played time advances only while the history entry is playing and only for the active station. | `/history/play-time` | required |
| H5 | A title and station match are required to heart the current entry. Hearted track queries return play order. | `/history/hearts` | required |
| H6 | `clear()` removes every entry. `clear_preserving_last()` keeps only the current entry. | `/history/clear` | required |
| H7 | Clipboard text uses newest-first order and marks hearted entries. | `/history/clipboard-text` | optional |
| H8 | `HistoryRecorder` creates entries from playback metadata and follows player playing/stopped events. | `/history/recorder` | required |

## 5. Network and server selection

| ID | Scenario | Test | Status |
|---|---|---|---|
| N1 | Repeated network reports do not emit duplicate changes. Going offline cancels the network cancellable; going online resets it. | `/network/state-changes` | required |
| N2 | The work gate holds work until a server choice is complete. | `/gate/waits-until-open`, `/gate/open-does-not-wait` | required |
| N3 | Server pool membership and ranking use successful health observations. Unknown servers are ignored. | `/pool/*` | required |
| N4 | A server is retired after repeated failures and ranks behind healthy or cooling alternatives. | `/pool/retire-after-failures`, `/pool/prefers-healthy`, `/pool/cooling-ranks-last` | required |
| N5 | Connection state is OFFLINE without network, CONNECTING while network exists and no server has answered, and READY after an answer. | `/connection/offline`, `/connection/ready`, `/connection/no-answer`, `/connection/proven` | required |
| N6 | Server selection chooses the first server to answer. When none answer, it falls back to trying all ranked servers. | `/selector/first-to-answer`, `/selector/none-answer`, `/selector/retire-advance` | required |

## 6. Jukebox

| ID | Scenario | Test | Status |
|---|---|---|---|
| J1 | Enabling the jukebox announces the state and plays a random station. Requesting a shuffle while enabled plays another station. | `/jukebox/enable` | required |
| J2 | Disabled jukebox requests do nothing. Disabling twice announces only once. | `/jukebox/disabled` | required |
| J3 | Jukebox playback skips stations marked broken in the session. | `/jukebox/skips-broken` | required |
| J4 | A tape milestone advances to the next station. A playback error waits for recovery before moving on. | `/jukebox/milestone-and-error` | required |

## 7. Usage tracking

| ID | Scenario | Test | Status |
|---|---|---|---|
| U1 | A click is sent when a new station starts playing. Replaying the last station does not repeat the click in the session. | `/usage/click` | required |
| U2 | With `do-not-vote` enabled, neither clicks nor votes are sent. | `/usage/do-not-vote` | required |
| U3 | The core sends a vote when the user explicitly stars a station. | `/usage/vote` | required |
| U4 | A starred station gets at most one vote for the session when it starts playing. | `/usage/vote-starred-play` | required |

## 8. Playback recovery

| ID | Scenario | Test | Status |
|---|---|---|---|
| R1 | When playback was active, network loss followed by recovery restarts the station if `play-restart` is enabled. | `/recovery/restarts` | optional |
| R2 | Playback is not restarted after recovery when `play-restart` is disabled. | `/recovery/restart-off` | optional |
| R3 | Playback is not restarted if the user stopped the station before the outage. | `/recovery/user-stopped` | optional |

## 9. Station session

| ID | Scenario | Test | Status |
|---|---|---|---|
| X1 | Marking a station broken emits once for the first mark and increments an error count on later marks. Clearing emits once. | `/session/broken-and-recovered` | required |
| X2 | Clearing all broken stations empties the session set. | `/session/clear-all` | required |

## 10. Genres

| ID | Scenario | Test | Status |
|---|---|---|---|
| G1 | Genre eras start at `40s`, include the nineties and noughties, and exclude the current decade. | `/genre/eras` | required |

## Known limitations

- The pager cannot distinguish an exhausted result from a failed station query: both can produce an empty set.
  It retries the same offset and advances only after a non-empty page.
- No test currently exercises every external radio-browser HTTP response directly; server and directory behavior
  is covered through controlled provider and network rigs.
