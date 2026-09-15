import Foundation

/// Minimal, dependency-free assertion harness.
///
/// WHY THIS EXISTS INSTEAD OF XCTEST: on this machine, both `swift test`
/// (SwiftPM's own `swift-package` binary fails to `dyld` load — a missing
/// symbol in its bundled BuildServerProtocol.framework) and the default
/// active SDK (`MacOSX27.0`, a beta SDK that doesn't match the installed
/// 6.3.3 compiler) are broken, independent of Xcode. See
/// docs/progress.md for the exact captured errors. `swiftc` itself works
/// fine once pointed at the matching `MacOSX26.5.sdk`. This harness lets
/// the scoring engine be exhaustively, mechanically verified today via a
/// plain `swiftc`-compiled executable (see Scripts/run_tests.sh) instead
/// of leaving it untested until Xcode is installed. Once Xcode/SwiftPM
/// work on this machine, port these `test_*()` functions into proper
/// `XCTestCase` methods (mechanical: `expectEqual` -> `XCTAssertEqual`)
/// so `swift test` also runs them — tracked in docs/progress.md.
final class TestRun {
    static var failureCount = 0
    static var assertionCount = 0
    static var failureMessages: [String] = []

    static func record(_ passed: Bool, _ message: @autoclosure () -> String, file: StaticString, line: UInt) {
        assertionCount += 1
        if !passed {
            failureCount += 1
            failureMessages.append("FAIL \(file):\(line): \(message())")
        }
    }
}

func expectTrue(_ value: Bool, _ message: String = "expected true", file: StaticString = #filePath, line: UInt = #line) {
    TestRun.record(value, message, file: file, line: line)
}

func expectFalse(_ value: Bool, _ message: String = "expected false", file: StaticString = #filePath, line: UInt = #line) {
    TestRun.record(!value, message, file: file, line: line)
}

func expectEqual<T: Equatable>(_ a: T, _ b: T, _ message: String = "", file: StaticString = #filePath, line: UInt = #line) {
    let text = message.isEmpty ? "expected \(b), got \(a)" : "\(message) — expected \(b), got \(a)"
    TestRun.record(a == b, text, file: file, line: line)
}

func expectNil<T>(_ value: T?, _ message: String = "expected nil", file: StaticString = #filePath, line: UInt = #line) {
    TestRun.record(value == nil, message, file: file, line: line)
}

func expectNotNil<T>(_ value: T?, _ message: String = "expected non-nil", file: StaticString = #filePath, line: UInt = #line) {
    TestRun.record(value != nil, message, file: file, line: line)
}

func fail(_ message: String, file: StaticString = #filePath, line: UInt = #line) {
    TestRun.record(false, message, file: file, line: line)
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
        TestRun.record(true, message, file: file, line: line)
    case .failure(let error):
        fail("expected success but got failure \(error). \(message)", file: file, line: line)
    }
}
