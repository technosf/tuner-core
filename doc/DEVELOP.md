<!--
Copyright © 2026 <https://github.com/technosf>
SPDX-FileCopyrightText: © 2026 <https://github.com/technosf>

SPDX-License-Identifier: GPL-3.0-or-later
-->

# Developing Tuner Core

This guide contains the commands needed to work on the core repository. Architecture, public API,
behavior, events, provider integration, and quality measurements are documented separately.

## Prerequisites

Install Vala, Meson 1.3.2 or newer, Ninja, a C compiler, and the dependencies in
[meson.build](../meson.build).

On Debian or Ubuntu:

```bash
sudo apt install \
  build-essential meson ninja-build valac \
  libgee-0.8-dev libglib2.0-dev libgio-2.0-dev \
  libgstreamer1.0-dev libsoup-3.0-dev libjson-glib-dev
```

## Build

Create and compile a standalone debug build:

```bash
meson setup build/meson --buildtype=debug
meson compile -C build/meson
```

Reconfigure an existing build with:

```bash
meson setup --reconfigure build/meson --buildtype=debug
```

The repository wrapper performs setup/reconfiguration, compilation, and tests, and saves output to
`build.log`:

```bash
scripts/check-build.sh build/meson
```

For build products and subproject dependency details, see [README.md](../README.md).

## Test

Run all tests:

```bash
meson test -C build/meson --print-errorlogs
```

Run a specific suite:

```bash
meson test -C build/meson --suite core --print-errorlogs
meson test -C build/meson --suite boundary --print-errorlogs
```

Run one headless GLib Test:

```bash
GSETTINGS_SCHEMA_DIR=build/meson/data \
GSETTINGS_BACKEND=memory \
build/meson/tests/core-tests /player/crossfade
```

Tests are in [tests/core-tests.vala](../tests/core-tests.vala) and registered in
[tests/meson.build](../tests/meson.build). Add and register a test when changing observable core behavior.
The behavior contract and test coverage map are in [CORE_BEHAVIOUR_SPEC.md](CORE_BEHAVIOUR_SPEC.md).

## Boundary check

Check that core source remains free of toolkit and presentation dependencies:

```bash
python3 scripts/check_core_boundary.py --root .
python3 scripts/check_core_boundary.py --root . --list
```

When removing a historical boundary exception, lower the baseline:

```bash
python3 scripts/check_core_boundary.py --root . --update
```

Do not raise the baseline to permit a new dependency. The ratchet and boundary rules are summarized in
[CORE_CONTRACT.md](CORE_CONTRACT.md).

## Code quality

Generate a core hotspot report:

```bash
python3 scripts/code_metrics.py --root src --top 12
```

Generate machine-readable metrics:

```bash
python3 scripts/code_metrics.py --root src --json build/core-metrics.json
```

Metric definitions, thresholds, baseline values, and review priorities are maintained in
[CODE_QUALITY.md](CODE_QUALITY.md).

## Meson subproject

In a presentation repository, place this checkout at `subprojects/tuner-core`, then declare:

```meson
tuner_core = subproject ('tuner-core')
core_dep = tuner_core.get_variable ('core_dep')

executable (
  'my-tuner-frontend',
  sources,
  dependencies: [core_dep],
)
```

For local work, the subproject directory may be a symlink to this checkout. Release builds should use a
pinned tag or commit.

## Code style and lint

The repository's Vala lint configuration is [vala-lint.conf](../vala-lint.conf). Run it when available:

```bash
io.elementary.vala-lint -c vala-lint.conf src tests
```

Follow the naming and formatting conventions already used in the source. When changing the public API,
event flow, or behavior, update the relevant documentation:

- [CORE_CONTRACT.md](CORE_CONTRACT.md) - integration contract;
- [CORE_BEHAVIOUR_SPEC.md](CORE_BEHAVIOUR_SPEC.md) - observable behavior;
- [EVENTS_ARCHITECTURE.md](EVENTS_ARCHITECTURE.md) - cross-component event flow;
- [RADIO_BROWSER_API.md](RADIO_BROWSER_API.md) - provider behavior;
- [CODE_QUALITY.md](CODE_QUALITY.md) - quality measurements.

## License checks

Tuner Core is GPL-3.0-or-later. Check SPDX/license compliance with:

```bash
reuse lint
```

New source files need the repository SPDX header.

## Continuous integration

CI builds and tests the core through:

- [.github/workflows/ci.yml](../.github/workflows/ci.yml);
- [.github/flatpak/io.github.tuner_labs.tuner.core.ci.yml](../.github/flatpak/io.github.tuner_labs.tuner.core.ci.yml).

CI runs the standalone build, headless core tests, and core boundary test.

## Before submitting

1. Build the core.
2. Run both Meson suites.
3. Add or update focused headless tests.
4. Run the boundary check.
5. Update directly affected documentation.
6. Run `reuse lint` when adding or modifying license metadata.
