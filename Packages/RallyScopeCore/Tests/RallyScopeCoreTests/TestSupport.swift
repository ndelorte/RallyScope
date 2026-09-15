import Foundation
import XCTest

// Thin wrappers around XCTAssert so every test body reads the same
// regardless of assertion style, and so `file`/`line` still point at the
// actual call site inside Xcode's test navigator.

func expectTrue(_ value: Bool, _ message: String = "", file: StaticString = #filePath, line: UInt = #line) {
    XCTAssertTrue(value, message, file: file, line: line)
}

func expectFalse(_ value: Bool, _ message: String = "", file: StaticString = #filePath, line: UInt = #line) {
    XCTAssertFalse(value, message, file: file, line: line)
}

func expectEqual<T: Equatable>(_ a: T, _ b: T, _ message: String = "", file: StaticString = #filePath, line: UInt = #line) {
    XCTAssertEqual(a, b, message, file: file, line: line)
}

func expectNil<T>(_ value: T?, _ message: String = "", file: StaticString = #filePath, line: UInt = #line) {
    XCTAssertNil(value, message, file: file, line: line)
}

func expectNotNil<T>(_ value: T?, _ message: String = "", file: StaticString = #filePath, line: UInt = #line) {
    XCTAssertNotNil(value, message, file: file, line: line)
}

func fail(_ message: String, file: StaticString = #filePath, line: UInt = #line) {
    XCTFail(message, file: file, line: line)
}

/// `Result` has no stdlib `Equatable` conformance, so failures/successes are
/// asserted by pattern matching instead of `expectEqual`.
func expectFailure<S, F: Equatable>(_ result: Result<S, F>, _ expected: F, _ message: String = "", file: StaticString = #filePath, line: UInt = #line) {
    switch result {
    case .failure(let error):
        expectEqual(error, expected, message, file: file, line: line)
    case .success:
        fail("expected failure \(expected) but got success. \(message)", file: file, line: line)
    }
}

func expectSuccess<S, F>(_ result: Result<S, F>, _ message: String = "", file: StaticString = #filePath, line: UInt = #line) {
    switch result {
    case .success:
        break
    case .failure(let error):
        fail("expected success but got failure \(error). \(message)", file: file, line: line)
    }
}
