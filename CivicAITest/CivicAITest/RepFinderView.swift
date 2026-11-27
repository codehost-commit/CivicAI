//
//  RepFinderView.swift
//  CivicAI
//
//  FEATURE 7: Representative Finder — a ZIP lookup that maps your ZIP to its
//  congressional district (Census ZCTA↔CD119 data) and shows your real House
//  member + two senators from the bundled people.csv. Tapping a member opens
//  their voting record and sponsored bills (Congress.gov).
//

import SwiftUI

struct RepFinderView: View {
    @EnvironmentObject var appState: AppState
    @State private var zip: String = "63367"

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    CivicHeader(title: "Your Representatives",
                                subtitle: headerSubtitle)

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

                    if let d = appState.lastDistrict, !appState.reps.isEmpty {
                        CivicTag(text: "District \(d.label)",
                                 systemImage: "mappin.circle.fill",
                                 color: CivicColor.bronze)
                    }

                    ForEach(appState.reps) { rep in
                        NavigationLink {
                            RepDetailView(rep: rep)
                        } label: {
                            repCard(rep)
                        }
                        .buttonStyle(.plain)
                    }

                    if !appState.reps.isEmpty {
                        Text("Source: ZIP→district from U.S. Census data; members from people.csv. Tap a member for their votes & sponsored bills.")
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

    private var headerSubtitle: String {
        if let d = appState.lastDistrict, !appState.reps.isEmpty {
            return "\(d.stateName) • District \(d.label)"
        }
        return "Find your House member & senators by ZIP"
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
                Image(systemName: "chevron.right")
                    .font(.subheadline)
                    .foregroundStyle(CivicColor.textSecondary)
            }
        }
    }

    @ViewBuilder
    private func portrait(_ rep: Representative) -> some View {
        if let s = rep.imageURL, let url = URL(string: s) {
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let img): img.resizable().scaledToFill()
                default:
                    Image(systemName: rep.photoSymbol).font(.system(size: 28))
                        .foregroundStyle(CivicColor.gold)
                }
            }
            .frame(width: 54, height: 54)
            .clipShape(Circle())
            .overlay(Circle().stroke(CivicColor.gold.opacity(0.4), lineWidth: 1.5))
        } else {
            Image(systemName: rep.photoSymbol)
                .font(.system(size: 40))
                .foregroundStyle(CivicColor.gold)
                .frame(width: 54, height: 54)
        }
    }
}

#Preview {
    RepFinderView().environmentObject(AppState())
}
