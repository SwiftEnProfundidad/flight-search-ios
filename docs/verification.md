# Verification history

The six English Gherkin files cover passenger behavior and delivery validation. Xcode enumerates the enabled tests in the normal and live schemes. SwiftPM enumerates the host-only tooling tests. The original delivery at `4ffed39` contained 37 scenarios and 48 XCTest methods.

## Behavior-driven increments

The root commit `1fcfd34` contains the initial scenarios and design decision. Later scenarios and refinements have their own specification commits. The table records the first observed red and the passing implementation for each increment. A missing public Swift contract stopped compilation. A failed assertion ran the executable test and observed the wrong result. The launch, navigation and live rows ran on the simulator.

| Behavior | Observed red | Test commit | Green commit |
| --- | --- | --- | --- |
| Launch into search | Failed assertion | `f64e49a` | `081b47f` |
| Normalize search words and identify services | Missing public contract | `268f92d` | `8febe80` |
| Carrier shapes, suffixes and leading zeros | Failed assertion | `676bbf4` | `210e02d` |
| Calendar and timestamp validation | Missing public contract | `7a9a047` | `bca7532` |
| Operation identity and route direction | Missing public contract | `2ac5c9e` | `35eb6ab` |
| Input policy through a repository double | Missing public contract | `9c1c01f` | `38feeb4` |
| CKAN endpoint and filters | Missing public contract | `700cd3b` | `4c4b11d` |
| Wire records, optionals and raw counts | Missing public contract | `4410d53` | `f2ed56a` |
| Cache hit, expiry and retry | Missing public contract | `bf41ef8` | `05f7c70` |
| Cached and expired continuations | Missing public contract | `013dc34` | `2513cd6` |
| Cancellation before late success or failure | Failed assertion | `fedf094` | `9d19c82` |
| Overlapping reads finishing in reverse order | Failed assertion | `767e73f` | `8e5d0f0` |
| Chronology, identity and page merging | Missing public contract | `2eefe99` | `5b0c218` |
| Search states and retry | Missing public contract | `8e01f46` | `b2732df` |
| Edit, clear and return to the same query | Failed assertion | `37046e0` | `fd4d4ae` |
| Typing interval | Failed assertion | `984f43f` | `8ea5dd1` |
| Page actions, retry and changing city | Missing public contract | `de64cf0` | `a579c8b` |
| Device language and airport status | Missing public contract | `023518b` | `9960a4c` |
| Cancellation at the URLSession boundary | Missing public contract | `2261486` | `9e30203` |
| Detail, return navigation and accessibility size | Failed assertion | `6213e2c` | `0ed2d1a` |
| Shipping app with the public provider | Failed assertion | `f413e39` | `694b6ab` |
| Numeric or unreadable optional terminal | Failed assertion | `327c059` | `694b6ab` |
| Visible retry and empty search | Failed assertion | `84f235e` | `bc01857` |
| Obsolete response after the newer window expires | Failed assertion | `5e2f1c8` | `37514a0` |
| Continuation through the application port | Missing public contract | `45a304c` | `4c5d25e` |
| Releasing the model cancels its request | Failed assertion | `35f6df4` | `685182a` |

## Refactoring and regression

Cache and presentation tests share typed `makeSUT` factories. Owned actors, models and controlled request objects are weakly checked from XCTest teardown with `trackForMemoryLeaks`. Value types are exercised through their public initializers and behavior. Simulator tests share one app driver. Test fixtures can complete an earlier request after a newer one. A controlled wait verifies the exact typing interval without sleeping.

The paging refactor in `c90d1d4` moved the append-or-replace decision to PageChange. Factory refactors in `4a82e6a`, `744f900`, `118b000` and `c332b1b` passed their suites. The boundary checks in `6dec9b0` verified existing behavior, including a mixed-language device and a continuation expiring during transfer.

The live journey exposed a wire mismatch. The public dataset supplied the terminal as an integer, while the initial sample used a string. The focused regression at `327c059` reproduced the missing flight. Commit `694b6ab` passed both the regression and the real journey.

## Code review regressions

The review scenarios and amended acceptance criteria were committed in `f1c9509`. The table identifies the red input and the check that exercises the corrected behavior. The negative controls ran in separate checkouts.

| Behavior | Red observation | Passing behavior |
| --- | --- | --- |
| City spelling | París used a different query and cache key from Paris | Both spellings send one `paris:*` request |
| Airport status | Three known values appeared untranslated | NOT FINAL, FINAL and EARLY follow the detail language |
| Board shrinkage | A continuation reported 49 after 50 visible flights | Fetching offset zero replaces both the visible rows and the total |
| Caller cancellation | The active search and footer stayed busy | The search returns to idle and pagination can retry the same cursor |
| Cache ownership | Expired payloads survived other reads and the default HTTP configuration retained a URL cache | Reads release expired snapshots and the shipping session bypasses HTTP caching |
| Sample transport | Looking up IB0412 returned IB0398 | Both the carrier and exact flight number must match |
| Public provider sampling | An incomplete record invalidated the entire sample | Independently usable records can be selected from a mixed page |
| HTTP error | Removing the status check accepted a 503 with a valid success payload | The adapter test distinguishes HTTP, envelope and JSON failures |
| Typing interval | Removing the pre-search cancellation check sent an extra query | The recording repository completes both calls and the test fails promptly |
| URLSession cancellation | Breaking cancellation propagation left the transfer running | The test fails at its deadline and closes its session |
| Large text | A single-line value preserved the accessibility string while clipping the visible name | The simulator test checks both VoiceOver and text recognized in the rendered field |
| Test discovery | Removing a source from the build phase left its test in the source tree | Both Xcode schemes enumerate enabled tests and validation reports the missing method |
| Simulator selection | A booted iOS 16 device outranked a compatible device | Scheme eligibility and the deployment target are checked before boot state |

Domain and presentation regressions were introduced in `c4cc55f`. Cache lifetime and transport policy have further checks in `db3905f`. The simulator and provider tests begin in `af75c42`, the negative controls for asynchronous and wire errors in `e6164ae`, and the host validation tests in `6270484`.

## Airport searches and changing board totals

The acceptance changes in `235c4a7` cover short airline prefixes, the local end of a route, equivalent searches, withdrawn flights, unreadable status, recurring services and simulator identification. Five package tests failed against the previous search and paging behavior in `1eb6cfa`. The host fixture in `c7a882d` also failed when an iPad had an iPhone display name. The fixes in `80de1e2` passed the package suite.

| Regression | Observable result |
| --- | --- |
| The default text analyzer ignored TO in TO París | Both prefixes reach CKAN with its simple analyzer. Exact service filters preserve the reported number. |
| Searching for the local airport returned no flights | TLV and Tel Aviv can browse the entire board. Adding Iberia keeps its airline filter. |
| Reordering words caused a second network request | Reordered or repeated prefixes reuse both saved pages while the feed is unavailable. |
| Withdrawing A from A, B, C left A, B visible | A drop from three flights to two reloads B, C. A drop after an intervening increase also starts at offset zero. |
| A numeric status hid an otherwise valid flight | The operation and terminal remain available when the status is missing, null or another JSON type. |
| Unreadable records caused a successful skip | A first page reporting zero records may skip. Exhausting nonempty records without a navigable operation fails the live check. |
| A repeated number opened the first occurrence | The simulator opens the row with the published number, route and local date and time. The detail must match both airports and that schedule. |
| Renaming a simulator changed which destination ran | Selection uses the CoreSimulator device type, scheme eligibility and deployment target before preferring a booted iPhone. |

The two simulator regressions ran red in `0c1717d` and passed with `b1917ad`. The deterministic journey samples the second day of a recurring service. The live journey independently reads the provider's raw record and exercises the shipping app. The sampling fixture also rejects padded carrier and flight numbers that exact CKAN filters cannot look up. That check failed at `092662b` before the sampler preserved the raw service key. In an isolated checkout, swapping the detail airports and substituting a fixed time caused three separate assertion failures in the real-provider journey.

## Punctuated airport names and publication changes

The regression tests in FS62–FS64 first reproduced three problems. A prefix search missed a flight to J.F.KENNEDY, an offset read returned IB2 after a new first page showed IB3, and paging through a 151-row fixture transferred 1,351 rows. The corrected fixture returns both Kennedy matches, continues with IB4, and transfers the 151 rows once. The tests also exercise overlapping opens, failed refreshes and changes to an earlier flight's details. FS65 covers a growing board with an unchanged visible prefix. FS66 rejects a direct search containing only separators before it can reuse the full-board cache.

On 9 December 2026 the live board contained 2,175 operations. The passenger repository found 111 Kennedy matches and browsed the whole board with one transfer of flight rows and 44 requests for the publication fingerprint across both searches. The board size and flights depend on the time of the request.

A separate check replayed that publication against the Release adapter. A Python reference built an index of all observed word prefixes and calculated expected rows for 6,213 keyword queries and 873 exact-service queries. All 160,645 ordered flight comparisons agreed, including route, schedule, terminal and status.

An independent paging check exercised 4,680 transitions using whole-board, exact-service and keyword searches. It introduced insertions, withdrawals, reordering, duplicates, unreadable rows, and terminal and status changes at different positions. For page sizes one through four it checked every reachable continuation of the starting board, whether the page appended or restarted, and the final rows and total.

The local validation linked 67 Gherkin scenarios, passed the simulator and live-provider tests, and measured 764 of 769 executable product lines (99.35%). A clean source copy also passed all 73 SwiftPM tests and built in Release for an unsigned generic iOS device.

FS26 also exercises cancellation through the public feed. With a controlled transport, cancelling an initial open or a later refresh and then delivering a timeout produced two failing assertions. The adapter now reports cancellation in both cases. The test retries the initial open and reads the saved edition after cancelling the refresh. The adapter tests use weak teardown checks for their feeds and publisher doubles.

In an isolated copy, removing the update to the first page's count made the FS65 test report seven flights after the board had grown to nine. This control was run after implementation. The FS27 simulator journey also runs the system text contrast audit on the flight detail at the largest Dynamic Type setting.

With Xcode 26.3 and Swift 6.2.4, all 74 SwiftPM tests passed. Local validation linked 67 scenarios, passed the simulator and live-provider suites, and measured 769 of 775 executable product lines (99.23%). The unsigned iOS Release build succeeded.

## Reproduce

Run `./scripts/validate.sh --live` from the repository root. The command prints its evidence directory, checks Xcode's BDD group, runs SwiftPM and simulator XCTest, checks production line coverage and exercises the live board. Inspect the resulting `Checks.xcresult` and `Live.xcresult` in Xcode. The live check requires network access and a nonempty public board.
