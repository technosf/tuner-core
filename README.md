<!--
Copyright © 2026 <https://github.com/technosf>
SPDX-FileCopyrightText: © 2026 <https://github.com/technosf>

SPDX-License-Identifier: GPL-3.0-or-later
-->

# Tuner Core

[![License: GPL v3](https://img.shields.io/badge/License-GPL%20v3-blue.svg)](https://www.gnu.org/licenses/gpl-3.0)
[![CI](https://github.com/technosf/tuner-core/actions/workflows/ci.yml/badge.svg)](https://github.com/technosf/tuner-core/actions/workflows/ci.yml)

**Tuner Core** is the toolkit-free functional engine for [Tuner](https://github.com/tuner-labs/tuner), an internet radio discovery and playback application.

It provides the application behavior shared by Tuner presentation layers: station discovery and search, radio-browser provider integration, playback and recovery, starred stations, history, settings, networking, and MPRIS integration. It contains no GTK, GDK, Granite, or widget code.

The core is compiled as a static library and embedded in the presentation application's executable. It is distributed as source and consumed through its generated Vala API (`tuner-core.vapi`) and Meson dependency (`core_dep`).

## Repository layout

| Path | Purpose |
|---|---|
| `src/Core/` | `CoreSession`, application context, host contract, paths, locales, and constants |
| `src/Controllers/` | Playback, directory, jukebox, and tape-counter controllers |
| `src/Coordinators/` | Startup, connection, playback recovery, history, and usage workflows |
| `src/Models/` | Stations, history, hearts, countries, languages, and stream types |
| `src/Providers/` | Radio-browser discovery and server selection |
| `src/Services/` | Network, HTTP, persistence, MPRIS/DBus, and supporting services |
| `src/Events/` | Typed application event bus |
| `src/Ext/` | GStreamer stream player and fading/recording support |
| `data/` | Shared GSettings schema |
| `tests/` | Headless core tests |
| `doc/` | Contracts, behavior specifications, architecture, and development records |

## Architecture

`CoreSession` is the composition root. A presentation creates one session, provides a `Host`, and then uses the session's public services.

```vala
var core = new Tuner.CoreSession (host, app_id);
core.start_services ();
core.start ();
```

The `Host` interface is the only route from the core to presentation behavior. It allows the core to request actions such as playing a station in the UI, presenting the window, showing starred stations, rendering an icon, saving view state, and quitting the application. The core does not depend on a GTK `Application` or create windows.

Other frontends can use the same core by:

1. implementing `Tuner.Host`;
2. creating `Tuner.CoreSession`;
3. reading state and listening to `AppEventBus` signals; and
4. invoking the session's controllers and services.

The event and API contracts are documented in:

- [CORE_CONTRACT.md](doc/CORE_CONTRACT.md) - public responsibilities and integration contract
- [CORE_BEHAVIOUR_SPEC.md](doc/CORE_BEHAVIOUR_SPEC.md) - observable behavior and test scenarios
- [EVENTS_ARCHITECTURE.md](doc/EVENTS_ARCHITECTURE.md) - event flow and orchestration
- [RADIO_BROWSER_API.md](doc/RADIO_BROWSER_API.md) - radio-browser provider behavior

## Build and test

### Standalone core

Requirements include Vala, Meson, GLib/GIO, Gee, GStreamer, libsoup 3, JSON-GLib, and a C compiler.

```bash
meson setup build/meson --buildtype=debug
meson compile -C build/meson
meson test -C build/meson
```

The core build produces:

- `libtuner-core.a`, a static library
- `tuner-core.vapi`, for Vala presentation projects
- `tuner-core.h`, a C header
- the compiled GSettings schema in `data/`
- the headless `core-tests` executable

Core tests do not require a display or network. Presentation-specific boundary checks run in the `boundary` Meson test suite.

```bash
meson test -C build/meson --suite core
meson test -C build/meson --suite boundary
```

### As a Meson subproject

A presentation repository can place this checkout at `subprojects/tuner-core` and declare it as a Meson subproject:

```meson
tuner_core = subproject ('tuner-core')
core_dep = tuner_core.get_variable ('core_dep')

executable (
  'my-tuner-frontend',
  sources,
  dependencies: [core_dep],
)
```

The core should normally consume a schema and resource layout supplied by the presentation project. Presentation layers own their executable, desktop file, icons, resources, translations, and toolkit-specific code.

## Main capabilities

- Internet radio station discovery through radio-browser.info
- Random, trending, popular, country, tag, genre, UUID, and keyword station listings
- Paging station result sets
- GStreamer playback, volume, crossfade, metadata, and playback error handling
- Jukebox/shuffle playback
- Starred stations, saved searches, station notes, ordering, and M3U8 export
- Session history and cross-session hearted-track archive
- Network monitoring and radio-browser server health/selection
- Startup and auto-play workflows
- Network-outage playback recovery
- Radio-browser usage reporting
- MPRIS/DBus media-player integration
- GSettings-backed application preferences and per-user runtime storage

## Presentation separation

The core is deliberately independent of any UI toolkit. Presentations may change widgets, desktop integrations, and platform conventions, but should keep state and application workflows in the core.

The core boundary is enforced by `scripts/check_core_boundary.py`. It rejects GTK, GDK, Granite, widget, and `Application` dependencies in core source.

## Development and release

For build details and project conventions, see [DEVELOP.md](doc/DEVELOP.md).

Release and repository layout notes, including static-library packaging and Meson subproject pinning, are in [RELEASE_STRATEGY.md](doc/RELEASE_STRATEGY.md).

The core follows semantic-version releases. A presentation frontend pins a core tag or commit and builds the core source into its own executable.

## License

Tuner Core is licensed under [GPL-3.0-or-later](LICENSE).
