//
//  RepFinderView.swift
//  CivicAI
//
//  FEATURE 7: Representative Finder — a ZIP lookup that loads REAL, current
//  members of Congress from the official Congress.gov API (via AppState),
//  rendering profile cards with party, chamber, portrait, and a website link.
//

import SwiftUI

struct RepFinderView: View {
    @EnvironmentObject var appState: AppState
    @State private var zip: String = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    CivicHeader(title: "Your Representatives",
                                subtitle: "Real members of Congress, by ZIP")

                    inputCard

                    if appState.isProcessing {
                        loadingRow
                    }

                    if let msg = appState.statusMessage, appState.reps.isEmpty {
                        CivicCard(muted: true) {
                            Label(msg, systemImage: "info.circle")
                                .font(.footnote)
                                .foregroundStyle(CivicColor.textSecondary)
                        }
                    }

                    ForEach(appState.reps) { repCard($0) }

                    if !appState.reps.isEmpty {
                        Text("Source: Congress.gov — current members for your state. Senators represent the whole state; House members are listed by district.")
                            .font(.caption2)
                            .foregroundStyle(CivicColor.textSecondary)
                    }
                }
                .padding(16)
            }
            .background(CivicColor.background.ignoresSafeArea())
            .navigationTitle("Reps")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var inputCard: some View {
        CivicCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("Enter your ZIP code")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(CivicColor.textPrimary)
                HStack {
                    Image(systemName: "mappin.and.ellipse")
                        .foregroundStyle(CivicColor.gold)
                    TextField("e.g. 30301", text: $zip)
                        .keyboardType(.numberPad)
                        .textFieldStyle(.plain)
                }
                .padding(12)
                .background(CivicColor.cardMuted)
                .clipShape(RoundedRectangle(cornerRadius: 12))

                Button {
                    Task { await appState.findReps(zip: zip) }
                } label: {
                    Label("Find Representatives", systemImage: "magnifyingglass")
                }
                .buttonStyle(CivicButtonStyle())
            }
        }
    }

    private var loadingRow: some View {
        HStack(spacing: 10) {
            ProgressView().tint(CivicColor.gold)
            Text(appState.processingLabel)
                .font(.caption)
                .foregroundStyle(CivicColor.textSecondary)
        }
    }

    private func repCard(_ rep: Representative) -> some View {
        CivicCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    portrait(rep)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(rep.name)
                            .font(.headline)
                            .foregroundStyle(CivicColor.textPrimary)
                        Text(rep.role)
                            .font(.caption)
                            .foregroundStyle(CivicColor.textSecondary)
                        Text(rep.party.rawValue)
                            .font(.caption2.bold())
                            .foregroundStyle(rep.party.color)
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(rep.party.color.opacity(0.14))
                            .clipShape(Capsule())
                    }
                    Spacer()
                }

                if !rep.committees.isEmpty {
                    HStack(spacing: 6) {
                        ForEach(rep.committees, id: \.self) { c in
                            CivicTag(text: c, systemImage: "building.columns.fill")
                        }
                    }
                }

                // Contact / official page
                if let url = repWebsite(rep) {
                    Link(destination: url) {
                        Label("View on Congress.gov", systemImage: "link")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(CivicColor.bronze)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(CivicColor.gold.opacity(0.12))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func portrait(_ rep: Representative) -> some View {
        if let s = rep.imageURL, let url = URL(string: s) {
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let img):
                    img.resizable().scaledToFill()
                default:
                    Image(systemName: rep.photoSymbol).font(.system(size: 30))
                        .foregroundStyle(CivicColor.gold)
                }
            }
            .frame(width: 54, height: 54)
            .clipShape(Circle())
            .overlay(Circle().stroke(CivicColor.gold.opacity(0.4), lineWidth: 1.5))
        } else {
            Image(systemName: rep.photoSymbol)
                .font(.system(size: 44))
                .foregroundStyle(CivicColor.gold)
        }
    }

    /// Build a Congress.gov search link for the member.
    private func repWebsite(_ rep: Representative) -> URL? {
        if !rep.website.isEmpty { return URL(string: rep.website) }
        let q = rep.name.replacingOccurrences(of: " ", with: "+")
        return URL(string: "https://www.congress.gov/members?q=%7B%22search%22%3A%22\(q)%22%7D")
    }
}

#Preview {
    RepFinderView().environmentObject(AppState())
}
