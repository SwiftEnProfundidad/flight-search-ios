# Flight Search

A traveller can search the Israel Airports Authority's Ben Gurion flight board by flight number, airport, city or airline, browse matches, and inspect one operation. This is a public board for Tel Aviv arrivals and departures. Coverage depends on the publisher's reporting window.

The initial screen has an editable search field and a list. A selection shows the flight number, airline, route and scheduled local time. Each edit cancels older work. Repeating a search within three minutes reuses memory. An unavailable board or a later page can be retried. English and Spanish follow the device language order.

## Acceptance and test plan

The authoritative examples live in `specs/features`. Each scenario names an observable result and its XCTest. Domain tests exercise the search policy through a repository double. Data tests use a controlled clock, remote responses and the published JSON shape. Presentation tests control typing and completion order. Simulator UI tests enter through the app to cover opening, navigation, localization and accessibility. A separate live check exercises the public endpoint. A live result depends on the publisher and the simulator's network.

The board matches every word prefix against the flight number, airline, city or airport, including short carrier codes. A search for Kennedy includes airports listed as J.F.KENNEDY. Passengers can search either end of the route, including the local airport on its own. Case, accents, word order and repeated words share the same results. Once a keyword search has filtered a publication, all its pages are available in memory until the three-minute deadline.

For a whole-board or exact-service search, loading more can read the publisher again. If that read shows an earlier flight has changed, including its status or terminal, or a smaller total invalidates the displayed range, the app refreshes the first page. An internally inconsistent response can be retried. Cancelling a load restores the corresponding control.
