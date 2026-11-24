//
//  LocalAITestView.swift
//  MADeskAssistant
//

import SwiftUI

struct LocalAITestView: View {
    let ai: LocalAIService

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            DeskScreenHeader(
                title: "Local AI",
                subtitle: "On-device model status",
                systemImage: "brain.head.profile"
            )

            VStack(alignment: .leading, spacing: 12) {
                Label {
                    Text(ai.statusMessage)
                        .textSelection(.enabled)
                } icon: {
                    Image(systemName: ai.isAvailable ? "checkmark.circle.fill" : "info.circle")
                        .foregroundStyle(ai.isAvailable ? .green : .secondary)
                }

                Text(ai.isAvailable
                     ? "Ask a normal question on Home. Note edits, ICD-10 lookup, and CPT codes still use the desk commands."
                     : "The desk commands do not need this model.")
                    .font(.callout)
                    .foregroundStyle(.secondary)

                if ai.isLoading {
                    ProgressView("Checking the on-device model")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .deskCard()
        }
        .deskColumn(maxWidth: 760)
        .frame(maxHeight: .infinity, alignment: .top)
        .navigationTitle("Local AI")
        .task { await ai.prepareIfNeeded() }
    }
}
