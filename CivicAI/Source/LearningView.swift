//
//  LearningView.swift
//  CivicAI
//
//  FEATURE 10: Civic Learning Mode (Gamified) — a quiz ("Can you guess if
//  this bill passed?") with scoring, a progress bar, and a Badges gallery
//  to keep students engaged.
//

import SwiftUI

struct LearningView: View {
    private let questions = PreviewData.quiz
    private let badges = PreviewData.badges

    @State private var index = 0
    @State private var score = 0
    @State private var selected: Int? = nil
    @State private var answered = false
    @State private var finished = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    CivicHeader(title: "Civic Learning",
                                subtitle: "Test your government know-how")

                    if finished {
                        resultsCard
                    } else {
                        progressCard
                        questionCard
                    }

                    badgesGallery
                }
                .padding(16)
            }
            .background(CivicColor.background.ignoresSafeArea())
            .navigationTitle("Learn")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    // MARK: Progress

    private var progressCard: some View {
        CivicCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("Score: \(score)", systemImage: "star.fill")
                        .font(.subheadline.bold())
                        .foregroundStyle(CivicColor.gold)
                    Spacer()
                    Text("Q \(index + 1) / \(questions.count)")
                        .font(.caption)
                        .foregroundStyle(CivicColor.textSecondary)
                }
                ProgressView(value: Double(index), total: Double(questions.count))
                    .tint(CivicColor.gold)
            }
        }
    }

    // MARK: Question

    private var questionCard: some View {
        let q = questions[index]
        return CivicCard {
            VStack(alignment: .leading, spacing: 14) {
                Text(q.prompt)
                    .font(.headline)
                    .foregroundStyle(CivicColor.textPrimary)

                ForEach(Array(q.options.enumerated()), id: \.offset) { i, option in
                    Button {
                        guard !answered else { return }
                        selected = i
                        answered = true
                        if i == q.correctIndex { score += 1 }
                    } label: {
                        HStack {
                            Text(option)
                                .font(.subheadline)
                                .foregroundStyle(CivicColor.textPrimary)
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
                        .font(.caption)
                        .foregroundStyle(CivicColor.textSecondary)
                        .padding(.top, 2)

                    Button {
                        advance()
                    } label: {
                        Label(index == questions.count - 1 ? "See Results" : "Next Question",
                              systemImage: "arrow.right")
                    }
                    .buttonStyle(CivicButtonStyle())
                }
            }
        }
    }

    private func optionBackground(i: Int, correct: Int) -> Color {
        guard answered else { return CivicColor.cardMuted }
        if i == correct { return CivicColor.positive.opacity(0.18) }
        if i == selected { return CivicColor.caution.opacity(0.18) }
        return CivicColor.cardMuted
    }

    // MARK: Results

    private var resultsCard: some View {
        CivicCard {
            VStack(spacing: 12) {
                Image(systemName: "trophy.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(LinearGradient.civicGold)
                Text("You scored \(score) / \(questions.count)")
                    .font(.title3.bold())
                    .foregroundStyle(CivicColor.textPrimary)
                Text(score == questions.count
                     ? "Perfect! You're a Civic Scholar."
                     : "Nice work — play again to earn more badges.")
                    .font(.subheadline)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(CivicColor.textSecondary)
                Button { restart() } label: {
                    Label("Play Again", systemImage: "arrow.clockwise")
                }
                .buttonStyle(CivicButtonStyle())
            }
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: Badges

    private var badgesGallery: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Badges Earned")
                .font(.headline).foregroundStyle(CivicColor.textPrimary)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3),
                      spacing: 12) {
                ForEach(badges) { badge in
                    VStack(spacing: 6) {
                        ZStack {
                            Circle()
                                .fill(badge.earned
                                      ? AnyShapeStyle(LinearGradient.civicGold)
                                      : AnyShapeStyle(CivicColor.cardMuted))
                                .frame(width: 58, height: 58)
                            Image(systemName: badge.icon)
                                .font(.title3)
                                .foregroundStyle(badge.earned ? .white : CivicColor.textSecondary)
                        }
                        Text(badge.name)
                            .font(.caption2)
                            .multilineTextAlignment(.center)
                            .foregroundStyle(badge.earned ? CivicColor.textPrimary : CivicColor.textSecondary)
                    }
                    .opacity(badge.earned ? 1 : 0.55)
                }
            }
        }
    }

    // MARK: Logic

    private func advance() {
        if index == questions.count - 1 {
            withAnimation { finished = true }
        } else {
            withAnimation {
                index += 1
                selected = nil
                answered = false
            }
        }
    }

    private func restart() {
        withAnimation {
            index = 0; score = 0; selected = nil; answered = false; finished = false
        }
    }
}

#Preview {
    LearningView()
}
