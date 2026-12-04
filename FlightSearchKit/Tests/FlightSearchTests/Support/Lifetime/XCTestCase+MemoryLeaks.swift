import XCTest

extension XCTestCase {
    func trackForMemoryLeaks<T: AnyObject & Sendable>(_ instance: T, file: StaticString = #filePath, line: UInt = #line) {
        addTeardownBlock { [weak instance] in
            XCTAssertNil(instance, "Expected \(T.self) to be released by teardown", file: file, line: line)
        }
    }
}
