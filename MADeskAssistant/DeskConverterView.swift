import SwiftUI

struct DeskConverterView: View {
    @State private var group = DeskMeasure.mass

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Picker("Measurement", selection: $group) {
                ForEach(DeskMeasure.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }.pickerStyle(.menu)
            ConversionPanel(group: group).id(group)
        }
    }
}

private struct ConversionPanel: View {
    let group: DeskMeasure
    @State private var input = ""
    @State private var source = 0
    @State private var target = 1

    var body: some View {
        let units = group.units
        let from = units[source].name
        let to = units[target].name
        VStack(alignment: .leading, spacing: 14) {
            Text(group.hint).font(.callout)
            HStack {
                Picker("From", selection: Binding(get: { source }, set: { next in
                    if next == target { target = source }
                    if next != source { input = "" }
                    source = next
                })) {
                    ForEach(units.indices, id: \.self) { i in Text(units[i].name).tag(i) }
                }.labelsHidden().accessibilityLabel("From unit")
                Button {
                    let previous = source
                    source = target
                    target = previous
                    input = ""
                } label: {
                    Image(systemName: "arrow.left.arrow.right")
                }.accessibilityLabel("Swap units and clear value").help("Swap units and clear value")
                Picker("To", selection: $target) {
                    ForEach(units.indices.filter { $0 != source }, id: \.self) { i in Text(units[i].name).tag(i) }
                }.labelsHidden().accessibilityLabel("To unit")
            }.pickerStyle(.menu)
            TextField("Value in " + from, text: $input)
                .textFieldStyle(.roundedBorder).font(.title3)
                .accessibilityLabel("Value in " + from)
            HStack {
                Button("Try example") { source = 0; target = 1; input = group.sample }
                Button("Clear") { input = "" }.disabled(input.isEmpty)
            }
            if let number = group.parse(input), let answer = group.convert(number, from: from, to: to) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(number.description + " " + from).font(.headline)
                    Text(DeskMeasure.display(answer) + " " + to)
                        .font(.title.bold()).monospacedDigit().textSelection(.enabled)
                    Text(group.formula(from: from, to: to)).font(.callout)
                }.frame(maxWidth: .infinity, alignment: .leading).padding()
                    .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
                if units.count > 2 {
                    Text("Other equivalents").font(.headline)
                    ForEach(units.indices.filter { $0 != source && $0 != target }, id: \.self) { i in
                        if let value = group.convert(number, from: from, to: units[i].name) {
                            Button {
                                target = i
                            } label: {
                                Text(DeskMeasure.display(value) + " " + units[i].name).monospacedDigit()
                            }.accessibilityHint("Select as result unit")
                        }
                    }
                }
            } else if !input.isEmpty {
                Label("Check the range and units. Use up to nine digits on each side of a decimal point, with a leading zero and no commas.", systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.orange)
            }
        }
    }
}
