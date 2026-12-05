<!--
SPDX-FileCopyrightText: Copyright © 2026 technosf <https://github.com/technosf>

SPDX-License-Identifier: GPL-3.0-or-later
-->

# Tuner Core Code Quality

This document describes how to measure and review the quality of the toolkit-free `tuner-core` source
under `src/`. It does not describe or include presentation-frontend source.

## Scope

The measurement script reads Vala source files and reports trends for:

- source size;
- cyclomatic complexity;
- function and file length;
- nesting and parameter counts;
- documentation coverage;
- duplication;
- maintainability index;
- tech-debt markers;
- common anti-pattern counts.

Run the script only against core source:

```bash
python3 scripts/code_metrics.py --root src --top 12
```

Produce a machine-readable result for comparison or CI:

```bash
python3 scripts/code_metrics.py --root src --json build/core-metrics.json
```

The script is heuristic. It is useful for finding hotspots and trends, but it is not a compiler or a
replacement for tests and code review.

## Automated verification

Build and run the core's test and boundary suites:

```bash
meson setup build/meson --buildtype=debug
meson compile -C build/meson
meson test -C build/meson
```

The Meson test list is currently:

- `core` - headless behavior tests in `tests/core-tests.vala`;
- `core-boundary` - the toolkit/application boundary ratchet.

Core tests run without a display or network. Presentation tests belong in presentation repositories.

## Metric interpretation

| Metric | Suggested interpretation |
|---|---|
| Cyclomatic complexity | `1-10` simple, `11-20` review, over `20` high risk |
| Function length | Review functions over `50` SLOC and act on functions over `100` |
| Parameter count | Prefer up to `4`; review `5`; redesign beyond `5` |
| Nesting depth | Prefer `3` or fewer; review depth `4` or more |
| File size | Prefer `300` SLOC or fewer; review files over `500` |
| Documentation coverage | Target `85%` or more for public core API |
| Duplication | Prefer less than `3%` |
| Maintainability index | Use relative rankings; do not treat it as an absolute grade |
| TODO/FIXME/HACK | Remove stale markers or give remaining markers an owner or issue |
| Commented-out code | Prefer zero; Git retains history |
| Empty catch blocks | Log or handle errors instead of silently swallowing them |

Country and language lookup tables and some switch-like methods naturally score above surrounding code.
Data tables should not automatically be treated as logic hotspots.

## Anti-pattern review

The metrics script reports counts for:

- blocking HTTP operations;
- eager interpolated debug strings;
- timers and idle callbacks;
- signal connections versus disconnections;
- empty catch blocks;
- global `app()` calls;
- collection copies through `to_array()`;
- thread sleeps.

Counts are prompts for investigation, not verdicts. Confirm timer cancellation, signal lifetimes,
error handling, and hot-path behavior in source.

## Core baseline

Measured 2026-12-04 with the current script on `src/`:

| Metric | Current |
|---|---|
| Files | 46 |
| Source lines (SLOC) | 7,305 |
| Functions / methods | 468 |
| Average CC | 3.17 |
| Median CC | 2 |
| 90th percentile CC | 7 |
| Maximum CC | 16 |
| Functions CC > 10 | 14 |
| Functions CC > 20 | 0 |
| Files over 500 SLOC | 0 |
| Public API documented | 99.7% |
| Duplicate lines | 0.7% |
| SLOC-weighted maintainability index | 14.0 |
| TODO/FIXME/HACK markers | 5 |
| Commented-out code lines | 24 |
| Empty catch blocks | 3 |
| Blocking HTTP call sites | 0 |
| Global `app()` calls | 0 |
| Timer / idle registrations | 23 |
| Signal connect/disconnect | 45 / 14 |

These values are a point-in-time baseline. Re-run the script after significant core changes and compare
the same script version and source scope.

## Highest-complexity hotspots

The largest measured complexity values include:

| Location | Function | CC |
|---|---|---|
| `src/Ext/GstStreamPlayer.vala` | `on_element_message` | 16 |
| `src/Ext/StreamRecorder.vala` | `feed` | 15 |
| `src/Ext/StreamRecorder.vala` | `detect` | 15 |
| `src/Services/DBusMediaPlayer.vala` | `MediaPlayerPlayer` | 14 |
| `src/Ext/StreamRecorder.vala` | `write_audio` | 13 |
| `src/Models/Station.vala` | `set_up_to_date_with` | 13 |
| `src/Controllers/PlayerController.vala` | `play_station` | 12 |
| `src/Ext/GstFader.vala` | `begin_fade` | 12 |
| `src/Providers/RadioBrowser.vala` | `read_stats` | 12 |

The metric table should be refreshed when files or functions move. For review, prioritize behavior and
error paths around these functions rather than treating complexity alone as a defect.

## Current opportunities

### Recording and stream media

Review `GstStreamPlayer`, `StreamRecorder`, and `GstFader` for message dispatch, recorder state, and
transition complexity. Keep GStreamer behavior split into focused handlers where practical.

### Playback and DBus

Review `PlayerController` and `DBusMediaPlayer` for state ordering, signal lifetime, and error reporting.
Use the behavior tests in `tests/core-tests.vala` to protect user-visible transitions.

### Provider and persistence

Review `RadioBrowser`, `StarStore`, and the pagers for retry, JSON parsing, cancellation, and persistence
boundaries. Add focused tests before refactoring these areas.

### Data and debt

The country/language lookup tables are long data methods, not necessarily logic hotspots. Review the
remaining TODO/FIXME markers individually and remove stale markers or link them to tracked issues.

## Boundary quality

The core boundary is enforced separately from the metrics:

```bash
python3 scripts/check_core_boundary.py --root .
python3 scripts/check_core_boundary.py --root . --list
```

The baseline is `scripts/core_boundary_baseline.txt`. It is a ratchet: it prevents new prohibited
dependencies, not a statement that every historical use has already been removed.

## Manual checks

Metrics do not replace these checks:

- Run compiler and test suites on a clean build.
- Test network loss, recovery, interrupted streams, and buffer blips.
- Test star import/export, notes, history, and restart persistence.
- Audit signal connections for lifetime and disconnect behavior.
- Profile actual station switching, searching, and jukebox playback before optimizing.
- Measure memory growth over repeated UI/list creation in the presentation process.
