# Flight Search

Search arrivals and departures at Tel Aviv’s Ben Gurion Airport by flight number, airline, city or airport. Try `TO París` for one carrier, `TLV` for the whole board, or `TLV Iberia` for flights matching Iberia. Open a flight to see its airline, origin, destination and scheduled local time. Available flights depend on the reporting window.

The app uses the Israel Airports Authority’s public CKAN flight board. Searches call `datastore_search` without an API key. [Dataset metadata](https://data.gov.il/api/3/action/package_show?id=flydata) · [Sample API response](https://data.gov.il/api/3/action/datastore_search?resource_id=e83f763b-b7d7-479e-b172-ae981ddc6de5&limit=1)

## Run

If you received `FlightSearch.bundle`, clone it from the directory containing the file.

~~~sh
git clone ./FlightSearch.bundle FlightSearch
cd FlightSearch
~~~

Open `FlightSearch.xcodeproj`, select the **FlightSearch** scheme and an iPhone simulator running iOS 17 or later, then press **⌘R**. The SwiftUI interface follows the device’s English or Spanish language preference. The project was verified with Xcode 26.3.

## Design

- `FlightDomain` defines flight models and repository protocols. `FlightApplication` coordinates pagination, `FlightData` adapts CKAN and owns the cache, and `FlightPresentation` manages screen state on the main actor. The app composes these modules and groups SwiftUI views by feature. [Architecture decisions](docs/architecture/decisions.md)
- **Each edit cancels the previous task immediately.** After 300 ms of stable input, the new search starts. Only the current search can publish results or an error. Cancelling a page request keeps the visible rows and allows a retry.
- **Cached pages share a 180-second deadline** from the first successful load. Queries that differ only by accents, word order or repeated prefixes reuse the same entry. After expiry, the next read fetches and caches a fresh first page. If the published total falls between pages, the list restarts at the first page. The ephemeral `URLSession` disables HTTP caching. [Search and pagination sequence](docs/architecture/search-lifecycle.svg)

![Module dependencies](docs/architecture/dependencies.svg)

## Tests

Press **⌘U** in **FlightSearch** for unit and deterministic UI tests. From the repository root, `./scripts/validate.sh` also checks BDD links and production coverage. Add `--live` to run the **FlightSearch-Live** scheme, which compares the two airports and local schedule of a specific occurrence with the live publisher record. An empty board skips the live journey. Unrecognizable published records fail the check.

~~~sh
./scripts/validate.sh --live
~~~

Expand **BDD** in Xcode’s Project navigator to read the 54 scenarios across six English Gherkin files. The verified suite passed 65 distinct XCTest methods across Xcode and SwiftPM. [Behavior specifications](specs/features) · [BDD and TDD verification history](docs/verification.md)
