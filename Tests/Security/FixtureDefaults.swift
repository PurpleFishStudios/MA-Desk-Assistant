import Foundation

/// Persist the defaults operations used by the profile methods in a disposable
/// plist. No system preferences domain is created or modified by this fixture.
final class FixtureDefaults {
    private let file: URL
    private var values: [String: Any]

    init(file: URL) throws {
        self.file = file
        if FileManager.default.fileExists(atPath: file.path) {
            let data = try Data(contentsOf: file)
            let plist = try PropertyListSerialization.propertyList(from: data, format: nil)
            guard let saved = plist as? [String: Any] else { throw CocoaError(.fileReadCorruptFile) }
            values = saved
        } else {
            values = [:]
        }
    }

    func set(_ value: Any, forKey key: String) { values[key] = value }
    func string(forKey key: String) -> String? { values[key] as? String }
    func bool(forKey key: String) -> Bool { values[key] as? Bool ?? false }
    func data(forKey key: String) -> Data? { values[key] as? Data }

    func save() throws {
        let data = try PropertyListSerialization.data(fromPropertyList: values, format: .binary, options: 0)
        try data.write(to: file, options: .atomic)
    }
}
