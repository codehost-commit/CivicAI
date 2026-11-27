//
//  MediaBiasView.swift
//  CivicAI
//
//  FEATURE 9: Media Bias Detector — visualizes how different outlets frame
//  the same bill, breaking each into Left / Neutral / Right framing with a
//  stacked meter, plus an aggregate gauge across all coverage.
//

import SwiftUI

struct MediaBiasView: View {
    let bill: Bill
    @EnvironmentObject var appState: AppState

    // Aggregate lean across all outlets (averaged).
    private var avgLeft: Double { bill.outlets.map(\.left).reduce(0, +) / Double(max(bill.outlets.count, 1)) }
    private var avgCenter: Double { bill.outlets.map(\.center).reduce(0, +) / Double(max(bill.outlets.count, 1)) }
    private var avgRight: Double { bill.outlets.map(\.right).reduce(0, +) / Double(max(bill.outlets.count, 1)) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                CivicHeader(title: "Media Bias Detector",
                            subtitle: "How outlets frame \(bill.number)")

                if bill.outlets.isEmpty {
                    AnalysisUnavailable(feature: "media-bias analysis", detail: appState.aiError)
                } else {
                mediaContent
                }
            }
            .padding(16)
        }
        .background(CivicColor.background.ignoresSafeArea())
        .navigationTitle("Media Bias")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private var mediaContent: some View {
        VStack(alignment: .leading, spacing: 18) {
                // Aggregate meter
                CivicCard {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Overall coverage balance")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(CivicColor.textPrimary)
                        biasBar(left: avgLeft, center: avgCenter, right: avgRight, height: 18)
                        HStack {
                            legend(MediaOutlet.Lean.left)
                            Spacer()
                            legend(MediaOutlet.Lean.center)
                            Spacer()
                            legend(MediaOutlet.Lean.right)
                        }
                    }
                }

                // Per-outlet breakdown
                Text("By outlet")
                    .font(.headline).foregroundStyle(CivicColor.textPrimary)

                ForEach(bill.outlets) { outlet in
                    CivicCard {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text(outlet.name)
                                    .font(.subheadline.bold())
                                    .foregroundStyle(CivicColor.textPrimary)
                                Spacer()
                                Text(outlet.lean.rawValue + "-leaning")
                                    .font(.caption2.bold())
                                    .foregroundStyle(outlet.lean.color)
                                    .padding(.horizontal, 8).padding(.vertical, 3)
                                    .background(outlet.lean.color.opacity(0.15))
                                    .clipShape(Capsule())
                            }
                            Text(outlet.headline)
                                .font(.footnote.italic())
                                .foregroundStyle(CivicColor.textSecondary)
                            biasBar(left: outlet.left, center: outlet.center,
                                    right: outlet.right, height: 12)
                        }
                    }
                }

                // Neutral-facts callout
                CivicCard(muted: true) {
                    Label("CivicAI strips the spin and shows you the neutral facts of the bill in the Plain English tab.",
                          systemImage: "checkmark.shield.fill")
                        .font(.caption)
                        .foregroundStyle(CivicColor.positive)
                }
        }
    }

    /// A stacked horizontal meter showing left / center / right proportions.
    private func biasBar(left: Double, center: Double, right: Double,
                         height: CGFloat) -> some View {
        GeometryReader { geo in
            let w = geo.size.width
            HStack(spacing: 0) {
                Rectangle().fill(MediaOutlet.Lean.left.color)
                    .frame(width: w * left)
                Rectangle().fill(MediaOutlet.Lean.center.color.opacity(0.5))
                    .frame(width: w * center)
                Rectangle().fill(MediaOutlet.Lean.right.color)
                    .frame(width: w * right)
            }
            .clipShape(Capsule())
        }
        .frame(height: height)
    }

    private func legend(_ lean: MediaOutlet.Lean) -> some View {
        HStack(spacing: 5) {
            Circle().fill(lean.color).frame(width: 9, height: 9)
            Text(lean.rawValue)
                .font(.caption2)
                .foregroundStyle(CivicColor.textSecondary)
        }
    }
}

#Preview {
    NavigationStack { MediaBiasView(bill: PreviewData.lakenRileyAct) }
        .environmentObject(AppState())
}
