# Flight Search

Search arrivals and departures at Tel Aviv’s Ben Gurion Airport by flight number, airline, city or airport. Try `TO París` to match both word prefixes, `IB 0398` for an exact flight number, or `TLV` for the whole board. Open a flight to see its airline, origin, destination and scheduled local time. Available flights depend on the reporting window.

The app reads the Israel Airports Authority’s public CKAN flight board without an API key. A fixed read-only DataStore query returns the ordered flights, their count and a content fingerprint from one publication. Searches include airport names such as `NEW YORK - J.F.KENNEDY` when you enter `Kennedy`. [Dataset metadata](https://data.gov.il/api/3/action/package_show?id=flydata) · [Sample API response](https://data.gov.il/api/3/action/datastore_search?resource_id=e83f763b-b7d7-479e-b172-ae981ddc6de5&limit=1)

## Run

If you received `FlightSearch.bundle`, clone it from the directory containing the file.

~~~sh
git clone ./FlightSearch.bundle FlightSearch
cd FlightSearch
~~~

Open `FlightSearch.xcodeproj`, select the **FlightSearch** scheme and an iPhone simulator running iOS 17 or later, then press **⌘R**. The SwiftUI interface follows the device’s English or Spanish language preference. The project was verified with Xcode 26.3.

## Architecture

### Flight search feature

![Flight Search feature detail. SearchBoard uses FindFlights for the first page and LoadNextFlights for later pages. Both use the same RecentBoard. Below the four layers, the composition and navigation panel shows how a selected FlightOperation reaches FlightDetailView.](docs/architecture/flight-search-feature-detail.drawio.png)

`FlightBoardRoot` injects the same `RecentBoard` into both use cases. Selecting a row passes its `FlightOperation` to the detail screen through SwiftUI navigation. [Full-size diagram](docs/architecture/flight-search-feature-detail.drawio.png) · [Editable draw.io source](docs/architecture/flight-search-feature-detail.drawio) · [Composition root](App/Composition/Assembly/FlightBoardRoot.swift)

### Module dependencies

![The app shell composes FlightPresentation, FlightApplication, FlightData and FlightDomain. Dashed arrows between panels point from each importer to its dependency.](docs/architecture/architecture-overview.drawio.png)

The SwiftUI views belong to the app target. `SearchBoard` lives in `FlightPresentation`, `FindFlights` in `FlightDomain`, and `LoadNextFlights` in `FlightApplication`. [Full-size diagram](docs/architecture/architecture-overview.drawio.png) · [Editable draw.io source](docs/architecture/architecture-overview.drawio) · [Package manifest](FlightSearchKit/Package.swift)

### Search behavior

- **Each edit cancels the previous task immediately.** After 300 ms of stable input, the new search starts. Only the current search can publish results or an error. Cancelling a page request keeps the visible rows and allows a retry. [Search cancellation sequence](docs/architecture/search-lifecycle.svg)
- **Cached pages share a 180-second deadline** from the first successful load. Keyword searches filter one publication and serve subsequent pages from memory. Case, accents, word order and repeated prefixes share an entry. When a continuation reads the publisher again, a smaller total or a change to an earlier flight refreshes the list. [Live pagination sequence](docs/architecture/pagination.svg)

## Tests

Press **⌘U** in **FlightSearch** for unit and deterministic UI tests. From the repository root, `./scripts/validate.sh` also checks BDD links and production coverage. Add `--live` to run the **FlightSearch-Live** scheme, which compares the two airports and local schedule of a specific occurrence with the live publisher record. An empty board skips the live journey. Unrecognizable published records fail the check.

~~~sh
./scripts/validate.sh --live
~~~

Expand **BDD** in Xcode’s Project navigator to read the English Gherkin scenarios and their linked XCTest methods. [Behavior specifications](specs/features) · [BDD and TDD verification history](docs/verification.md)
