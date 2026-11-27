//
//  ProsConsView.swift
//  CivicAI
//
//  FEATURE 4: Neutral Pros & Cons Matrix — a deliberately balanced,
//  two-column layout. Equal visual weight is given to "Potential Benefits"
//  and "Potential Concerns" to keep the presentation objective.
//

import SwiftUI

struct ProsConsView: View {
    let bill: Bill
    @EnvironmentObject var appState: AppState

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                CivicHeader(title: "Balanced View",
                            subtitle: "Neutral pros & cons of \(bill.number)")

                // Neutrality note keeps the framing transparent.
                CivicCard(muted: true) {
                    Label("Presented neutrally — equal weight to both sides.",
                          systemImage: "scalemass")
                        .font(.caption)
                        .foregroundStyle(CivicColor.textSecondary)
                }

                if bill.pros.isEmpty && bill.cons.isEmpty {
                    AnalysisUnavailable(feature: "pros & cons", detail: appState.aiError)
                }

                // Two balanced columns
                HStack(alignment: .top, spacing: 12) {
                    column(title: "Benefits",
                           icon: "hand.thumbsup.fill",
                           color: CivicColor.positive,
                           items: bill.pros)
                    column(title: "Concerns",
                           icon: "hand.thumbsdown.fill",
                           color: CivicColor.caution,
                           items: bill.cons)
                }
            }
            .padding(16)
        }
        .background(CivicColor.background.ignoresSafeArea())
        .navigationTitle("Pros & Cons")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func column(title: String, icon: String, color: Color,
                        items: [ProConItem]) -> some View {
        VStack(spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                Text(title).font(.subheadline.bold())
            }
            .foregroundStyle(color)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(color.opacity(0.12))
            .clipShape(RoundedRectangle(cornerRadius: 12))

            ForEach(items) { item in
                CivicCard {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.title)
                            .font(.footnote.bold())
                            .foregroundStyle(CivicColor.textPrimary)
                        Text(item.detail)
                            .font(.caption2)
                            .foregroundStyle(CivicColor.textSecondary)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .top)
    }
}

#Preview {
    NavigationStack { ProsConsView(bill: PreviewData.lakenRileyAct) }
        .environmentObject(AppState())
}
