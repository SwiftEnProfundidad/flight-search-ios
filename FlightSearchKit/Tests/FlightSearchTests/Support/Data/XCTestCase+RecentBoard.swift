import FlightData
import FlightDomain
import Foundation
import XCTest

extension XCTestCase {
    func makeSUT(replies: [Result<BoardBatch, URLError>], file: StaticString = #filePath, line: UInt = #line)
        -> (sut: RecentBoard, feed: ScriptedFeed, clock: TestBoardClock) {
        let clock = TestBoardClock()
        let feed = ScriptedFeed(replies)
        trackForMemoryLeaks(feed, file: file, line: line)
        return (makeSUT(feed: feed, clock: clock, file: file, line: line), feed, clock)
    }

    func makeSUT(pending capacity: Int, file: StaticString = #filePath, line: UInt = #line)
        -> (sut: RecentBoard, feed: ControlledFeed, clock: TestBoardClock) {
        let clock = TestBoardClock()
        let feed = ControlledFeed(capacity)
        trackForMemoryLeaks(feed.calls, file: file, line: line)
        return (makeSUT(feed: feed, clock: clock, file: file, line: line), feed, clock)
    }

    func makeSUT(feed: some BoardFeed, clock: TestBoardClock = TestBoardClock(),
                 file: StaticString = #filePath, line: UInt = #line) -> RecentBoard {
        let sut = RecentBoard(feed: feed, now: clock.now)
        trackForMemoryLeaks(sut, file: file, line: line)
        return sut
    }

    func assertOffsets(_ expected: [Int], from feed: ScriptedFeed, file: StaticString = #filePath, line: UInt = #line) async {
        let requests = await feed.requests
        XCTAssertEqual(requests.map(\.offset), expected, file: file, line: line)
    }
}
