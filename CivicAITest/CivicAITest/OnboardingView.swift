//
//  OnboardingView.swift
//  CivicAI
//
//  A short, skippable first-run intro that builds trust by being clear about
//  where the app's facts come from. Shown once (tracked via AppStorage).
//

import SwiftUI

struct OnboardingView: View {
    let onFinish: () -> Void
    @State private var page = 0

    private struct Page {
        let icon: String
        let title: String
        let body: String
    }

    private let pages: [Page] = [
        Page(icon: "building.columns.fill",
             title: "Understand any bill",
             body: "CivicAI turns dense legislation into plain English, shows who it affects, and lets you quiz yourself — so government is easier to follow."),
        Page(icon: "checkmark.seal.fill",
             title: "Built on official data",
             body: "Bill facts — titles, descriptions, and status — come straight from Congress.gov and official congressional data. Your representatives are matched from U.S. Census district data and official member records."),
        Page(icon: "person.2.fill",
             title: "Your reps, your district",
             body: "Enter your ZIP to find your House member and senators, see how House members voted on recent bills, and follow the legislation you care about.")
    ]

    var body: some View {
        ZStack {
            CivicColor.background.ignoresSafeArea()
            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    Button("Skip") { onFinish() }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(CivicColor.textSecondary)
                        .padding(16)
                }

                TabView(selection: $page) {
                    ForEach(Array(pages.enumerated()), id: \.offset) { i, p in
                        VStack(spacing: 22) {
                            Spacer()
                            ZStack {
                                Circle().fill(LinearGradient.civicGold)
                                    .frame(width: 110, height: 110)
                                Image(systemName: p.icon)
                                    .font(.system(size: 48))
                                    .foregroundStyle(.white)
                            }
                            Text(p.title)
                                .font(.title.bold())
                                .multilineTextAlignment(.center)
                                .foregroundStyle(CivicColor.textPrimary)
                            Text(p.body)
                                .font(.body)
                                .multilineTextAlignment(.center)
                                .foregroundStyle(CivicColor.textSecondary)
                                .padding(.horizontal, 28)
                            Spacer()
                        }
                        .tag(i)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .always))

                Button {
                    if page < pages.count - 1 {
                        withAnimation { page += 1 }
                    } else {
                        onFinish()
                    }
                } label: {
                    Label(page == pages.count - 1 ? "Get started" : "Next",
                          systemImage: page == pages.count - 1 ? "checkmark" : "arrow.right")
                }
                .buttonStyle(CivicButtonStyle())
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
        }
    }
}

#Preview {
    OnboardingView {}
}
