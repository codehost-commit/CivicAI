//
//  ComparisonView.swift
//  CivicAI
//
//  "Key Facts" — an AI-generated at-a-glance breakdown of the active bill
//  (main focus, who it affects, estimated cost, timeline, funding, support).
//  All values are produced by GPT from the real bill's identifying info.
//

import SwiftUI

struct ComparisonView: View {
    @EnvironmentObject var appState: AppState

    var bill: Bill { appState.activeBill }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                CivicHeader(title: "Key Facts",
                            subtitle: "\(bill.number) at a glance")

                if bill.metrics.isEmpty {
                    AnalysisUnavailable(feature: "key-facts breakdown", detail: appState.aiError)
                } else {
                    // Bill identity card
                    CivicCard {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(bill.number)
                                .font(.caption.monospaced().bold())
                                .foregroundStyle(CivicColor.gold)
                            Text(bill.title)
                                .font(.subheadline.bold())
                                .foregroundStyle(CivicColor.textPrimary)
                        }
                    }

                    // GPT key-facts table
                    CivicCard {
                        VStack(spacing: 0) {
                            ForEach(Array(bill.metrics.enumerated()), id: \.element.id) { idx, m in
                                HStack(alignment: .top, spacing: 12) {
                                    Text(m.label)
                                        .font(.caption.bold())
                                        .foregroundStyle(CivicColor.textSecondary)
                                        .frame(width: 120, alignment: .leading)
                                    Text(m.value)
                                        .font(.subheadline)
                                        .foregroundStyle(CivicColor.textPrimary)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .padding(.vertical, 11)
                                if idx < bill.metrics.count - 1 {
                                    Divider().overlay(CivicColor.border)
                                }
                            }
                        }
                    }

                    Label("AI-generated from the bill's official text — verify details.",
                          systemImage: "sparkles")
                        .font(.caption2)
                        .foregroundStyle(CivicColor.textSecondary)
                }
            }
            .padding(16)
        }
        .background(CivicColor.background.ignoresSafeArea())
        .navigationTitle("Key Facts")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack { ComparisonView().environmentObject(AppState()) }
}
