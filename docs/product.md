# Flight Search

A traveller can search the Israel Airports Authority's Ben Gurion flight board by flight number, airport, city or airline, browse matches, and inspect one operation. This is a public board for Tel Aviv arrivals and departures. Coverage depends on the publisher's reporting window.

The initial screen has an editable search field and a list. A selection shows the flight number, airline, route and scheduled local time. Each edit cancels older work. Repeating a search within three minutes reuses memory. An unavailable board or a later page can be retried. English and Spanish follow the device language order.

## Acceptance and test plan

The authoritative examples live in `specs/features`. Each scenario names an observable result and its XCTest. Domain tests exercise the search policy through a repository double. Data tests use a controlled clock, remote responses and the published JSON shape. Presentation tests control typing and completion order. Simulator UI tests enter through the app to cover opening, navigation, localization and accessibility. A separate live check exercises the public endpoint. A live result depends on the publisher and the simulator's network.

The board matches every word prefix, including short carrier codes. Passengers can search either end of the route, including the local airport on its own. Changing the order or repeating a word reuses the saved pages. Accented city names share the same results and cache entry as their unaccented spelling. Cancelling an active operation restores the corresponding search or pagination control. If the published total drops between pages or contradicts the requested range, the app replaces the list with a fresh first page. Delivery checks compare the examples with the tests enabled in both Xcode schemes and the host tooling suite.
