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

- **Search** waits 300 milliseconds for typing to settle. Editing cancels the previous task immediately. Cancelling the active search or page releases its loading state.
- **Cache** reuses each normalized query in memory for 180 seconds. Accented city spellings share one entry. Reading the board releases expired pages. The shipping URLSession disables HTTP caching. An incompatible continuation refreshes the list from its first page.
- **Architecture** keeps the search feature's domain, application, data and presentation in a local Swift package. The app owns composition and SwiftUI navigation. Detail renders the selected operation. [Design decisions](docs/architecture/decisions.md)
- **Acceptance** is organized in six English Gherkin files. Expand **BDD** in Xcode's Project navigator. The validation script matches each scenario against tests discovered by Xcode or SwiftPM. [Behavior specifications](specs/features) · [Verification history](docs/verification.md)

![Module dependencies](docs/architecture/dependencies.svg)

[Search, cancellation and cache sequence diagram](docs/architecture/search-lifecycle.svg)
