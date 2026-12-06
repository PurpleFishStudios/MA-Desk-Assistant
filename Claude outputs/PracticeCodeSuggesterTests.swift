//
//  PracticeCodeSuggesterTests.swift
//  MADeskAssistantTests
//
//  Goes in the unit test target ONLY. Do not put this file in the
//  MADeskAssistant/ app folder: the app target can't import XCTest.
//  All data is fictional.
//

import XCTest
@testable import MADeskAssistant

/// @MainActor because the app target's default actor isolation is MainActor.
@MainActor
final class PracticeCodeSuggesterTests: XCTestCase {
    /// Spec test case A: established, 40–64, well visit, normal exam, I10 on the
    /// case, Arexvy given, in-office draw for lipid and diabetes screening.
    private func caseA() -> PracticeCodingFacts {
        var facts = PracticeCodingFacts()
        facts.visitType = .well
        facts.patientStatus = .established
        facts.ageBand = .age40to64
        facts.examResult = .normal
        facts.vaccineGiven = true
        facts.vaccineProducts = [.arexvy]
        facts.bloodDraw = .inOffice
        facts.screenings = [.lipid, .diabetes]
        facts.problemSeparatelyManaged = false
        facts.existingCodes = [.init(code: "I10", descriptionText: "Essential (primary) hypertension")]
        return facts
    }

    private func links(_ result: PracticeCodingSuggestion) -> [String: [String]] {
        Dictionary(uniqueKeysWithValues: result.cpt.map { ($0.code, $0.linkedICDCodes) })
    }

    func testCaseA_establishedPhysicalWithRSVAndInOfficeDraw() {
        let result = PracticeCodeSuggester.suggest(caseA())

        XCTAssertEqual(result.icd.map(\.code), ["Z00.00", "I10", "Z23", "Z13.220", "Z13.1"])
        XCTAssertEqual(result.cpt.map(\.code), ["99396", "90471", "90679", "36415"])
        XCTAssertEqual(links(result), [
            "99396": ["Z00.00"],
            "90471": ["Z23"],
            "90679": ["Z23"],
            "36415": ["Z13.220", "Z13.1"]
        ])
        XCTAssertTrue(result.openQuestions.isEmpty)
        XCTAssertEqual(result.icd.first { $0.code == "I10" }?.alreadyOnCase, true)
        XCTAssertEqual(result.icd.first { $0.code == "Z23" }?.alreadyOnCase, false)
    }

    func testCaseB_newPatientUses99386() {
        var facts = caseA()
        facts.patientStatus = .new
        let result = PracticeCodeSuggester.suggest(facts)

        XCTAssertEqual(result.cpt.map(\.code), ["99386", "90471", "90679", "36415"])
        XCTAssertEqual(result.icd.map(\.code), ["Z00.00", "I10", "Z23", "Z13.220", "Z13.1"])
    }

    func testCaseC_unknownVaccineProductStaysAQuestion() {
        var facts = caseA()
        facts.vaccineProducts = []
        let result = PracticeCodeSuggester.suggest(facts)

        XCTAssertEqual(result.openQuestions, [.vaccineProduct])
        XCTAssertTrue(result.cpt.contains { $0.code == "90471" })
        XCTAssertFalse(result.cpt.contains { ["90678", "90679", "90683"].contains($0.code) })
    }

    func testUnansweredWellVisitSuggestsNoVisitCode() {
        var facts = PracticeCodingFacts()
        facts.visitType = .well
        let result = PracticeCodeSuggester.suggest(facts)

        XCTAssertTrue(result.cpt.isEmpty)
        XCTAssertEqual(result.openQuestions,
                       [.examResult, .patientStatus, .ageBand, .vaccineGiven, .bloodDraw])
    }

    /// Two RSV products on one day isn't clinically realistic. It only exercises
    /// the 90472 path until the library has other vaccine products.
    func testTwoVaccinesAdd90472() {
        var facts = caseA()
        facts.vaccineProducts = [.arexvy, .abrysvo]
        let result = PracticeCodeSuggester.suggest(facts)

        XCTAssertTrue(result.cpt.contains { $0.code == "90472" })
        XCTAssertTrue(result.cpt.contains { $0.code == "90678" })
    }

    func testEverySuggestedCPTIsInTheLibrary() {
        for status in PracticeCodingFacts.PatientStatus.allCases {
            for band in PracticeCodingFacts.AgeBand.allCases {
                let code = PracticeCodeSuggester.preventiveCode(status: status, band: band)
                XCTAssertNotNil(PracticeCPTLibrary.code(code), "\(code) missing from library")
            }
        }
        for product in PracticeCodingFacts.VaccineProduct.allCases {
            XCTAssertNotNil(PracticeCPTLibrary.code(product.cptCode))
        }
        for code in ["90471", "90472", "36415"] {
            XCTAssertNotNil(PracticeCPTLibrary.code(code), "\(code) missing from library")
        }
    }

    func testSeparatelyManagedProblemOnlyFlags() {
        var facts = caseA()
        facts.problemSeparatelyManaged = true
        let result = PracticeCodeSuggester.suggest(facts)

        XCTAssertTrue(result.reviewFlags.contains { $0.contains("modifier 25") })
        XCTAssertFalse(result.cpt.contains { ["99212", "99213", "99214", "99215"].contains($0.code) })
    }

    func testOutsideLabDrawSuggestsNo36415() {
        var facts = caseA()
        facts.bloodDraw = .outsideLab
        let result = PracticeCodeSuggester.suggest(facts)

        XCTAssertFalse(result.cpt.contains { $0.code == "36415" })
        XCTAssertTrue(result.icd.contains { $0.code == "Z13.220" })
    }

    func testAge65PlusFlagsMedicare() {
        var facts = caseA()
        facts.ageBand = .age65plus
        let result = PracticeCodeSuggester.suggest(facts)

        XCTAssertEqual(result.cpt.first?.code, "99397")
        XCTAssertTrue(result.reviewFlags.contains { $0.contains("G0438") })
    }
}
