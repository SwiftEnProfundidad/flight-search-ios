# Flight board design

## Feature boundaries

The app composes the shipping URLSession transport, the shared repository and the presentation model. Search owns its input, rows, recovery controls and paging. The detail feature takes one immutable operation from navigation. Both views use native SwiftUI layout and scale with Dynamic Type.

| Component | Responsibility |
| --- | --- |
| FlightDomain | Service numbers, airport-local times, operation identity, the search policy and the reading and paging ports |
| FlightApplication | Continue from the visible page and apply the repository's replacement or append operation |
| FlightData | Build and decode CKAN requests, skip unusable rows and isolate shared cache state in an actor |
| FlightPresentation | Manage user intents, task lifetime, localization and observable main-actor state |

The repository has separate first-page and continuation ports. Both accept the same test doubles and production adapter through their public contracts. PageChange owns the decision to append or replace. Only the CKAN adapter knows how to encode exact service filters and word-prefix searches.

## Board semantics

The local airport appears at one end of every route. The data adapter removes prefixes already matched by that airport, sorts the distinct remaining words for the cache and asks CKAN to match them with its simple text analyzer. A local-only query reads the board without a text filter. Exact service numbers use separate carrier and number filters.

A flight number can recur. An operation is identified by its number, scheduled time, direction and counterpart airport. Incoming pages update operations that have the same identity and are sorted for display. The next offset advances by the number of raw records on the wire, including unusable ones. An empty raw page stops pagination.

The publisher supplies local wall times without a time-zone offset. Decoding validates the Gregorian components and display uses a fixed reference zone, preserving the airport clock when the phone moves. Missing or unreadable optional status and terminal fields leave the flight available. Recognized status reports use the passenger's language. Unrecognized text is preserved.

## Cancellation and cache

Each edit cancels the task that owns the current query or continuation. The same task awaits URLSession. A search revision owns the main-actor state. A cancellation of the current operation restores its control, while superseded work cannot publish. Both success and failure check cancellation before writing the cache. Releasing the model cancels any remaining task.

Each normalized query owns a snapshot with an edition and an exclusive three-minute deadline measured by a monotonic clock. Continuations carry the edition and raw offset. An older edition leads back to the current first page. When requests overlap, their request sequence protects the most recent successful result. Reading a query prunes expired payloads across the cache. While first-page readers overlap, the actor keeps the latest successful request sequence until the last reader finishes. If a continuation reports fewer records than the last accepted page or its range exceeds the new total, the repository invalidates the snapshot and fetches offset zero. The shipping transport uses an ephemeral session with HTTP caching disabled.

## Diagrams

![Module dependencies](dependencies.svg)

![Passenger search and pagination sequence](search-lifecycle.svg)
