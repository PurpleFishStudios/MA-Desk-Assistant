import Foundation

enum RecallTopic: String, CaseIterable {
    case brand = "Brand", generic = "Generic", group = "Class", use = "Use"

    func prompt(_ drug: DeskDrug) -> String {
        switch self {
        case .brand: "Which example brand is listed for \(drug.id)?"
        case .generic: "Which generic name goes with \(drug.brand)?"
        case .group: "Which class is listed for \(drug.id)?"
        case .use: "Which example use is listed on the \(drug.id) card?"
        }
    }

    func answer(_ drug: DeskDrug) -> String {
        switch self {
        case .brand: drug.brand
        case .generic: drug.id
        case .group: drug.group
        case .use: drug.use
        }
    }
}

struct RecallCard: Identifiable {
    let id = UUID()
    let drug: DeskDrug
    let topic: RecallTopic
    let choices: [String]
    var answer: String { topic.answer(drug) }
    var prompt: String { topic.prompt(drug) }

    init(_ drug: DeskDrug, _ topic: RecallTopic) {
        self.drug = drug
        self.topic = topic
        let correct = topic.answer(drug)
        var alternatives = Set(DeskDrug.catalog.map { topic.answer($0) })
        alternatives.remove(correct)
        choices = ([correct] + alternatives.shuffled().prefix(3)).shuffled()
    }

    func recognized(_ words: String) -> String? {
        let text = words.lowercased().trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        let numbers = ["one","two","three","four"]
        return choices.enumerated().first { index, value in
            text == value.lowercased() || text == numbers[index] || text == String(index + 1)
        }?.element
    }

    var recap: String {
        "\(drug.id) • \(drug.brand)\n\(drug.group)\nExample use: \(drug.use)"
    }

    // Model output can select a study strategy only. All displayed facts come from the catalog.
    func coaching(_ key: String, previous: String?) -> String {
        switch key.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "contrast":
            if let previous, previous != answer, choices.contains(previous),
               let other = DeskDrug.catalog.first(where: { topic.answer($0) == previous }) {
                let left = topic == .generic ? drug.brand : drug.id
                let right = topic == .generic ? other.brand : other.id
                return "Compare these catalog entries.\n\(left) → \(answer)\n\(right) → \(previous)\nCover the right side and recall each pairing."
            }
            return "Practice both directions. Say the generic for \(drug.brand), then the brand for \(drug.id)."
        case "connect":
            return "Build a chain from memory. Start with \(drug.id), name its class, then recall the example use.\n\(drug.group) → \(drug.use)"
        default:
            return "Cover the answer and say it aloud.\n\(prompt)\nCheck yourself against the card: \(answer)."
        }
    }
}

struct RecallSession {
    private(set) var cards: [RecallCard] = []
    private(set) var index = 0
    private(set) var correct = 0
    private(set) var missed: [RecallCard] = []
    private(set) var selected: String?
    private(set) var revealed = false
    private(set) var finished = false
    private(set) var quiz = false
    var current: RecallCard? { cards.indices.contains(index) ? cards[index] : nil }

    mutating func start(pool: [DeskDrug], count: Int, topic: RecallTopic?, quiz: Bool) {
        self = RecallSession()
        self.quiz = quiz
        let topics = RecallTopic.allCases.shuffled()
        cards = pool.shuffled().prefix(max(0, count)).enumerated().map { i, drug in
            RecallCard(drug, topic ?? topics[i % topics.count])
        }
    }

    mutating func submit(_ choice: String) {
        guard quiz, let card = current, !revealed, card.choices.contains(choice) else { return }
        selected = choice
        revealed = true
        if choice == card.answer { correct += 1 } else { missed.append(card) }
    }

    mutating func reveal() {
        if !quiz && current != nil { revealed = true }
    }

    mutating func advance(remembered: Bool? = nil) {
        guard let card = current, revealed else { return }
        if !quiz {
            guard let remembered else { return }
            if remembered { correct += 1 } else { missed.append(card) }
        }
        index += 1
        revealed = false
        selected = nil
        finished = index == cards.count
    }

    mutating func review() {
        guard finished, !missed.isEmpty else { return }
        let retry = missed.shuffled().map { RecallCard($0.drug, $0.topic) }
        self = RecallSession()
        quiz = true
        cards = retry
    }
}
