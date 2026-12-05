<!--
SPDX-License-Identifier: GPL-3.0-or-later
-->

# radio-browser.info API Integration

This document describes the radio-browser.info API behavior implemented by `tuner-core`.

Primary source files:

- `src/Providers/RadioBrowser.vala`
- `src/Providers/RadioBrowserServers.vala`
- `src/Controllers/DirectoryController.vala`
- `src/Services/HttpClient.vala`
- `src/Services/ServerSelector.vala`
- `src/Models/Station.vala`

## Protocol

Tuner uses HTTPS and JSON under `/json/` on a radio-browser.info server.

HTTP requests use `Tuner.user_agent()`. The current user-agent form is:

```text
<app id>/<app version> (pkg: <packaging>; os: <distribution>) tuner-core/<core version>
```

The presentation selects the packaging value and application version. The core detects Flatpak, Snap, and
AppImage environments when an explicit packaging value is not supplied.

## Server discovery

The provider discovers servers in this order:

1. DNS SRV lookup for `_api._tcp.radio-browser.info`;
2. `https://all.api.radio-browser.info/json/servers` when SRV discovery returns no names;
3. `de2.api.radio-browser.info` as a reserve entry when fewer than two servers are known.

At initialization, `ServerSelector` probes up to three candidates through `/json/stats` and selects the
first successful server. Its `/json/stats` response is reused as startup statistics.

The query work gate remains closed until server selection finishes. No directory query is sent before a
server is ready.

## Server health

Server health is tracked through:

- successful requests raise the server's health score;
- repeated failures degrade or retire the server;
- a retired server enters a five-minute cooling period;
- healthy servers rank ahead of cooling servers;
- a new server choice is made after retirement.

The exact constants and cooling behavior are implemented in `ServerPool`, `ServerSelector`, and
`RadioBrowser`. Their behavior is covered by the `/pool/*`, `/selector/*`, and `/connection/*` core tests.

## Catalogue endpoints

| Endpoint | Use |
|---|---|
| `GET /json/stats` | Startup probe and provider statistics |
| `GET /json/stations/search` | Station discovery, search, country, tag, trending, popular, and random lists |
| `GET /json/stations/byuuid` | Starred-station synchronization and station UUID lookup |
| `GET /json/tags` | Random explore-tag selection |
| `GET /json/url/<stationuuid>` | Fire-and-forget listening/click event |
| `GET /json/vote/<stationuuid>` | Fire-and-forget star/vote event |
| `GET /json/servers` | Fallback server discovery |

The provider does not use `/json/countries`, `/json/languages`, `/json/states`, `/json/add`, broken-check
endpoints, alternate output formats, or the server's ranked convenience endpoints.

## Search parameters

The station search query contains:

- `limit`;
- `offset`;
- `order`;
- `hidebroken=true`;
- `reverse=true|false`, except for random order;
- `name=<text>` for text search;
- `countrycode=<code>` for country filtering;
- `tagList=<tag[,tag]>` and `tagExact=false` for tag filtering.

Text and tag values are percent-encoded. Commas in tag lists are retained as separators.

Directory sorting is selected through `DataProvider.SearchParams`:

| List | Order |
|---|---|
| Discover | `random` |
| Trending | `clickcount` |
| Popular | `votes` |
| Country | `clickcount` plus `countrycode` |
| Tag | `votes` plus `tagList` |
| Text search | `clickcount` plus `name` |

The directory requests `DIRECTORY_LIMIT + 1` stations per page. The extra station determines whether another
page exists.

## Station fields

`Station.basic(Json.Node)` reads the station fields used by the core, including:

- `stationuuid`, `name`, `changeuuid`;
- `url`, `url_resolved`, `homepage`, `favicon`;
- `tags`, `country`, `countrycode`, `state`, `language`, `languagecodes`;
- `codec`, `bitrate`, `hls`;
- `votes`, `clickcount`, `clicktrend`;
- `lastcheck*`, `lastlocalchecktime`, `ssl_error`;
- `geo_lat`, `geo_long`;
- `has_extended_info`.

Null or missing text values are treated as empty strings where the model permits. `id`, `location`, and
`title` are accepted for older locally stored stations, not as primary API response fields.

The core uses station data for playback, sorting, persistence, notes, history, and station-change
comparison. Presentation code controls how fields are displayed.

## Retry behavior

Station catalogue queries make at most three attempts:

- no HTTP response or 5xx responses are retryable;
- 4xx responses are not retried;
- a retry moves to the next discovered server when possible;
- one 300 ms interval is used per retry attempt;
- a retry on the same sole server is allowed.

Invalid URIs and parse errors return an empty station set. Failed catalogue requests can therefore look
like successful searches that found no stations. `StationSet.next_page_async()` advances its offset only
after a non-empty page, preventing empty failed pages from skipping a later page.

## Click and vote behavior

Listening clicks and star votes are fire-and-forget and use low priority. They are sent without a
cache-busting parameter.

- A click is sent when a different station starts playing from the last station played in the session.
- Replaying the station that was just active does not send another session click.
- Going to another station and back sends a click again.
- A star sends one provider vote at the time it is explicitly starred.
- Loading or importing starred stations does not vote.
- `do-not-vote` disables both listening clicks and voting.

The core sends the provider events it has already been asked to send. The API server is responsible for
its own repeated-IP/rate-limit policy.

## Cache busting

Most catalogue, tag, stats, and server-discovery requests append a `nocache=<timestamp>` parameter.
Listening and vote endpoints are sent without it because they are event endpoints and have no catalogue
query semantics.

## Wire and stats handling

`/json/stats` is read for:

- station and tag counts;
- `supported_version`;
- `software_version`.

The core expects wire version `1`. A server reporting another wire version emits a warning instead of
silently changing parsing behavior. Statistics availability and refresh behavior are provider
implementation details; presentations should not assume the counts refresh after every server change.

## Not implemented

The core does not currently implement:

- live countries or languages endpoints;
- state, codec, language, bitrate, or HTTPS-only search facets;
- server `checks`, `checks/<uuid>`, or broken-station reporting;
- station submission;
- alternate API output formats;
- live ranked convenience endpoints;
- advanced location or geo search.

These are presentation or provider feature possibilities, not current core behavior.

## API citizen behavior

- Use the speaking application User-Agent.
- Use HTTPS and discovered servers.
- Retry only retryable failures and move to another server where possible.
- Keep the retry and server-cooling limits bounded.
- Avoid sending provider usage events while `do-not-vote` is enabled.
- Do not assume a failed response can always be distinguished from an empty search result.
