//
//  BillQuizView.swift
//  CivicAI
//
//  Runs an AI-generated quiz about a specific bill ("Test yourself on H.R. 29").
//  Self-contained: shuffles options (reusing PresentedQuestion), tracks score,
//  and shows a result card. Ties the Learn experience directly to real bills.
//

import SwiftUI

struct BillQuizView: View {
    let title: String                 // e.g. "H.R. 29"
    let questions: [QuizQuestion]
    @Environment(\.dismiss) private var dismiss

    @State private var run: [PresentedQuestion] = []
    @State private var index = 0
    @State private var correct = 0
    @State private var selected: Int?
    @State private var answered = false
    @State private var finished = false
    @State private var streak = 0
    @State private var longestStreak = 0
    @State private var earnedXP = 0
    @State private var newBadges: [LearnBadge] = []

    private let store = LearnStore.shared
    private var stats: LearnStats { store.stats(totalSets: LearnContent.sets.count) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if finished {
                        resultCard
                    } else if !run.isEmpty {
                        progressCard
                        questionCard
                    }
                }
                .padding(16)
            }
            .background(CivicColor.background.ignoresSafeArea())
            .navigationTitle("Quiz · \(title)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .onAppear(perform: setup)
        }
    }

    private func setup() {
        guard run.isEmpty else { return }
        run = questions.shuffled().map(PresentedQuestion.init)
    }

    private var progressCard: some View {
        CivicCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("\(correct) correct", systemImage: "checkmark.circle.fill")
                        .font(.subheadline.bold())
                        .foregroundStyle(CivicColor.positive)
                    Spacer()
                    Text("Q \(index + 1) / \(run.count)")
                        .font(.caption).foregroundStyle(CivicColor.textSecondary)
                }
                ProgressView(value: Double(index), total: Double(run.count))
                    .tint(CivicColor.gold)
            }
        }
    }

    private var questionCard: some View {
        let q = run[index]
        return CivicCard {
            VStack(alignment: .leading, spacing: 14) {
                Text(q.prompt)
                    .font(.headline).foregroundStyle(CivicColor.textPrimary)

                ForEach(Array(q.options.enumerated()), id: \.offset) { i, option in
                    Button {
                        guard !answered else { return }
                        selected = i; answered = true
                        if i == q.correctIndex {
                            correct += 1; streak += 1
                            longestStreak = max(longestStreak, streak)
                        } else {
                            streak = 0
                        }
                    } label: {
                        HStack {
                            Text(option).font(.subheadline)
                                .foregroundStyle(CivicColor.textPrimary)
                                .multilineTextAlignment(.leading)
                            Spacer()
                            if answered {
                                if i == q.correctIndex {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(CivicColor.positive)
                                } else if i == selected {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundStyle(CivicColor.caution)
                                }
                            }
                        }
                        .padding(12)
                        .background(optionBackground(i: i, correct: q.correctIndex))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .disabled(answered)
                }

                if answered {
                    Text(q.explanation)
                        .font(.caption).foregroundStyle(CivicColor.textSecondary)
                    Button { advance() } label: {
                        Label(index == run.count - 1 ? "See Result" : "Next",
                              systemImage: "arrow.right")
                    }
                    .buttonStyle(CivicButtonStyle())
                }
            }
        }
    }

    private func optionBackground(i: Int, correct correctIdx: Int) -> Color {
        guard answered else { return CivicColor.cardMuted }
        if i == correctIdx { return CivicColor.positive.opacity(0.16) }
        if i == selected { return CivicColor.caution.opacity(0.16) }
        return CivicColor.cardMuted
    }

    private var resultCard: some View {
        VStack(spacing: 16) {
            CivicCard {
                VStack(spacing: 12) {
                    Image(systemName: correct == run.count ? "trophy.fill" : "rosette")
                        .font(.system(size: 44))
                        .foregroundStyle(LinearGradient.civicGold)
                    Text("You scored \(correct) / \(run.count)")
                        .font(.title3.bold()).foregroundStyle(CivicColor.textPrimary)
                    Text("On \(title)")
                        .font(.subheadline).foregroundStyle(CivicColor.textSecondary)
                    Label("+\(earnedXP) XP earned", systemImage: "star.fill")
                        .font(.subheadline.bold())
                        .foregroundStyle(CivicColor.gold)
                    Button { restart() } label: {
                        Label("Try Again", systemImage: "arrow.clockwise")
                    }
                    .buttonStyle(CivicButtonStyle())
                    Button { dismiss() } label: {
                        Label("Done", systemImage: "checkmark")
                    }
                    .buttonStyle(CivicOutlineButtonStyle())
                }
                .frame(maxWidth: .infinity)
            }

            if !newBadges.isEmpty {
                CivicCard(muted: true) {
                    VStack(alignment: .leading, spacing: 12) {
                        Label("New badge\(newBadges.count > 1 ? "s" : "") unlocked!",
                              systemImage: "sparkles")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(CivicColor.gold)
                        ForEach(newBadges) { badge in
                            HStack(spacing: 12) {
                                ZStack {
                                    Circle().fill(LinearGradient.civicGold)
                                        .frame(width: 40, height: 40)
                                    Image(systemName: badge.icon).foregroundStyle(.white)
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(badge.name).font(.subheadline.weight(.semibold))
                                        .foregroundStyle(CivicColor.textPrimary)
                                    Text(badge.perk).font(.caption)
                                        .foregroundStyle(CivicColor.textSecondary)
                                }
                                Spacer()
                            }
                        }
                    }
                }
            }
        }
    }

    private func advance() {
        if index == run.count - 1 {
            finish()
        } else {
            withAnimation { index += 1; selected = nil; answered = false }
        }
    }

    private func finish() {
        let before = Set(LearnContent.badges.filter { $0.isEarned(stats) }.map(\.id))
        earnedXP = store.recordExternalQuiz(id: "bill:\(title)",
                                            total: run.count, correct: correct,
                                            longestStreak: longestStreak)
        let after = LearnContent.badges.filter { $0.isEarned(stats) }
        newBadges = after.filter { !before.contains($0.id) }
        withAnimation { finished = true }
    }

    private func restart() {
        withAnimation {
            run = questions.shuffled().map(PresentedQuestion.init)
            index = 0; correct = 0; selected = nil; answered = false; finished = false
            streak = 0; longestStreak = 0; earnedXP = 0; newBadges = []
        }
    }
}
