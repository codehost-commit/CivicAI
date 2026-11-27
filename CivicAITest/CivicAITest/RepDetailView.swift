//
//  RepDetailView.swift
//  CivicAI
//
//  Tapping a representative opens this screen: their identity + party, how they
//  voted on recent House roll-call votes (House members), and their most recent
//  sponsored legislation. Data comes from the Congress.gov API via
//  RepActivityLoader.
//

import SwiftUI

struct RepDetailView: View {
    let rep: Representative
    @StateObject private var loader: RepActivityLoader

    init(rep: Representative) {
        self.rep = rep
        _loader = StateObject(wrappedValue: RepActivityLoader(rep: rep))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                profileCard

                if loader.isLoading {
                    loadingRow
                }
                if let error = loader.error {
                    CivicCard(muted: true) {
                        Label(error, systemImage: "exclamationmark.triangle")
                            .font(.footnote)
                            .foregroundStyle(CivicColor.caution)
                    }
                }

                if !rep.isSenator {
                    votesSection
                }
                sponsoredSection

                if let note = loader.note {
                    Text(note)
                        .font(.caption2)
                        .foregroundStyle(CivicColor.textSecondary)
                }
                Text("Source: Congress.gov. Voting records use the House Roll Call Votes API (House members, 118th–119th Congress).")
                    .font(.caption2)
                    .foregroundStyle(CivicColor.textSecondary)
            }
            .padding(16)
        }
        .background(CivicColor.background.ignoresSafeArea())
        .navigationTitle(rep.isSenator ? "Senator" : "Representative")
        .navigationBarTitleDisplayMode(.inline)
        .task { await loader.loadIfNeeded() }
    }

    // MARK: Profile

    private var profileCard: some View {
        CivicCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 14) {
                    portrait
                    VStack(alignment: .leading, spacing: 4) {
                        Text(rep.name)
                            .font(.title3.bold())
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

                if let url = congressURL {
                    Link(destination: url) {
                        Label("View official page on Congress.gov", systemImage: "link")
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
    private var portrait: some View {
        if let s = loader.portraitURL, let url = URL(string: s) {
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let img): img.resizable().scaledToFill()
                default:
                    Image(systemName: rep.photoSymbol).font(.system(size: 32))
                        .foregroundStyle(CivicColor.gold)
                }
            }
            .frame(width: 64, height: 64)
            .clipShape(Circle())
            .overlay(Circle().stroke(CivicColor.gold.opacity(0.4), lineWidth: 1.5))
        } else {
            Image(systemName: rep.photoSymbol)
                .font(.system(size: 50))
                .foregroundStyle(CivicColor.gold)
        }
    }

    private var loadingRow: some View {
        HStack(spacing: 10) {
            ProgressView().tint(CivicColor.gold)
            Text("Loading activity from Congress.gov…")
                .font(.caption).foregroundStyle(CivicColor.textSecondary)
        }
    }

    // MARK: Votes

    private var votesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Recent House Votes", systemImage: "checkmark.seal.fill")
                .font(.headline).foregroundStyle(CivicColor.textPrimary)

            if loader.votes.isEmpty && loader.loaded && loader.error == nil {
                CivicCard(muted: true) {
                    Text("No recent roll-call votes to show.")
                        .font(.footnote).foregroundStyle(CivicColor.textSecondary)
                }
            } else {
                ForEach(loader.votes) { vote in
                    voteRow(vote)
                }
            }
        }
    }

    private func positionColor(_ position: String) -> Color {
        switch position.lowercased() {
        case "yea", "aye", "yes": return CivicColor.positive
        case "nay", "no":         return CivicColor.caution
        default:                  return CivicColor.textSecondary
        }
    }
    private func positionIcon(_ position: String) -> String {
        switch position.lowercased() {
        case "yea", "aye", "yes": return "hand.thumbsup.fill"
        case "nay", "no":         return "hand.thumbsdown.fill"
        default:                  return "minus.circle.fill"
        }
    }

    private func voteRow(_ vote: VoteRecord) -> some View {
        let content = CivicCard {
            HStack(spacing: 12) {
                VStack(spacing: 2) {
                    Image(systemName: positionIcon(vote.position))
                        .foregroundStyle(positionColor(vote.position))
                    Text(vote.position)
                        .font(.caption2.bold())
                        .foregroundStyle(positionColor(vote.position))
                }
                .frame(width: 64)

                VStack(alignment: .leading, spacing: 3) {
                    Text(vote.billLabel)
                        .font(.subheadline.bold())
                        .foregroundStyle(CivicColor.textPrimary)
                    HStack(spacing: 6) {
                        CivicTag(text: vote.result,
                                 color: vote.result.lowercased().contains("pass")
                                        || vote.result.lowercased().contains("agreed")
                                        ? CivicColor.positive : CivicColor.caution)
                        Text(vote.date)
                            .font(.caption2).foregroundStyle(CivicColor.textSecondary)
                    }
                }
                Spacer()
                if vote.legislationUrl != nil {
                    Image(systemName: "chevron.right")
                        .font(.caption).foregroundStyle(CivicColor.textSecondary)
                }
            }
        }
        return Group {
            if let s = vote.legislationUrl, let url = URL(string: s) {
                Link(destination: url) { content }.buttonStyle(.plain)
            } else {
                content
            }
        }
    }

    // MARK: Sponsored

    private var sponsoredSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Recent Sponsored Bills", systemImage: "doc.text.fill")
                .font(.headline).foregroundStyle(CivicColor.textPrimary)

            if loader.sponsored.isEmpty {
                if loader.loaded && loader.error == nil {
                    CivicCard(muted: true) {
                        Text("No sponsored legislation found.")
                            .font(.footnote).foregroundStyle(CivicColor.textSecondary)
                    }
                }
            } else {
                ForEach(loader.sponsored) { bill in
                    sponsoredRow(bill)
                }
            }
        }
    }

    private func sponsoredRow(_ bill: SponsoredBill) -> some View {
        let content = CivicCard {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(bill.label)
                        .font(.subheadline.bold())
                        .foregroundStyle(CivicColor.bronze)
                    Spacer()
                    if !bill.date.isEmpty {
                        Text(bill.date)
                            .font(.caption2).foregroundStyle(CivicColor.textSecondary)
                    }
                }
                Text(bill.title)
                    .font(.subheadline)
                    .foregroundStyle(CivicColor.textPrimary)
                    .lineLimit(3)
                if !bill.latestAction.isEmpty {
                    Text(bill.latestAction)
                        .font(.caption2)
                        .foregroundStyle(CivicColor.textSecondary)
                        .lineLimit(2)
                }
            }
        }
        return Group {
            if let url = bill.webURL {
                Link(destination: url) { content }.buttonStyle(.plain)
            } else {
                content
            }
        }
    }

    // MARK: Helpers

    private var congressURL: URL? {
        let q = rep.name.replacingOccurrences(of: " ", with: "+")
        return URL(string: "https://www.congress.gov/members?q=%7B%22search%22%3A%22\(q)%22%7D")
    }
}
