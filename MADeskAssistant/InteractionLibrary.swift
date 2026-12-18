import Foundation

nonisolated struct InteractionPair: Hashable {
    let first: String
    let second: String

    init(_ a: String, _ b: String) {
        first = min(a, b)
        second = max(a, b)
    }
}

struct InteractionExample: Identifiable {
    enum Category: Int, CaseIterable {
        case contraindicated, timing, avoid, review
        var title: String {
            switch self {
            case .contraindicated: "Contraindicated together"
            case .timing: "Time-dependent contraindication"
            case .avoid: "Label advises against combined use"
            case .review: "Interaction risk • review required"
            }
        }
    }
    let id: InteractionPair
    let category: Category
    let reason: String
    let source: String
    let section: String
    let classBased: Bool
}

enum InteractionLibrary {
    // Membership is explicit. Adding a catalog entry must never silently extend coverage.
    static let rules: [InteractionPair: InteractionExample] = {
        var result: [InteractionPair: InteractionExample] = [:]
        func add(_ source: String, _ others: [String], _ category: InteractionExample.Category,
                 _ message: String, _ section: String = "Drug interactions", byClass: Bool = false) {
            for other in others {
                let pair = InteractionPair(source, other)
                precondition(source != other && result[pair] == nil)
                result[pair] = InteractionExample(id: pair, category: category, reason: message,
                    source: source, section: section, classBased: byClass)
            }
        }
        let nsaids = ["Ibuprofen","Naproxen","Meloxicam","Celecoxib"]
        let ssriSNRI = ["Fluoxetine","Sertraline","Escitalopram","Citalopram","Paroxetine","Venlafaxine","Duloxetine","Desvenlafaxine"]
        let ace = ["Lisinopril","Enalapril","Benazepril","Captopril","Ramipril"]
        let arb = ["Losartan","Irbesartan","Olmesartan","Valsartan","Telmisartan"]
        let triptans = ["Sumatriptan","Rizatriptan","Naratriptan","Zolmitriptan","Eletriptan"]
        for statin in ["Simvastatin","Lovastatin"] {
            add(statin, ["Clarithromycin","Erythromycin"], .contraindicated,
                "The antibiotic inhibits CYP3A4. Higher statin exposure increases the risk of muscle injury, including rhabdomyolysis.", "Contraindications and drug interactions")
        }
        add("Simvastatin", ["Amlodipine"], .review,
            "This combination increases muscle injury risk. The simvastatin label includes a specific dose limit that requires professional review.")
        add("Clarithromycin", ["Amlodipine"], .review,
            "Clarithromycin can slow the breakdown of amlodipine. Low blood pressure and acute kidney injury have been reported.", "Warnings and precautions")
        add("Clarithromycin", ["Atorvastatin","Pravastatin"], .review,
            "The label calls for caution with these statins because of muscle toxicity risk. The restrictions depend on the statin.", "Warnings and precautions and drug interactions")
        add("Eletriptan", ["Clarithromycin"], .timing,
            "Clarithromycin can increase eletriptan exposure through CYP3A4 inhibition. The eletriptan label contraindicates use within at least 72 hours of clarithromycin treatment. This exercise does not evaluate actual timing.", "Contraindications")
        for (i, triptan) in triptans.enumerated() {
            add(triptan, Array(triptans.dropFirst(i + 1)), .timing,
                "Two triptans within 24 hours of one another are contraindicated. Their blood vessel narrowing effects may add together. No timing is checked here.", byClass: true)
            add(triptan, ssriSNRI, .review,
                "Serotonin syndrome has been reported when triptans are combined with SSRIs or SNRIs. Both affect serotonin signaling.", byClass: true)
        }
        for anticoagulant in ["Apixaban","Rivaroxaban"] {
            add(anticoagulant, ["Carbamazepine","Phenytoin"], .avoid,
                "The antiseizure drug induces P-gp and CYP3A enzymes, lowering anticoagulant exposure and potentially increasing clot risk.")
            add(anticoagulant, nsaids, .review,
                "Chronic NSAID use can increase bleeding risk during anticoagulation. The exercise does not assess duration.", byClass: true)
            add(anticoagulant, ssriSNRI, .review,
                "The anticoagulant label identifies SSRIs and SNRIs as additional bleeding risks because they can affect hemostasis.", "Warnings and precautions", byClass: true)
        }
        add("Rivaroxaban", ["Apixaban"], .avoid,
            "Both drugs inhibit factor Xa. The rivaroxaban label advises avoiding other anticoagulants unless benefit outweighs bleeding risk. Only a clinician can assess that balance.", byClass: true)
        for drug in ace + arb {
            add(drug, nsaids, .review,
                "NSAIDs can weaken blood pressure control and worsen kidney function, especially with dehydration, older age or existing kidney impairment.", byClass: true)
        }
        for drug in arb {
            add(drug, ace, .review,
                "Combining an ARB with an ACE inhibitor blocks the same regulatory system twice. Labels warn against routine combined use because of low blood pressure, high potassium and kidney injury.",
                drug == "Telmisartan" ? "Warnings and precautions" : "Drug interactions", byClass: true)
        }
        for (i, drug) in nsaids.enumerated() where i > 0 {
            add(drug, Array(nsaids.prefix(i)), .avoid,
                "Combining NSAIDs can increase gastrointestinal toxicity with little additional benefit. The label advises against this combination.", byClass: true)
        }
        for drug in ssriSNRI {
            add(drug, nsaids, .review,
                "Serotonin reuptake inhibition can affect platelet function. NSAIDs may further increase the risk of bleeding.", "Bleeding warning or drug interactions", byClass: true)
        }
        add("Metformin", ["Topiramate"], .review,
            "Topiramate can lower bicarbonate and promote metabolic acidosis. The metformin label identifies an increased risk of lactic acidosis.")
        add("Metformin", ["Cimetidine"], .review,
            "Cimetidine can interfere with kidney transport of metformin, increasing metformin exposure and the risk of lactic acidosis.")
        return result
    }()

    static func pairs(_ names: [String]) -> [InteractionPair] {
        let unique = Set(names).sorted()
        return unique.enumerated().flatMap { i, a in
            unique.dropFirst(i + 1).map { InteractionPair(a, $0) }
        }.sorted { a, b in
            let left = rules[a]?.category.rawValue ?? Int.max
            let right = rules[b]?.category.rawValue ?? Int.max
            if left != right { return left < right }
            return a.first == b.first ? a.second < b.second : a.first < b.first
        }
    }
}

struct InteractionDrill {
    let pairs = [InteractionPair("Clarithromycin","Simvastatin"),
                 InteractionPair("Metformin","Cimetidine"),
                 InteractionPair("Apixaban","Phenytoin"),
                 InteractionPair("Loratadine","Metformin"),
                 InteractionPair("Eletriptan","Clarithromycin"),
                 InteractionPair("Naproxen","Ibuprofen")].shuffled()
    private(set) var index = 0
    private(set) var score = 0
    private(set) var choice: String?
    var current: InteractionPair { pairs[index] }
    var expected: String { InteractionLibrary.rules[current]?.category.title ?? "Unchecked in this library" }
    var options: [String] { InteractionExample.Category.allCases.map { $0.title } + ["Unchecked in this library"] }
    var last: Bool { index == pairs.count - 1 }

    mutating func submit(_ option: String) {
        guard choice == nil, options.contains(option) else { return }
        choice = option
        if option == expected { score += 1 }
    }

    mutating func advance() {
        guard choice != nil else { return }
        if last { self = InteractionDrill() }
        else { index += 1; choice = nil }
    }
}
