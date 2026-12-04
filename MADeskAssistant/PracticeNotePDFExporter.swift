//
//  PracticeNotePDFExporter.swift
//  MADeskAssistant
//
//  Created by Sebastian Esquerra on 9/30/26.
//
//  Layout follows the student SOAP template: Subjective, Objective,
//  Assessment, Plan. Sections with nothing entered are left out, as the
//  template asks, and the ROS and exam are grouped by body system.
//
#if os(macOS)
import AppKit
fileprivate typealias PDFFont = NSFont
fileprivate typealias PDFColor = NSColor
#else
import UIKit
fileprivate typealias PDFFont = UIFont
fileprivate typealias PDFColor = UIColor
#endif
import CoreGraphics
import SwiftUI
import UniformTypeIdentifiers

struct PracticeNotePDFSnapshot {
    let title: String
    let identifier: String
    let savedAt: Date
    let reasonForVisit: String
    let hpi: String
    /// Visit type title, or empty when not chosen.
    let visitType: String
    let pastHistory: String
    let familyHistory: String
    let socialHistory: String
    /// Vitals as one line with units, plus calculated BMI. Empty when none were entered.
    let vitals: String
    let diagnosticResults: String
    /// Flat ROS and exam text, kept for any caller that still reads it.
    let ros: String
    let pe: String
    /// ROS and exam grouped by body system, in template order.
    let rosGroups: [(system: String, text: String)]
    let peGroups: [(system: String, text: String)]
    let assessment: String
    /// Plan without the app's CPT draft block. CPT codes print in their own section.
    let plan: String
    let references: [(code: String, description: String, year: String, plan: String)]
    let cptLines: [String]

    init(case item: PracticeCase) {
        title = item.title
        identifier = item.identifier
        savedAt = item.updatedAt
        reasonForVisit = item.reasonForVisit
        hpi = item.hpi
        let type = PracticeVisitType(stored: item.visitType)
        visitType = type == .notSet ? "" : type.title
        pastHistory = item.pastHistory
        familyHistory = item.familyHistory
        socialHistory = item.socialHistory
        vitals = PracticeVitalsStore.load(item.vitalsData).summary
        diagnosticResults = item.diagnosticResults
        ros = PracticeTemplateStore.exportText(from: item.ros)
        pe = PracticeTemplateStore.exportText(from: item.pe)
        rosGroups = PracticeNotePDFGrouping.groups(item.ros, kind: .ros)
        peGroups = PracticeNotePDFGrouping.groups(item.pe, kind: .pe)
        assessment = item.assessment
        plan = PracticeNoteRubric.planWithoutCPTBlock(item.plan)
        references = item.codeReferences
            .sorted { $0.addedAt < $1.addedAt }
            .map { ($0.code, $0.descriptionText, $0.fiscalYear, $0.planNote) }
        cptLines = PracticeCPTStore.load(item.cptDraftData).map(PracticeCPTStore.displayLine)
    }
}

/// Groups saved ROS or exam buttons by body system for the PDF.
enum PracticeNotePDFGrouping {
    /// Exam order from the student template. Systems not listed keep library order after these.
    static let examOrder = [
        "General", "Head", "Eyes", "ENMT", "Neck", "Lungs", "Cardiovascular", "Vascular",
        "Chest/Breast", "Abdomen", "Genitourinary", "Lymphatic", "Musculoskeletal",
        "Skin", "Neurologic", "Psychiatric"
    ]

    /// Returns one entry per system that has selections, then "Other" for typed findings.
    /// Text saved before the buttons existed comes back as one entry with an empty system.
    static func groups(_ stored: String, kind: PracticeTemplateKind) -> [(system: String, text: String)] {
        guard let document = PracticeTemplateStore.decode(stored) else {
            let typed = stored.trimmingCharacters(in: .whitespacesAndNewlines)
            return typed.isEmpty ? [] : [(system: "", text: typed)]
        }

        var bySystem: [String: [String]] = [:]
        for selection in document.selections {
            guard let finding = PracticeTemplateLibrary.finding(id: selection.id), finding.kind == kind else {
                continue
            }
            let detail = selection.detail.trimmingCharacters(in: .whitespacesAndNewlines)
            let shown = detail.isEmpty ? finding.label : "\(finding.label) (\(detail))"
            bySystem[finding.system, default: []].append(shown)
        }

        let library = PracticeTemplateLibrary.systems(kind)
        let order: [String]
        if kind == .pe {
            order = examOrder.filter { library.contains($0) } + library.filter { !examOrder.contains($0) }
        } else {
            order = library
        }

        var result: [(system: String, text: String)] = order.compactMap { system -> (system: String, text: String)? in
            guard let items = bySystem[system], !items.isEmpty else { return nil }
            return (system: PracticeNoteRubric.displayName(system), text: items.joined(separator: "; "))
        }
        let extra = document.extraNote.trimmingCharacters(in: .whitespacesAndNewlines)
        if !extra.isEmpty {
            result.append((system: "Other", text: extra))
        }
        return result
    }
}

struct PracticeNotePDFDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.pdf] }
    static var writableContentTypes: [UTType] { [.pdf] }

    let data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        guard let contents = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        data = contents
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

enum PracticeNotePDFExporter {
    static func makeDocument(from note: PracticeNotePDFSnapshot) throws -> PracticeNotePDFDocument {
        let pdfData = NSMutableData()

        guard let consumer = CGDataConsumer(data: pdfData as CFMutableData) else {
            throw CocoaError(.fileWriteUnknown)
        }

        var pageRect = CGRect(x: 0, y: 0, width: 612, height: 792)

        guard let context = CGContext(consumer: consumer, mediaBox: &pageRect, nil) else {
            throw CocoaError(.fileWriteUnknown)
        }

        let left: CGFloat = 54
        let right: CGFloat = 54
        let top: CGFloat = 54
        let bottom: CGFloat = 56
        let textWidth = pageRect.width - left - right
        let footerTop = pageRect.height - bottom - 22

        var y: CGFloat = top
        var pageNumber = 0

        func makeText(_ text: String, size: CGFloat, bold: Bool, color: PDFColor = .black) -> NSAttributedString {
            let paragraph = NSMutableParagraphStyle()
            paragraph.lineBreakMode = .byWordWrapping
            paragraph.lineSpacing = 3

            return NSAttributedString(
                string: text,
                attributes: [
                    .font: bold
                        ? PDFFont.systemFont(ofSize: size, weight: .semibold)
                        : PDFFont.systemFont(ofSize: size),
                    .foregroundColor: color,
                    .paragraphStyle: paragraph
                ]
            )
        }

        func measuredHeight(_ text: NSAttributedString) -> CGFloat {
            ceil(
                text.boundingRect(
                    with: CGSize(width: textWidth, height: 10_000),
                    options: [.usesLineFragmentOrigin, .usesFontLeading],
                    context: nil
                ).height
            ) + 3
        }

        func draw(_ text: NSAttributedString, at position: CGFloat) {
            let height = measuredHeight(text)
            #if os(macOS)
            // AppKit page: origin at the bottom-left.
            let drawY = pageRect.height - position - height
            #else
            // UIKit page is flipped in beginPage(): origin at the top-left.
            let drawY = position
            #endif
            text.draw(
                with: CGRect(
                    x: left,
                    y: drawY,
                    width: textWidth,
                    height: height
                ),
                options: [.usesLineFragmentOrigin, .usesFontLeading],
                context: nil
            )
        }

        func beginPage() {
            context.beginPDFPage(nil)
            pageNumber += 1
            y = top

            #if os(macOS)
            let graphicsContext = NSGraphicsContext(cgContext: context, flipped: false)
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = graphicsContext
            #else
            context.saveGState()
            context.translateBy(x: 0, y: pageRect.height)
            context.scaleBy(x: 1, y: -1)
            UIGraphicsPushContext(context)
            #endif

            let footer = makeText(
                "Fictional practice case only — not a patient record, diagnosis, or billing document.    Page \(pageNumber)",
                size: 8,
                bold: false,
                color: .darkGray
            )
            draw(footer, at: footerTop)
        }

        func endPage() {
            #if os(macOS)
            NSGraphicsContext.restoreGraphicsState()
            #else
            UIGraphicsPopContext()
            context.restoreGState()
            #endif
            context.endPDFPage()
        }

        func ensureSpace(_ height: CGFloat) {
            if y + height > footerTop - 12 {
                endPage()
                beginPage()
            }
        }

        func addLine(
            _ text: String,
            size: CGFloat = 11,
            bold: Bool = false,
            color: PDFColor = .black,
            spacingAfter: CGFloat = 8
        ) {
            let attributed = makeText(text, size: size, bold: bold, color: color)
            let height = measuredHeight(attributed)
            ensureSpace(height + spacingAfter)
            draw(attributed, at: y)
            y += height + spacingAfter
        }

        func isBlank(_ text: String) -> Bool {
            text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }

        /// S, O, A, or P heading. Keeps room for a few lines under it so it
        /// is not left alone at the bottom of a page.
        func addPartHeading(_ text: String) {
            let heading = makeText(text, size: 14, bold: true)
            ensureSpace(measuredHeight(heading) + 48)
            addLine(text, size: 14, bold: true, spacingAfter: 6)
        }

        func addHeading(_ text: String) {
            let heading = makeText(text, size: 12, bold: true)
            ensureSpace(measuredHeight(heading) + 22)
            addLine(text, size: 12, bold: true, spacingAfter: 4)
        }

        /// Body text. Split by paragraph, then into word-sized pieces, so no
        /// paragraph can run past a page boundary.
        func addParagraphs(_ value: String) {
            let content = value.trimmingCharacters(in: .whitespacesAndNewlines)
            let paragraphs = content.components(separatedBy: .newlines)

            for paragraph in paragraphs {
                if paragraph.isEmpty {
                    addLine(" ", spacingAfter: 2)
                    continue
                }

                var current = ""
                for word in paragraph.split(separator: " ", omittingEmptySubsequences: false) {
                    let candidate = current.isEmpty ? String(word) : current + " " + word

                    if measuredHeight(makeText(candidate, size: 11, bold: false)) > 88,
                       !current.isEmpty {
                        addLine(current, spacingAfter: 2)
                        current = String(word)
                    } else {
                        current = candidate
                    }
                }

                if !current.isEmpty {
                    addLine(current, spacingAfter: 4)
                }
            }
        }

        /// Heading plus text. Nothing is drawn when the text is empty.
        func addSection(_ heading: String, _ value: String) {
            guard !isBlank(value) else { return }
            addHeading(heading)
            addParagraphs(value)
            y += 8
        }

        /// "Constitutional: No fever; No chills" with the system name in bold.
        func addLabeled(_ label: String, _ value: String) {
            let line = NSMutableAttributedString(attributedString: makeText("\(label): ", size: 11, bold: true))
            line.append(makeText(value, size: 11, bold: false))
            let height = measuredHeight(line)
            if height > 200 {
                // Very long typed findings: fall back to wrapped paragraphs.
                addLine(label, bold: true, spacingAfter: 2)
                addParagraphs(value)
                return
            }
            ensureSpace(height + 4)
            draw(line, at: y)
            y += height + 4
        }

        /// ROS or exam grouped by system. Nothing is drawn when there are no groups.
        func addGroupedSection(_ heading: String, _ groups: [(system: String, text: String)]) {
            guard !groups.isEmpty else { return }
            addHeading(heading)
            for group in groups {
                if group.system.isEmpty {
                    addParagraphs(group.text)
                } else {
                    addLabeled(group.system, group.text)
                }
            }
            y += 8
        }

        beginPage()

        addLine(
            "Fictional Practice SOAP Note",
            size: 19,
            bold: true,
            spacingAfter: 6
        )
        addLine(
            "Practice draft only — not a patient record",
            size: 10,
            color: .darkGray,
            spacingAfter: 16
        )

        let title = note.title.trimmingCharacters(in: .whitespacesAndNewlines)
        let identifier = note.identifier.trimmingCharacters(in: .whitespacesAndNewlines)

        addLine("Case title: \(title.isEmpty ? "Not entered" : title)", bold: true)
        addLine("Fake case identifier: \(identifier.isEmpty ? "Not entered" : identifier)")
        if !isBlank(note.visitType) {
            addLine("Visit type: \(note.visitType)")
        }
        addLine(
            "Last saved: \(note.savedAt.formatted(date: .abbreviated, time: .shortened))",
            size: 10,
            color: .darkGray,
            spacingAfter: 18
        )

        let codePlans = note.references.filter { !isBlank($0.plan) }

        let hasSubjective = !isBlank(note.reasonForVisit) || !isBlank(note.hpi)
            || !isBlank(note.pastHistory) || !isBlank(note.familyHistory) || !isBlank(note.socialHistory)
            || !note.rosGroups.isEmpty
        let hasObjective = !isBlank(note.vitals) || !note.peGroups.isEmpty || !isBlank(note.diagnosticResults)
        let hasAssessment = !isBlank(note.assessment) || !note.references.isEmpty
        let hasPlan = !isBlank(note.plan) || !codePlans.isEmpty

        if !(hasSubjective || hasObjective || hasAssessment || hasPlan) {
            addLine("No note content has been entered yet.", color: .darkGray, spacingAfter: 12)
        }

        if hasSubjective {
            addPartHeading("Subjective")
            addSection("Chief Complaint", note.reasonForVisit)
            addSection("History of Present Illness", note.hpi)
            addSection("Past Medical History", note.pastHistory)
            addSection("Family History", note.familyHistory)
            addSection("Social History", note.socialHistory)
            addGroupedSection("Review of Systems", note.rosGroups)
        }

        if hasObjective {
            addPartHeading("Objective")
            addSection("Vital Signs", note.vitals)
            addGroupedSection("Physical Examination", note.peGroups)
            addSection("Diagnostic Results", note.diagnosticResults)
        }

        if hasAssessment {
            addPartHeading("Assessment")
            if !isBlank(note.assessment) {
                addParagraphs(note.assessment)
                y += 8
            }
            if !note.references.isEmpty {
                addHeading("ICD-10-CM")
                for reference in note.references {
                    addLine(
                        "\(reference.code) — \(reference.description) (\(reference.year))",
                        spacingAfter: 6
                    )
                }
                addLine(
                    "References are for review. They are not assigned diagnoses or final billing codes.",
                    size: 9,
                    color: .darkGray,
                    spacingAfter: 12
                )
            }
        }

        if hasPlan {
            addPartHeading("Plan")
            if !isBlank(note.plan) {
                addParagraphs(note.plan)
                y += 8
            }
            if !codePlans.isEmpty {
                addHeading("Plan by Diagnosis")
                for reference in codePlans {
                    addLabeled(
                        reference.code,
                        reference.plan.trimmingCharacters(in: .whitespacesAndNewlines)
                    )
                }
                y += 8
            }
        }

        if !note.cptLines.isEmpty {
            addHeading("CPT Practice Codes")
            for line in note.cptLines {
                addLine(line, spacingAfter: 8)
            }
            addLine(
                "CPT entries are a teaching subset, not the official CPT code set and not a final billing choice.",
                size: 9,
                color: .darkGray
            )
        }

        endPage()
        context.closePDF()

        guard pdfData.length > 0 else {
            throw CocoaError(.fileWriteUnknown)
        }

        return PracticeNotePDFDocument(data: pdfData as Data)
    }
}
