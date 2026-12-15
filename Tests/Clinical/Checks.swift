import Foundation

struct Checks {
    private var total = 0
    private var failures = 0

    mutating func expect<T: Equatable>(_ id: String, _ actual: T, _ expected: T) {
        total += 1
        if actual == expected {
            print("PASS  \(id)")
        } else {
            failures += 1
            print("FAIL  \(id) expected \(String(reflecting: expected)), got \(String(reflecting: actual))")
        }
    }

    func finish(expected: Int) -> Never {
        print("\(total - failures)/\(total) passed (expected \(expected) checks)")
        exit(total == expected && failures == 0 ? 0 : 1)
    }
}
