import Foundation
import SwiftData

@main struct Persisted {
    @MainActor static func main() throws {
        let root = URL(fileURLWithPath: CommandLine.arguments[1])
        let schema = Schema([PracticeCase.self, PracticeCodeReference.self])
        let config = ModelConfiguration(schema: schema, url: root.appendingPathComponent("fiction.store"), cloudKitDatabase: .none)
        do {
            let store = try ModelContainer(for: schema, configurations: config)
            for owner in ["alpha", "beta", "guest", "unknown"] {
                let record = PracticeCase(identifier: owner, title: "Fictional", ownerProfileID: owner)
                if owner == "unknown" { record.ownerProfileID = nil }
                store.mainContext.insert(record)
            }
            try store.mainContext.save()
        }
        let reopened = try ModelContainer(for: schema, configurations: config)
        let records = try reopened.mainContext.fetch(FetchDescriptor<PracticeCase>())
        precondition(records.count == 4)
        for id in ["alpha", "beta", "alpha", "", "guest"] {
            let visible = CaseList(cases: records, activeProfileID: id).visible
            guard visible == (id.isEmpty ? [] : [id]) else {
                print("FAIL profile", id, "saw", visible)
                exit(1)
            }
        }
        print("PASS reopened fictional SwiftData records and isolated case lists")
    }
}
