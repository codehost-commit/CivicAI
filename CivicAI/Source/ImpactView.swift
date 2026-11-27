//
//  ImpactView.swift
//  CivicAI
//
//  FEATURE 3: Impact Analyzer — a tabbed, card-based breakdown of how the
//  bill affects Students, Families, and Businesses.
//

import SwiftUI

struct ImpactView: View {
    let bill: Bill
    @EnvironmentObject var appState: AppState
    @State private var audience: ImpactAudience = .students

    var items: [ImpactItem] { bill.impacts[audience] ?? [] }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                CivicHeader(title: "Impact Analyzer",
                            subtitle: "How \(bill.number) could affect you")

                // Audience selector
                Picker("Audience", selection: $audience) {
                    ForEach(ImpactAudience.allCases) { a in
                        Text(a.rawValue).tag(a)
                    }
                }
                .pickerStyle(.segmented)

                // Audience banner
                CivicCard {
                    HStack(spacing: 14) {
                        Image(systemName: audience.icon)
                            .font(.system(size: 30))
                            .foregroundStyle(LinearGradient.civicGold)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(audience.rawValue)
                                .font(.title3.bold())
                                .foregroundStyle(CivicColor.textPrimary)
                            Text("\(items.count) key areas analyzed")
                                .font(.caption)
                                .foregroundStyle(CivicColor.textSecondary)
                        }
                        Spacer()
                    }
                }

                if items.isEmpty {
                    AnalysisUnavailable(feature: "impact analysis", detail: appState.aiError)
                }

                // Impact items
                ForEach(items) { item in
                    CivicCard {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: item.sentiment.icon)
                                .font(.title3)
                                .foregroundStyle(item.sentiment.color)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(item.area)
                                    .font(.subheadline.bold())
                                    .foregroundStyle(CivicColor.textPrimary)
                                Text(item.detail)
                                    .font(.footnote)
                                    .foregroundStyle(CivicColor.textSecondary)
                            }
                        }
                    }
                    .transition(.opacity.combined(with: .move(edge: .trailing)))
                }
            }
            .padding(16)
            .animation(.easeInOut, value: audience)
        }
        .background(CivicColor.background.ignoresSafeArea())
        .navigationTitle("Impact")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack { ImpactView(bill: PreviewData.lakenRileyAct) }
        .environmentObject(AppState())
}
