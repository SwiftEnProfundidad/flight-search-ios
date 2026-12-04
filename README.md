# Flight Search

Search arrivals and departures at Ben Gurion Airport by service number, airline, city or airport. Select a row to see its route, airline and scheduled local time. Try `MAD`, `Barc` or a flight number from the current board. The app reads the Israel Airports Authority's public CKAN dataset without credentials. [Public flight board](https://data.gov.il/dataset/flydata)

## Run

Open `FlightSearch.xcodeproj`, select the **FlightSearch** scheme and an iPhone simulator, then press **⌘R**. The project targets iOS 17 and later and was verified with Xcode 26.3. English and Spanish follow the device's preferred languages.

Press **⌘U** for the unit and deterministic UI suites. The **FlightSearch-Live** scheme exercises the shipping app against a service number sampled from the provider. The full command-line checks are available from the repository root.

~~~sh
./scripts/validate.sh
./scripts/validate.sh --live
~~~

## Design

- **Search** waits 300 milliseconds for typing to settle. Editing cancels the previous task immediately. Late results and errors cannot replace the current board.
- **Cache** lives in memory for 180 seconds per normalized query. Pages share their first page's deadline. A renewed board replaces an expired list. A valid cached page is served without a network request.
- **Architecture** keeps the search feature's domain, application, data and presentation in a local Swift package. The app owns composition and SwiftUI navigation. Detail renders the selected operation. [Design decisions](docs/architecture/decisions.md)
- **Acceptance** is organized in five Gherkin files. Expand **BDD** in Xcode's Project navigator. Each scenario references its XCTest. [Behavior specifications](specs/features) · [Verification history](docs/verification.md)

![Module dependencies](docs/architecture/dependencies.svg)

[Search, cancellation and cache sequence diagram](docs/architecture/search-lifecycle.svg)
