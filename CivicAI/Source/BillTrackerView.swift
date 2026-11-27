//
//  BillTrackerView.swift
//  CivicAI
//
//  FEATURE 8: Visual Bill Tracker — a vertical stepper/timeline showing the
//  bill's progress: Introduced → Committee → House → Senate → Signed.
//

import SwiftUI

struct BillTrackerView: View {
    let bill: Bill

    private var stages: [BillStage] { BillStage.allCases }
    private var currentIndex: Int { bill.currentStage.rawValue }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    CivicHeader(title: "Bill Tracker",
                                subtitle: "\(bill.number) · \(bill.title)")

                    // Progress summary
                    CivicCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Currently at: \(bill.currentStage.title)")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(CivicColor.textPrimary)
                            ProgressView(value: Double(currentIndex + 1),
                                         total: Double(stages.count))
                                .tint(CivicColor.gold)
                            Text("Step \(currentIndex + 1) of \(stages.count)")
                                .font(.caption)
                                .foregroundStyle(CivicColor.textSecondary)
                        }
                    }

                    // Vertical timeline
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(stages) { stage in
                            timelineRow(stage)
                        }
                    }
                    .padding(.horizontal, 4)
                }
                .padding(16)
            }
            .background(CivicColor.background.ignoresSafeArea())
            .navigationTitle("Tracker")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    @ViewBuilder
    private func timelineRow(_ stage: BillStage) -> some View {
        let isDone = stage.rawValue < currentIndex
        let isCurrent = stage.rawValue == currentIndex
        let isLast = stage.rawValue == stages.count - 1

        HStack(alignment: .top, spacing: 14) {
            // Node + connector line
            VStack(spacing: 0) {
                ZStack {
                    Circle()
                        .fill(isDone || isCurrent
                              ? AnyShapeStyle(LinearGradient.civicGold)
                              : AnyShapeStyle(CivicColor.cardMuted))
                        .frame(width: 40, height: 40)
                    Image(systemName: isDone ? "checkmark" : stage.icon)
                        .font(.subheadline.bold())
                        .foregroundStyle(isDone || isCurrent ? .white : CivicColor.textSecondary)
                }
                .overlay(
                    Circle().stroke(CivicColor.gold,
                                    lineWidth: isCurrent ? 3 : 0)
                        .frame(width: 48, height: 48)
                )
                if !isLast {
                    Rectangle()
                        .fill(isDone ? CivicColor.gold : CivicColor.cardMuted)
                        .frame(width: 3, height: 44)
                }
            }

            // Label
            VStack(alignment: .leading, spacing: 3) {
                Text(stage.title)
                    .font(.subheadline.weight(isCurrent ? .bold : .medium))
                    .foregroundStyle(isCurrent ? CivicColor.gold : CivicColor.textPrimary)
                Text(statusText(isDone: isDone, isCurrent: isCurrent))
                    .font(.caption)
                    .foregroundStyle(CivicColor.textSecondary)
            }
            .padding(.top, 8)
            Spacer()
        }
    }

    private func statusText(isDone: Bool, isCurrent: Bool) -> String {
        if isDone { return "Completed" }
        if isCurrent { return "In progress now" }
        return "Upcoming"
    }
}

#Preview {
    BillTrackerView(bill: PreviewData.lakenRileyAct)
}
