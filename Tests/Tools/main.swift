import Foundation
let terms = DeskTerm.library
precondition(Set(terms.map(\.id)).count == terms.count)
precondition(DeskTerm.search(" q.d. ").first?.flag == .avoid)
precondition(DeskTerm.search("motion").first?.id == "ROM")
precondition(DeskTerm.search("PT", flag: .ambiguous).first?.id == "PT")
precondition(DeskTerm.search("zzz").isEmpty)
precondition(DeskTerm.search("U").first?.id == "U")
print("Passed 6 checks across \(terms.count) terms")
precondition(Set(DeskDrug.catalog.map(\.id)).count == 100 && DeskDrug.catalog.count == 100)
precondition(DeskDrug.search("Glucophage").first?.id == "Metformin")
precondition(DeskDrug.search("diabetes").count > 10)
precondition(InteractionLibrary.rules[InteractionPair("Simvastatin", "Clarithromycin")]?.category == .contraindicated)
precondition(InteractionLibrary.rules[InteractionPair("Clarithromycin", "Lovastatin")]?.category == .contraindicated)
precondition(InteractionLibrary.rules[InteractionPair("Simvastatin", "Lovastatin")] == nil)
for value in ["0", "-1", "1,000", "1e2", "", ".5", "NaN", "1.1234567"] {
    precondition(StudyMath.liquid.solve(["5", value]) == nil)
}
let examples: [(StudyMath, [String], String)] = [
    (.kg, ["1"], "≈ 2.204623 lb"), (.ml, ["500"], "= 0.5 L"),
    (.mg, ["1"], "= 1000 mcg"), (.mcg, ["1000"], "= 0.001 g"),
    (.mass, ["1"], "= 1000000 mcg"), (.volume, ["1"], "= 1000 mL"),
    (.weight, ["2"], "≈ 0.907185 kg"), (.tablets, ["10","5"], "= 2 tablets"),
    (.liquid, ["10","4"], "= 2.5 mL"), (.weightDose, ["2","5"], "= 10 mg per dose"),
    (.dilution, ["20","5"], "= 4 mg/mL"), (.pump, ["100","2"], "= 50 mL/hr"),
    (.drip, ["100","60","15"], "= 25 drops/min"), (.duration, ["100","50"], "= 2 hours")
]
for (mode, input, result) in examples { precondition(mode.solve(input)?.hasSuffix(result) == true) }
print("Passed 28 catalog, interaction and math checks")

let labels = try DrugLabel.load(URL(fileURLWithPath: CommandLine.arguments[1]))
precondition(Set(labels.keys) == Set(DeskDrug.catalog.map(\.id)))
precondition(Set(labels.values.map(\.setID)).count == 100)
for (name, label) in labels {
    precondition(label.ingredient.components(separatedBy: " • ").allSatisfy {
        $0.split(separator: " ").first.map(String.init) == name.uppercased()
    })
    precondition(label.source != nil && label.version > 0 && !label.published.isEmpty)
    precondition([label.mechanism, label.effects, label.avoid, label.uses].allSatisfy {
        $0.trimmingCharacters(in: .whitespacesAndNewlines).count >= 30
    })
}
precondition(labels["Lisinopril"]?.warning.isEmpty == false)
precondition(labels["Diclofenac"]?.uses.localizedCaseInsensitiveContains("osteoarthritis") == true)
precondition(labels["Metoprolol"]?.uses.localizedCaseInsensitiveContains("hypertension") == true)
precondition(Set(labels.filter { !$0.value.supplement.isEmpty }.keys) == ["Loratadine", "Fexofenadine"])
print("Passed 100 label checks for coverage, product identity, sources and sections")
for label in labels.values {
    precondition(!label.route.isEmpty)
    precondition(![label.mechanism, label.effects, label.avoid, label.warning, label.uses].contains { $0.contains("• •") })
    precondition(!label.warning.contains("[See original") && !label.avoid.contains("[See original"))
}
precondition(labels["Acetaminophen"]?.route == "INTRAVENOUS")
precondition(labels["Acetaminophen"]?.warning.localizedCaseInsensitiveContains("hepatotoxicity") == true)
print("Passed route, warning and formatting checks")

let conversions: [(DeskMeasure, String, String, String, String)] = [
    (.temperature,"-459.67","°F","°C","-273.15"), (.temperature,"-273.15","°C","°F","-459.67"),
    (.strength,"1","mg/L","mcg/mL","1"),
    (.mass,"0.25","mg","mcg","250"), (.mass,"1","g","ng","1000000000"),
    (.volume,"500","µL","mL","0.5"), (.strength,"250","mg/5 mL","mg/mL","50"),
    (.strength,"1","% w/v","mg/mL","10"), (.weight,"1","lb","kg","0.45359237"),
    (.weight,"16","oz (mass)","lb","1"), (.length,"1","ft","cm","30.48"),
    (.temperature,"98.6","°F","°C","37"), (.temperature,"-40","°C","°F","-40"),
    (.time,"1.5","hr","min","90"), (.rate,"120","mL/hr","mL/min","2"),
    (.household,"1","US cup","mL","236.5882365"), (.household,"3","US tsp","US tbsp","1"),
    (.household,"8","US fl oz","US cup","1")
]
for (group, raw, a, b, expected) in conversions {
    precondition(group.convert(group.parse(raw)!, from: a, to: b) == Decimal(string: expected, locale: Locale(identifier: "en_US_POSIX")))
}
var pairs = 0
for group in DeskMeasure.allCases {
    precondition(group.parse(group.sample) != nil)
    for a in group.units {
        for b in group.units where a.name != b.name {
            let forward = group.convert(125, from: a.name, to: b.name)!
            let back = group.convert(forward, from: b.name, to: a.name)!
            precondition(abs(back - 125) < Decimal(string: "0.000000000001")!)
            pairs += 1
        }
    }
}
for bad in ["", "-1", "1,2", "1e3", "1.", ".5", "1.0000000001", "2 mg", "NaN"] {
    precondition(DeskMeasure.mass.parse(bad) == nil)
}
precondition(DeskMeasure.mass.convert(1, from: "mg", to: "mL") == nil)
precondition(DeskMeasure.temperature.convert(-274, from: "°C", to: "°F") == nil)
precondition(DeskMeasure.temperature.convert(0, from: "°C", to: "°F") == 32)
precondition(DeskMeasure.display(DeskMeasure.mass.convert(Decimal(string: "0.000000001")!, from: "ng", to: "g")!) == "= 0.000000000000000001")
print("Passed \(conversions.count) reference conversions, \(pairs) directed round trips and invalid-input checks")
precondition(DeskMeasure.mass.parse("1000000000") == nil)
precondition(DeskMeasure.temperature.convert(-460, from: "°F", to: "°C") == nil)

let expectedDoseAnswers = ["2","3","2.5","10","70","50","125","25","3",
                           "3","2.5","6","5","32","30","75","40","7.5",
                           "4","1.5","7.5","3","25","12.5","100","20","8"]
let expectedUnits = ["tablets","mL","mL","mL","mg per dose","mg/mL","mL/hr","drops/min","hours"]
precondition(DoseQuestion.bank.count == expectedDoseAnswers.count)
for (index, q) in DoseQuestion.bank.enumerated() {
    let work = q.solution
    precondition(work.value == Decimal(string: expectedDoseAnswers[index], locale: Locale(identifier: "en_US_POSIX")))
    precondition(work.unit == expectedUnits[index % 9])
    precondition(!work.units.isEmpty && !work.arithmetic.isEmpty && !work.setup.isEmpty)
    precondition(q.topic.work(Array(q.inputs.dropLast())) == nil)
    for i in q.inputs.indices {
        var invalid = q.inputs
        invalid[i] = "0"
        precondition(q.topic.work(invalid) == nil)
    }
}
precondition(StudyMath.gramsVolume.work(["0.5","250","5"])!.arithmetic.contains("500 mg"))
var drill = DosePractice(topic: .tablets)
precondition(drill.questions.count == 3)
drill.check()
precondition(drill.attempts == 0)
drill.answer = drill.current.solution.value.description
drill.unit = "mL"
drill.check()
precondition(!drill.revealed && drill.attempts == 1)
drill.unit = "tablets"
drill.check()
precondition(drill.revealed && drill.score == 0)
drill.next()
precondition(drill.answer.isEmpty && drill.unit.isEmpty && !drill.revealed)
drill.showHint()
drill.answer = drill.current.solution.value.description
drill.unit = "tablets"
drill.check()
precondition(drill.score == 0 && drill.revealed)
drill.next()
drill.showSolution()
drill.next()
precondition(drill.last && drill.score == 0)
var mixed = DosePractice()
for _ in DoseQuestion.bank {
    mixed.answer = mixed.current.solution.value.description
    mixed.unit = mixed.current.solution.unit
    mixed.check()
    mixed.check()
    mixed.next()
}
precondition(mixed.last && mixed.score == 27)
print("Passed 27 worked answers, unit checks, invalid fields, retries, hints, reveals and mixed scoring")
let fallbackSet = DosePractice(topic: .mass)
guard fallbackSet.questions.count == DoseQuestion.bank.count else {
    print("FAIL unsupported topic produced an empty set instead of mixed practice")
    exit(1)
}
var wrongNumber = DosePractice(topic: .tablets)
wrongNumber.answer = "99"
wrongNumber.unit = "tablets"
wrongNumber.check()
precondition(!wrongNumber.revealed && wrongNumber.feedback.contains("unit is right"))
print("Passed unsupported topic fallback and wrong-number feedback")

let ivExpected: [(IVTopic, String, [String])] = [
    (.rate, "mL/hr", ["100","150","120"]), (.gravity, "drops/min", ["30","30","75"]),
    (.delivered, "mL", ["60","187.5","25"]), (.remaining, "min", ["90","90","75"]),
    (.strength, "mg/mL", ["0.5","1.5","2.5"]), (.massRate, "mg/hr", ["30","30","12.5"])
]
precondition(ivExpected.count == IVTopic.allCases.count)
for (topic, unit, expected) in ivExpected {
    precondition(topic.examples.count == 3)
    for (i, raw) in topic.examples.enumerated() {
        precondition(raw.count == topic.fields.count)
        let work = topic.solve(raw)!
        precondition(work.unit == unit && work.value == Decimal(string: expected[i], locale: Locale(identifier: "en_US_POSIX")))
        for j in raw.indices {
            var invalid = raw
            invalid[j] = "0"
            precondition(topic.solve(invalid) == nil)
        }
    }
}
precondition(BagComparison.compare(mg: "250", mL: "500", reference: "0.5") == .same)
precondition(BagComparison.compare(mg: "249", mL: "500", reference: "0.5") == .lower)
precondition(BagComparison.compare(mg: "500000.000001", mL: "500000", reference: "1") == .higher)
for invalid in ["", "-1", "0", "1,0", "1e3", "NaN"] {
    precondition(BagComparison.compare(mg: "250", mL: "500", reference: invalid) == .incomplete)
    precondition(BagComparison.compare(mg: "250", mL: invalid, reference: "1") == .incomplete)
}
let insulinExpected: [Set<InsulinFinding>] = [
    [.strength], [.device], [], [.transfer], [.missing], [.product,.device,.strength],
    [.product,.strength], [.strength,.transfer]
]
precondition(InsulinScenario.cases.map(\.findings) == insulinExpected)
print("Passed 18 IV answers and units, invalid inputs, exact concentration comparisons and 8 insulin label exercises")
let ivWork = IVTopic.rate.solve(["150","90"])!
var attemptIV = IVAttempt()
attemptIV.answer = "100"
attemptIV.unit = "mL/hr"
precondition(attemptIV.check(ivWork) && !attemptIV.check(ivWork))
attemptIV = IVAttempt()
precondition(attemptIV.answer.isEmpty && !attemptIV.revealed && !attemptIV.hint)
attemptIV.answer = "100"
attemptIV.unit = "mL"
precondition(!attemptIV.check(ivWork) && !attemptIV.revealed)
attemptIV.unit = "mL/hr"
precondition(!attemptIV.check(ivWork) && attemptIV.revealed)
attemptIV = IVAttempt()
attemptIV.showHint()
attemptIV.answer = "100"
attemptIV.unit = "mL/hr"
precondition(!attemptIV.check(ivWork) && attemptIV.revealed)
attemptIV = IVAttempt()
attemptIV.reveal()
precondition(!attemptIV.check(ivWork) && attemptIV.revealed)
var labelAttempt = LabelAttempt()
precondition(!labelAttempt.check(InsulinScenario.cases[2]) && !labelAttempt.reviewed)
labelAttempt.toggle(.device, on: true)
labelAttempt.toggle(nil, on: true)
precondition(labelAttempt.selected.isEmpty && labelAttempt.noIssue)
labelAttempt.toggle(.strength, on: true)
precondition(!labelAttempt.noIssue && labelAttempt.check(InsulinScenario.cases[0]))
labelAttempt.toggle(nil, on: true)
precondition(!labelAttempt.noIssue && !labelAttempt.check(InsulinScenario.cases[0]))
print("Passed IV attempt reset, scoring, hints, retries, reveals and insulin selection checks")

for drug in DeskDrug.catalog {
    for topic in RecallTopic.allCases {
        let card = RecallCard(drug, topic)
        precondition(card.choices.count == 4 && Set(card.choices).count == 4)
        precondition(card.choices.contains(card.answer))
        precondition(card.recognized("Two.") == card.choices[1])
        precondition(card.recognized("4") == card.choices[3])
        precondition(card.recognized("one or two") == nil)
        precondition(!card.coaching("invalid model output", previous: nil).contains("invalid model output"))
    }
}
var recall = RecallSession()
recall.start(pool: [], count: 5, topic: nil, quiz: true)
precondition(recall.current == nil)
recall.start(pool: DeskDrug.catalog, count: 20, topic: nil, quiz: true)
precondition(Set(recall.cards.map { $0.drug.id }).count == 20)
let original = recall.cards
for i in original.indices {
    let item = original[i]
    recall.submit("unlisted")
    precondition(!recall.revealed)
    recall.submit(i.isMultiple(of: 2) ? item.answer : item.choices.first { $0 != item.answer }!)
    recall.submit(item.answer)
    recall.advance()
}
precondition(recall.finished && recall.correct == 10 && recall.missed.count == 10)
let missedIDs = Set(recall.missed.map { $0.drug.id })
recall.review()
precondition(recall.quiz && recall.correct == 0 && !recall.finished && Set(recall.cards.map { $0.drug.id }) == missedIDs)
recall.start(pool: DeskDrug.search("Metformin"), count: 10, topic: .brand, quiz: false)
precondition(recall.cards.count == 1 && recall.current?.answer == "Glucophage")
recall.advance(remembered: true)
precondition(!recall.finished)
recall.reveal()
recall.advance(remembered: false)
precondition(recall.finished && recall.missed.count == 1)
print("Passed 400 medication prompts, choice matching, coaching fallback, quiz grading and targeted review")

// HomeSpeech publishes partial results to onText, including turns later canceled.
// Guard the callback wiring independently of microphone hardware.
let tutorSource = try String(contentsOfFile: "MADeskAssistant/MedicationTutorView.swift", encoding: .utf8)
guard tutorSource.contains("speech.toggle(onText: { _ in }, onUtterance: { text in"),
      tutorSource.components(separatedBy: "onUtterance: { text in").last?.contains("choice = card.recognized(text)") == true else {
    print("FAIL Quiz must ignore interim text and accept only a completed utterance")
    exit(1)
}
print("Passed final-only quiz speech callback wiring")

let allStudyPairs = InteractionLibrary.pairs(DeskDrug.catalog.map(\.id))
precondition(allStudyPairs.count == 4950 && Set(allStudyPairs).count == 4950)
precondition(InteractionLibrary.rules.count == 193)
precondition(InteractionLibrary.pairs(["Metformin", "Metformin"]).isEmpty)
precondition(InteractionLibrary.pairs(["Ibuprofen","Apixaban","Metformin","Cimetidine","Lisinopril"]).count == 10)
for pair in allStudyPairs {
    let reverse = InteractionPair(pair.second, pair.first)
    precondition(pair == reverse && InteractionLibrary.rules[reverse]?.id == InteractionLibrary.rules[pair]?.id)
}
for example in InteractionLibrary.rules.values {
    precondition(labels[example.id.first] != nil && labels[example.id.second] != nil)
    precondition(example.source == example.id.first || example.source == example.id.second)
    precondition(labels[example.source]?.source != nil && !example.reason.isEmpty && !example.section.isEmpty)
}
precondition(InteractionLibrary.rules[InteractionPair("Eletriptan","Clarithromycin")]?.reason.contains("72 hours") == true)
precondition(InteractionLibrary.rules[InteractionPair("Sumatriptan","Naratriptan")]?.reason.contains("24 hours") == true)
precondition(InteractionLibrary.rules[InteractionPair("Apixaban","Carbamazepine")]?.category == .avoid)
precondition(InteractionLibrary.rules[InteractionPair("Apixaban","Clarithromycin")] == nil)
precondition(InteractionLibrary.rules[InteractionPair("Ibuprofen","Diclofenac")] == nil)
precondition(InteractionLibrary.rules[InteractionPair("Loratadine","Metformin")] == nil)
precondition(InteractionLibrary.rules[InteractionPair("Metformin","Topiramate")]?.category == .review)
var pairDrill = InteractionDrill()
for i in 0..<6 {
    pairDrill.advance()
    precondition(pairDrill.index == i)
    let answer = pairDrill.expected
    pairDrill.submit(i == 0 ? pairDrill.options.first { $0 != answer }! : answer)
    pairDrill.submit(answer)
    precondition(pairDrill.score == i)
    pairDrill.advance()
}
precondition(pairDrill.index == 0 && pairDrill.score == 0 && pairDrill.choice == nil)
print("Passed 4950 unique pair lookups, 193 source mappings, timing, unknowns and drill scoring")

// A source refresh requires rechecking the interaction teaching notes against that label.
let sourceVersions = try String(contentsOfFile: "Tests/Tools/InteractionVersions.tsv", encoding: .utf8)
let verifiedSources = Set(sourceVersions.split(separator: "\n").map(String.init))
let usedSources = Set(InteractionLibrary.rules.values.map { item in
    let source = labels[item.source]!
    return [item.source, source.setID, String(source.version)].joined(separator: "\t")
})
precondition(verifiedSources == usedSources, "Interaction label version changed. Recheck the teaching notes.")
print("Matched all 32 interaction source versions")

let careTopics = try JSONDecoder().decode([CareTopic].self, from: Data(contentsOf: URL(fileURLWithPath: "MADeskAssistant/CareTopics.json")))
precondition(careTopics.count == 43 && Set(careTopics.map(\.title)).count == 43)
for entry in careTopics {
    precondition(entry.url.scheme == "https" && entry.url.host != nil)
    precondition(CareTopic.reply("Study " + entry.title, topics: careTopics)?.contains(entry.body) == true)
}
precondition(CareTopic.reply("Study five vital signs", topics: careTopics)?.contains("oxygen saturation") == true)
precondition(CareTopic.reply("What is Prolia used for?", topics: careTopics)?.contains("subcutaneous") == true)
precondition(CareTopic.reply("What is my dose of Kenalog?", topics: careTopics) == nil)
precondition(CareTopic.reply("Start a note", topics: careTopics) == nil)
precondition(CareTopic.reply("Study Benadryl", topics: careTopics)?.contains("necrosis") == true)
precondition(CareTopic.reply("Study Ativan", topics: careTopics)?.contains("Schedule IV") == true)
precondition(CareTopic.reply("Study Kenalog-40", topics: careTopics)?.contains("40 mg/mL") == true)
precondition(CareMath.kenalog.calculate(["1"]) == nil)
precondition(CareMath.kenalog.calculate(["0.5"], product: "Kenalog-10")?.contains("= 5 mg") == true)
precondition(CareMath.kenalog.calculate(["0.5"], product: "Kenalog-40")?.contains("= 20 mg") == true)
precondition(CareMath.lidocaine.calculate(["1","2","4"])?.contains("= 5 mg/mL") == true)
precondition(CareMath.lidocaine.calculate(["2","2","1"]) == nil)
precondition(CareMath.lidocaine.calculate(["10","2","4"]) == nil)
precondition(CareMath.perKg.calculate(["90","45"])?.contains("= 2 mg/kg") == true)
precondition(CareMath.weight.calculate(["2","100"], pounds: true)?.contains("90.718474 mg") == true)
precondition(CareMath.perKg.calculate(["90","0"]) == nil)
var five = PracticeVitals()
five.bloodPressure = "120/80"; five.heartRate = "78"; five.respiratoryRate = "16"
five.temperature = "98.6"; five.oxygenSaturation = "98"
precondition(five.lines.count == 5 && five.summary.contains("SpO2 98%"))
print("Passed 43 primary care topics, study prompts, medication math and five vital fields")
