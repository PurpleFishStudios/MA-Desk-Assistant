import Foundation

struct DeskTerm: Identifiable {
    enum Flag: String, CaseIterable {
        case common = "Reference", ambiguous = "Check context", avoid = "Avoid in orders"
    }
    let id: String
    let meaning: String
    let flag: Flag
    init(_ id: String, _ meaning: String, _ flag: Flag = .common) {
        self.id = id
        self.meaning = meaning
        self.flag = flag
    }

    static let library: [DeskTerm] = [
        DeskTerm("A1C", "Hemoglobin A1c"), .init("BP", "Blood pressure"),
        .init("BMI", "Body mass index"), .init("CBC", "Complete blood count"),
        .init("CMP", "Comprehensive metabolic panel"), .init("BMP", "Basic metabolic panel"),
        .init("COPD", "Chronic obstructive pulmonary disease"),
        .init("CT", "Computed tomography"), .init("CXR", "Chest X-ray"),
        .init("ECG", "Electrocardiogram (EKG)"), .init("HR", "Heart rate"),
        .init("HTN", "Hypertension"), .init("HPI", "History of present illness"),
        .init("IM", "Intramuscular"), .init("IV", "Intravenous"),
        .init("MRI", "Magnetic resonance imaging"), .init("NPO", "Nothing by mouth"),
        .init("PO", "By mouth (oral)"), .init("PRN", "As needed"),
        .init("BID", "Twice daily"), .init("TID", "Three times daily"),
        .init("QID", "Four times daily"), .init("SOB", "Shortness of breath"),
        .init("WNL", "Within normal limits"), .init("WBC", "White blood cell"),
        .init("RBC", "Red blood cell"), .init("UTI", "Urinary tract infection"),
        .init("DVT", "Deep vein thrombosis"), .init("GERD", "Gastroesophageal reflux disease"),
        .init("PT", "Physical therapy or prothrombin time", .ambiguous),
        .init("ROM", "Range of motion or rupture of membranes", .ambiguous),
        .init("PE", "Physical examination or pulmonary embolism", .ambiguous),
        .init("RR", "Respiratory rate or relative risk", .ambiguous),
        .init("MS", "Multiple sclerosis, morphine sulfate or magnesium sulfate. Clarify and write the full name.", .avoid),
        .init("U", "Write unit or units in full.", .avoid),
        .init("IU", "Write international unit in full.", .avoid),
        .init("QD", "Write daily.", .avoid), .init("QOD", "Write every other day.", .avoid),
        .init("cc", "Use mL for milliliters.", .avoid)
    ].sorted { $0.id.localizedStandardCompare($1.id) == .orderedAscending }

    static func search(_ query: String, flag: Flag? = nil) -> [DeskTerm] {
        let key = query.lowercased().replacingOccurrences(of: ".", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
        let matches = library.filter {
            (flag == nil || flag == $0.flag) &&
            (key.isEmpty || $0.id.lowercased().contains(key) || $0.meaning.lowercased().contains(key))
        }
        return matches.filter { $0.id.lowercased() == key } + matches.filter { $0.id.lowercased() != key }
    }
}
