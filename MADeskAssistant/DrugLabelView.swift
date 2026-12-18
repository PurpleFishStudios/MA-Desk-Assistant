import SwiftUI

struct DrugLabelView: View {
    let name: String
    let label: DrugLabel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Selected U.S. product • " + label.route).font(.headline)
                    Text(label.title).font(.subheadline)
                    Text("DailyMed • Version \(label.version) • Published \(label.published)").font(.caption)
                    Text("These study excerpts apply to the product above. The example brand on the card may differ. Tables, figures and some sections are omitted. Check the current full label before use.").font(.callout)
                    if !label.warning.isEmpty {
                        Label("Boxed warning", systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange).font(.headline)
                        Text(label.warning)
                    }
                    section("Indications and uses", label.uses)
                    if !label.supplement.isEmpty {
                        Text("Mechanism and side effects below are summarized from MedlinePlus. The remaining excerpts are from the OTC label.").font(.callout)
                    }
                    section("Mechanism of action", label.mechanism)
                    section("Side effects • selected reactions", label.effects)
                    section(label.supplement.isEmpty ? "Contraindications" : "Do not use • OTC label", label.avoid)
                    if let url = label.source {
                        Link("Open current label on DailyMed ↗", destination: url)
                    }
                    if !label.supplement.isEmpty,
                       let url = URL(string: "https://medlineplus.gov/druginfo/meds/" + label.supplement + ".html") {
                        Link("Mechanism and side effects • MedlinePlus ↗", destination: url)
                    }
                    Text("DailyMed Set ID\n" + label.setID).font(.caption).foregroundStyle(.secondary)
                }.textSelection(.enabled).padding().frame(maxWidth: 720, alignment: .leading)
            }
            .navigationTitle(name)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 500, idealWidth: 640, minHeight: 440, idealHeight: 660)
        #endif
    }

    private func section(_ title: String, _ content: String) -> some View {
        DisclosureGroup {
            Text(content).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 8)
        } label: {
            Text(title).font(.headline)
        }.padding().background(.thinMaterial, in: RoundedRectangle(cornerRadius: 14))
    }
}
