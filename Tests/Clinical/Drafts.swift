import Foundation

@main
struct Drafts {
    static func main() {
        var checks = Checks()
        let mixed = StudentEncounter("Cough. Denies fever.")
        checks.expect("ENC-01 affirmed only", mixed.terms, ["R05.9"])
        checks.expect("ENC-02 preserve negative", mixed.summary, "Cough. Denies fever.")
        checks.expect("ENC-03 suggestions separate", mixed.diagnoses, [])
        checks.expect("ENC-04 uncertainty", StudentEncounter("Possible fever. Rule out hypertension.").terms, [])
        checks.expect("ENC-05 family history", StudentEncounter("Mother has hypertension.").terms, [])
        checks.expect("ENC-06 left", StudentEncounter("Left foot swelling.").terms, ["R22.42"])
        checks.expect("ENC-07 right", StudentEncounter("Right foot swelling.").terms, ["R22.41"])
        checks.expect("ENC-08 unspecified side", StudentEncounter("Foot swelling.").terms, [])
        checks.expect("ENC-09 planned service", StudentEncounter("Venipuncture planned.").services, [])
        checks.expect("ENC-10 no advice inferred", mixed.instructions, "")
        checks.expect("ENC-11 no discussion inferred", mixed.discussion, "")
        checks.expect("ENC-12 contraction", StudentEncounter("Doesn't have fever.").terms, [])

        func draft(_ concern: String, exam: String = "") -> PracticeNoteFields {
            PracticeNoteTemplate.make(from: PracticeNoteNarrative(
                ageYears: nil, sex: nil, history: "", concern: concern, request: "",
                statedExam: exam, raw: concern))
        }
        let note = draft("Cough. Denies fever.", exam: "Wheezing")
        checks.expect("SOAP-01 ROS only reported cough", PracticeTemplateStore.exportText(from: note.ros), "Cough")
        checks.expect("SOAP-02 exam only stated wheezing", PracticeTemplateStore.exportText(from: note.pe), "Wheezing")
        checks.expect("SOAP-03 no diagnosis generated", note.assessment, "")
        checks.expect("SOAP-04 no service added", note.plan, CPTDraftText.initialBlock)
        checks.expect("SOAP-05 negative retained", note.hpi.contains("Denies fever"), true)
        checks.expect("SOAP-06 preserve side", draft("Left leg pain").hpi.lowercased().contains("left leg pain"), true)
        checks.expect("SOAP-07 symptom alone cannot imply exam", PracticeTemplateStore.exportText(from: draft("Wheezing").pe), "")
        checks.expect("SOAP-08 empty history", draft("").hpi, "")
        checks.expect("SOAP-09 uncertain symptom", PracticeTemplateStore.exportText(from: draft("Possible fever").ros), "")
        checks.expect("SOAP-10 negated exam", PracticeTemplateStore.exportText(from: draft("Cough", exam: "No wheezing").pe), "")
        let parsed = PracticeNoteChatRouter.narrative(from: "Chief complaint cough. On exam wheezing.")
        let routed = PracticeNoteTemplate.make(from: parsed)
        checks.expect("SOAP-11 routed ROS", PracticeTemplateStore.exportText(from: routed.ros), "Cough")
        checks.expect("SOAP-12 routed PE", PracticeTemplateStore.exportText(from: routed.pe), "Wheezing")
        let voice = PracticeNoteChatRouter.narrative(from: "Patient is here for cough at ICD 10 code RO 2.9 and CPT code 99214")
        let fields = PracticeNoteTemplate.make(from: voice)
        checks.expect("VOICE-01 clean fields", [fields.title, fields.reasonForVisit, fields.hpi].allSatisfy {
            $0.lowercased().contains("cough") && !$0.lowercased().contains("icd") && !$0.contains("99214")
        }, true)
        checks.expect("VOICE-02 stated CPT", voice.statedCPT?.code, "99214")
        checks.expect("VOICE-03 add note", PracticeNoteChatRouter.isWaitingStart("Add a note."), true)
        checks.expect("VOICE-04 unclear code held", voice.needsCodingReview, true)
        let exact = PracticeNoteChatRouter.narrative(from: "Patient has cough and add ICD-10 code R05.9 and CPT 99214.")
        checks.expect("VOICE-05 exact ICD", exact.requestedICD, "R05.9")
        checks.expect("VOICE-06 clean complaint", exact.concern.lowercased(), "cough")
        checks.expect("VOICE-07 combined codes", exact.needsCodingReview, false)
        checks.expect("VOICE-08 no visit", PracticeNoteChatRouter.narrative(from: "Add CPT code 99214").needsCodingReview, true)
        checks.expect("VOICE-09 trailing facts held", PracticeNoteChatRouter.narrative(from: "Cough add CPT 99214 denies fever").needsCodingReview, true)
        for phrase in ["Remove CPT 99214", "What is CPT 99214", "Start a note add CPT 99214",
                       "Patient has cough do not add CPT 99214", "Patient has cough without CPT 99214",
                       "Add ICD 10 code", "99214", "Patient has cough no CPT 99214", "Patient CPT 99214"] {
            checks.expect("VOICE hold " + phrase, PracticeNoteChatRouter.narrative(from: phrase).needsCodingReview, true)
        }
        checks.expect("VOICE ambiguous ICD", PracticeNoteChatRouter.action(for: "Add ICD 10 code RO 2.9"), .explainICD)
        checks.expect("VOICE long CPT", PracticeNoteChatRouter.action(for: "Add CPT code 992144"), .explainCPT)
        checks.expect("VOICE direct ICD", PracticeNoteChatRouter.action(for: "Add ICD 10 code R05.9"), .addICD("R05.9"))
        let screenshot = PracticeNoteChatRouter.narrative(from: "Patient is a six-year-old man with the history of hypothyroidism at CPT code 99214 ICD 10 code E 11.9")
        checks.expect("MIX screenshot accepted", screenshot.needsCodingReview, false)
        checks.expect("MIX spaced ICD", screenshot.requestedICD, "E11.9")
        checks.expect("MIX history", screenshot.history, "hypothyroidism")
        let first = "Patient is a 60-year-old male with a history of hypothyroidism presenting with a cough for three days."
        let last = "Patient reports symptoms are worse at night."
        let codes = "Add CPT code 99214 and ICD-10 code R05.9."
        let baseline = PracticeNoteTemplate.make(from: PracticeNoteChatRouter.narrative(from: first + " " + last))
        for input in [codes + " " + first + " " + last, first + " " + codes + " " + last, first + " " + last + " " + codes] {
            let parsed = PracticeNoteChatRouter.narrative(from: input)
            let note = PracticeNoteTemplate.make(from: parsed)
            checks.expect("MIX accepted", parsed.needsCodingReview, false)
            checks.expect("MIX codes", [parsed.statedCPT?.code, parsed.requestedICD], ["99214", "R05.9"])
            checks.expect("MIX clinical fields", [note.title.components(separatedBy: " — ").last ?? "", note.reasonForVisit, note.hpi, PracticeTemplateStore.exportText(from: note.ros)],
                          [baseline.title.components(separatedBy: " — ").last ?? "", baseline.reasonForVisit, baseline.hpi, PracticeTemplateStore.exportText(from: baseline.ros)])
            checks.expect("MIX HPI", note.hpi.contains("cough for three days") && note.hpi.contains("worse at night"), true)
            checks.expect("MIX ROS", PracticeTemplateStore.exportText(from: note.ros), "Cough")
            checks.expect("MIX PMH", parsed.history, "hypothyroidism")
        }
        let many = PracticeNoteChatRouter.narrative(from: "Add CPT 99214 Patient has cough add ICD 10 R05.9 for three days add CPT 99213 add ICD 10 E 11.9 add CPT 99214")
        checks.expect("MIX repeated CPT", many.procedures.map(\.code), ["99214", "99213"])
        checks.expect("MIX repeated ICD", many.diagnoses, ["R05.9", "E11.9"])
        checks.expect("MIX interrupted complaint", many.concern, "cough for three days")
        checks.expect("MIX uncertain only", voice.unclearCodes, ["ICD-10"])
        checks.expect("MIX preserve visit", voice.holdForReview, false)
        checks.expect("MIX direct spaced", PracticeNoteChatRouter.action(for: "Add ICD 10 code E 11.9"), .addICD("E11.9"))
        let leading = "Add CPT 99214. Patient has cough for three days."
        checks.expect("MIX route before edit", PracticeNoteChatRouter.action(for: leading), .start(PracticeNoteChatRouter.narrative(from: leading)))
        checks.expect("MIX preserve negation", PracticeNoteChatRouter.narrative(from: "Patient is not presenting with fever").concern.contains("not"), true)
        for tail in ["and 99213", "cancel that", "or 99213", "and R05.9"] {
            checks.expect("MIX hold " + tail, PracticeNoteChatRouter.narrative(from: "Patient has cough add CPT 99214 " + tail).holdForReview, true)
        }
        let encounter = PracticeNoteChatRouter.narrative(from: "Patient has cough add CPT 99214 for three days. On exam wheezing. Add ICD 10 R05.9.")
        let examFields = PracticeNoteTemplate.make(from: encounter)
        checks.expect("MIX complaint before exam", encounter.concern, "cough for three days")
        checks.expect("MIX exam stays separate", PracticeTemplateStore.exportText(from: examFields.pe), "Wheezing")
        checks.expect("MIX exam excluded from ROS", PracticeTemplateStore.exportText(from: examFields.ros), "Cough")
        checks.expect("MIX split digits", PracticeNoteChatRouter.narrative(from: "Patient has cough add CPT 99 214").holdForReview, true)
        checks.expect("MIX ICD split decimal", PracticeNoteChatRouter.narrative(from: "Patient has cough add ICD 10 E11. 9").holdForReview, true)
        checks.expect("Contraction curly", StudentEncounter("Doesn’t have fever.").terms, [])
        checks.expect("Contraction ROS", PracticeTemplateStore.exportText(from: draft("Doesn't have fever").ros), "")
        checks.expect("Uncertain text retained", draft("Possible fever").hpi.contains("Possible fever"), true)
        checks.expect("Subsequent affirmative", PracticeTemplateStore.exportText(from: draft("Possible fever. Cough.").ros), "Cough")
        checks.expect("Uncertain edit", PracticeNoteChatRouter.action(for: "Patient has possible fever"), nil)
        checks.expect("Affirmed fever", PracticeTemplateStore.exportText(from: draft("Reports fever").ros), "Fever")
        for phrase in ["Maybe fever", "Possibly fever", "Does not have fever", "Never had fever"] {
            checks.expect("Encounter " + phrase, StudentEncounter(phrase).terms, [])
            checks.expect("ROS " + phrase, PracticeTemplateStore.exportText(from: draft(phrase).ros), "")
        }
        checks.finish(expected: 97)
    }
}
