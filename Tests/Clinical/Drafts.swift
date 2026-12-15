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
                statedExam: exam, statedCPT: nil, raw: concern))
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
        checks.finish(expected: 24)
    }
}
