# Flight board design

## Feature boundaries

The app composes the shipping URLSession transport, the shared repository and the presentation model. Search owns its input, rows, recovery controls and paging. The detail feature takes one immutable operation from navigation. Both views use native SwiftUI layout and scale with Dynamic Type.

| Component | Responsibility |
| --- | --- |
| FlightDomain | Service numbers, airport-local times, operation identity, the search policy and the reading and paging ports |
| FlightApplication | Continue from the visible page and apply the repository's replacement or append operation |
| FlightData | Build and decode CKAN requests, skip unusable rows and isolate shared cache state in an actor |
| FlightPresentation | Manage user intents, task lifetime, localization and observable main-actor state |

The first-page use case calls `FlightRepository`. The continuation calls `FlightPaging`. In production, `RecentBoard` implements both ports and decides whether to append a page or replace the list. `LoadNextFlights` applies that `PageChange` to the visible page. `CKANBoard` reads the publication and filters its rows locally for both exact services and word prefixes.

## Board semantics

The local airport appears at one end of every route. The adapter removes prefixes matched by that airport and tokenizes the full publication and the remaining search words with the same punctuation, case and accent rules. A nonempty list of separators is rejected before looking in the cache. It filters carrier, flight number, airline, airport code, airport name and city. Exact services compare the two raw fields independently, preserving leading zeros. Each successful open installs an immutable result for subsequent offset reads of the normalized query within its three-minute lifetime.

A fixed SQL statement returns one aggregate containing the ordered rows, raw count and fingerprint. The adapter checks the count before filtering. The fingerprint covers the same ordered fields, including status and terminal. A separate fixed statement returns just the fingerprint when another search or a live continuation checks for an update. A changed fingerprint triggers one new complete read with its own count and fingerprint. A failed or cancelled read leaves the previous edition available.

A flight number can recur. An operation is identified by its number, scheduled time, direction and counterpart airport. Incoming pages update operations that have the same identity and are sorted for display. The next offset counts matching source records, including unusable or duplicate rows. On a changed live publication, the repository compares the previously delivered range with the new snapshot, including order and visible fields. A changed prefix or a smaller total starts a new edition. Growth beyond that range preserves the cursor and updates the total.

The publisher supplies local wall times without a time-zone offset. Decoding validates the Gregorian components and display uses a fixed reference zone, preserving the airport clock when the phone moves. Missing or unreadable optional status and terminal fields leave the flight available. Recognized status reports use the passenger's language. Unrecognized text is preserved.

## Cancellation and cache

Each edit cancels the task that owns the current query or continuation. The same task awaits URLSession. A search revision owns the main-actor state. A cancellation of the current operation restores its control, while superseded work cannot publish. Both success and failure check cancellation before writing the cache. Releasing the model cancels any remaining task.

Each normalized query owns a snapshot with an edition and an exclusive three-minute deadline measured by a monotonic clock. Continuations carry the edition and raw offset. An older edition leads back to the current first page. When requests overlap, their request sequence protects the most recent successful result. Reading a query prunes expired payloads across the cache. While first-page readers overlap, the actor keeps the latest successful request sequence until the last reader finishes. If a continuation reports fewer records than the last accepted page or its range exceeds the new total, the repository invalidates the snapshot and fetches offset zero. The shipping transport uses an ephemeral session with HTTP caching disabled.

## Diagrams

### Flight search feature

![Four layers connect the search and paging use cases to the live flight board. The lower panel follows assembly and the selected flight through navigation.](flight-search-feature-detail.drawio.png)

`FlightSearchApp` creates the live feed. `FlightBoardRoot` owns the observable model and supplies it to the search view. The results list passes the selected operation through the navigation stack to `FlightDetailView`. [Editable feature diagram](flight-search-feature-detail.drawio) · [Composition root](../../App/Composition/Assembly/FlightBoardRoot.swift) · [Search view](../../App/Features/FlightSearch/Presentation/SearchBoardView.swift)

### Module dependencies

![The app target composes the four Swift package modules. Dashed arrows point to direct dependencies.](architecture-overview.drawio.png)

[Editable module diagram](architecture-overview.drawio) · [Vector image](dependencies.svg) · [Package manifest](../../FlightSearchKit/Package.swift)

### Cancelling a search

Editing Madrid to Rome cancels the in-flight Madrid request. After the debounce, Rome can use a cached first page. The model checks the current revision before it presents any result.

![An edit cancels the Madrid request. Only the current Rome search can publish its cached page.](search-lifecycle.svg)

[Editable cancellation sequence](search-lifecycle.mmd)

### Loading the next page

This sequence follows the first request for a new offset in a whole-board or exact-service search with a current cursor. The adapter checks the fingerprint before fetching rows again. The repository compares the previously delivered rows and total to decide whether to append or restart at page one. Revisiting a delivered offset uses the cached page. Keyword searches page through their cached publication.

![A live continuation checks the publisher fingerprint. An unchanged prefix with a stable or larger total permits an append. A changed prefix or a smaller total replaces the list.](pagination.svg)

[Editable pagination sequence](pagination.mmd)
