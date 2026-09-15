import Foundation

var totalTests = 0
var suitesWithFailures: [String] = []

for (suiteName, tests) in allTestSuites {
    for (testName, run) in tests {
        totalTests += 1
        let failuresBefore = TestRun.failureCount
        run()
        if TestRun.failureCount > failuresBefore {
            suitesWithFailures.append("\(suiteName).\(testName)")
        }
    }
}

print("Ran \(totalTests) test functions, \(TestRun.assertionCount) assertions.")
if TestRun.failureCount == 0 {
    print("ALL PASS")
    exit(0)
} else {
    print("\(TestRun.failureCount) ASSERTION FAILURES in \(suitesWithFailures.count) test function(s):")
    for name in suitesWithFailures { print(" - \(name)") }
    print("---")
    for message in TestRun.failureMessages { print(message) }
    exit(1)
}
