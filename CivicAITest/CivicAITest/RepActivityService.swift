//
//  RepActivityService.swift
//  CivicAI
//
//  Fetches a representative's recent activity from the Congress.gov API for the
//  detail screen:
//   • Resolves the member's BioGuide ID + official portrait (people.csv has no
//     BioGuide), via the by-state member list.
//   • House members: how they voted on the 5 most recent roll-call votes
//     (House Roll Call Votes beta endpoints — House-only, 118th/119th Congress).
//   • Everyone: their most recent sponsored legislation.
//
//  Senate roll-call votes are NOT available in the Congress.gov API, so senators
//  show sponsored legislation only (with a note).
//
//  The networking + model types are `nonisolated` so they can run off the main
//  actor (this project defaults to main-actor isolation); the API key is passed
//  in from the main actor rather than read across the isolation boundary.
//

import SwiftUI
import Combine

// MARK: - Display models

nonisolated struct VoteRecord: Identifiable {
    let id = UUID()
    let billLabel: String        // "HR 3424"
    let result: String           // "Passed"
    let date: String             // "Sep 8, 2025"
    let position: String         // "Yea" / "Nay" / "Present" / "Not Voting"
    let legislationUrl: String?
}

nonisolated struct SponsoredBill: Identifiable {
    let id = UUID()
    let label: String            // "S 4822"
    let title: String
    let date: String
    let latestAction: String
    let webURL: URL?
}

// MARK: - Activity cache (lets us prefetch during the splash)

@MainActor
final class RepActivityCache {
    static let shared = RepActivityCache()
    struct Entry {
        var portraitURL: String?
        var votes: [VoteRecord]
        var sponsored: [SponsoredBill]
        var note: String?
    }
    private var store: [String: Entry] = [:]
    func get(_ key: String) -> Entry? { store[key] }
    func set(_ key: String, _ entry: Entry) { store[key] = entry }

    static func key(for rep: Representative) -> String {
        "\(rep.lastName.lowercased())|\(rep.stateAbbr)|\(rep.isSenator)|\(rep.districtNumber ?? -1)"
    }
}

// MARK: - Loader (one per detail screen)

@MainActor
final class RepActivityLoader: ObservableObject {

    @Published var portraitURL: String?
    @Published var votes: [VoteRecord] = []
    @Published var sponsored: [SponsoredBill] = []
    @Published var isLoading = false
    @Published var loaded = false
    @Published var note: String?        // contextual note (e.g. Senate votes)
    @Published var error: String?

    private let rep: Representative
    init(rep: Representative) {
        self.rep = rep
        self.portraitURL = rep.imageURL
    }

    func loadIfNeeded() async {
        guard !loaded, !isLoading else { return }

        // Use prefetched data if we have it (instant open).
        if let cached = RepActivityCache.shared.get(RepActivityCache.key(for: rep)) {
            portraitURL = cached.portraitURL ?? portraitURL
            votes = cached.votes
            sponsored = cached.sponsored
            note = cached.note
            loaded = true
            return
        }

        guard CongressService.isConfigured else {
            error = "Add your Congress.gov key (CongressService.apiKey) to load voting records and sponsored bills."
            return
        }
        isLoading = true
        let key = CongressService.apiKey
        defer {
            isLoading = false; loaded = true
            // Cache successful results for instant re-open / prefetch reuse.
            if error == nil {
                RepActivityCache.shared.set(
                    RepActivityCache.key(for: rep),
                    RepActivityCache.Entry(portraitURL: portraitURL, votes: votes,
                                           sponsored: sponsored, note: note))
            }
        }

        // 1) Resolve BioGuide + portrait.
        let resolved = await RepAPI.resolveMember(stateAbbr: rep.stateAbbr,
                                                  lastName: rep.lastName,
                                                  isSenator: rep.isSenator,
                                                  districtNumber: rep.districtNumber,
                                                  apiKey: key)
        guard let member = resolved else {
            error = "Couldn't match \(rep.name) on Congress.gov."
            return
        }
        if let img = member.imageUrl { portraitURL = img }

        // 2) Votes (House only) + 3) sponsored legislation.
        if rep.isSenator {
            note = "Senate roll-call votes aren't available in the Congress.gov API yet — showing sponsored legislation."
            sponsored = await RepAPI.sponsored(bioguide: member.bioguideId, apiKey: key)
        } else {
            async let voteList = RepAPI.recentHouseVotes(bioguide: member.bioguideId, limit: 5, apiKey: key)
            async let sponsoredList = RepAPI.sponsored(bioguide: member.bioguideId, apiKey: key)
            votes = await voteList
            sponsored = await sponsoredList
            if votes.isEmpty { note = "No recent House roll-call votes found for this member." }
        }
    }
}

// MARK: - Networking (off the main actor)

nonisolated enum RepAPI {

    private static let base = "https://api.congress.gov/v3"
    private static let congress = 119

    private static let session: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 25; cfg.timeoutIntervalForResource = 40
        return URLSession(configuration: cfg)
    }()

    private static func get<T: Decodable>(_ urlString: String, apiKey: String, as type: T.Type) async -> T? {
        guard var comps = URLComponents(string: urlString) else { return nil }
        var items = comps.queryItems ?? []
        items.append(URLQueryItem(name: "format", value: "json"))
        items.append(URLQueryItem(name: "api_key", value: apiKey))
        comps.queryItems = items
        guard let url = comps.url else { return nil }
        var req = URLRequest(url: url)
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        guard let (data, resp) = try? await session.data(for: req),
              let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    // MARK: Portraits for the list (one call per state covers all members)

    struct MemberPortrait {
        let lastName: String; let isSenator: Bool; let district: Int?; let imageUrl: String?
    }

    static func statePortraits(stateAbbr: String, apiKey: String) async -> [MemberPortrait] {
        let resp = await get("\(base)/member/\(stateAbbr)?currentMember=true&limit=60",
                             apiKey: apiKey, as: MemberListResp.self)
        guard let members = resp?.members else { return [] }
        return members.map { m in
            let last = (m.name ?? "").split(separator: ",").first
                .map { $0.trimmingCharacters(in: .whitespaces) } ?? ""
            let isSen = (m.terms?.item?.last?.chamber ?? "").lowercased().contains("senate")
            return MemberPortrait(lastName: last, isSenator: isSen,
                                  district: m.district, imageUrl: m.depiction?.imageUrl)
        }
    }

    // MARK: Member resolution

    struct ResolvedMember { let bioguideId: String; let imageUrl: String? }

    static func resolveMember(stateAbbr: String, lastName: String,
                              isSenator: Bool, districtNumber: Int?,
                              apiKey: String) async -> ResolvedMember? {
        let resp = await get("\(base)/member/\(stateAbbr)?currentMember=true&limit=60",
                             apiKey: apiKey, as: MemberListResp.self)
        guard let members = resp?.members else { return nil }

        let wantLast = lastName.lowercased()
        let matches = members.filter { m in
            let last = (m.name ?? "").split(separator: ",").first.map {
                $0.trimmingCharacters(in: .whitespaces).lowercased()
            } ?? ""
            let chamberOK = (m.terms?.item?.last?.chamber ?? "").lowercased().contains("senate") == isSenator
            return last == wantLast && chamberOK
        }
        let pick = matches.count > 1
            ? (matches.first { $0.district == districtNumber } ?? matches.first)
            : matches.first
        guard let m = pick, let bio = m.bioguideId else { return nil }
        return ResolvedMember(bioguideId: bio, imageUrl: m.depiction?.imageUrl)
    }

    // MARK: House votes

    static func recentHouseVotes(bioguide: String, limit: Int, apiKey: String) async -> [VoteRecord] {
        // The list isn't date-sorted server-side, so page through and sort here.
        var all: [HouseVote] = []
        for offset in stride(from: 0, to: 600, by: 250) {
            guard let page = await get("\(base)/house-vote/\(congress)?limit=250&offset=\(offset)",
                                       apiKey: apiKey, as: VoteListResp.self),
                  let votes = page.houseRollCallVotes, !votes.isEmpty else { break }
            all.append(contentsOf: votes)
            if votes.count < 250 { break }
        }
        let recent = all
            .sorted { ($0.startDate ?? "") > ($1.startDate ?? "") }
            .prefix(limit)

        // Fetch each roll call's member list concurrently, find this member.
        var records: [(String, VoteRecord)] = []
        await withTaskGroup(of: (String, VoteRecord)?.self) { group in
            for v in recent {
                guard let voteURL = v.url else { continue }
                group.addTask {
                    guard let mv = await get("\(voteURL)/members", apiKey: apiKey, as: MemberVotesResp.self),
                          let item = mv.houseRollCallVoteMemberVotes?.results?.first(where: {
                              ($0.bioguideID ?? "").uppercased() == bioguide.uppercased()
                          }) else { return nil }
                    let label = "\(v.legislationType ?? "") \(v.legislationNumber ?? "")"
                        .trimmingCharacters(in: .whitespaces)
                    let rec = VoteRecord(billLabel: label.isEmpty ? "Roll Call \(v.rollCallNumber ?? 0)" : label,
                                         result: v.result ?? "—",
                                         date: DateFmt.pretty(v.startDate),
                                         position: item.voteCast ?? "—",
                                         legislationUrl: v.legislationUrl)
                    return (v.startDate ?? "", rec)
                }
            }
            for await r in group { if let r { records.append(r) } }
        }
        return records.sorted { $0.0 > $1.0 }.map { $0.1 }
    }

    // MARK: Sponsored legislation

    static func sponsored(bioguide: String, limit: Int = 5, apiKey: String) async -> [SponsoredBill] {
        guard let resp = await get("\(base)/member/\(bioguide)/sponsored-legislation?limit=\(limit)",
                                   apiKey: apiKey, as: SponsoredResp.self),
              let items = resp.sponsoredLegislation else { return [] }
        return items.prefix(limit).map { s in
            let label = "\(s.type ?? "") \(s.number ?? "")".trimmingCharacters(in: .whitespaces)
            return SponsoredBill(
                label: label,
                title: s.title ?? "Untitled measure",
                date: DateFmt.pretty(s.introducedDate),
                latestAction: s.latestAction?.text ?? "",
                webURL: Self.webURL(type: s.type, number: s.number, congress: s.congress))
        }
    }

    private static func webURL(type: String?, number: String?, congress: Int?) -> URL? {
        guard let type, let number, let congress else { return nil }
        let path: String
        switch type.uppercased() {
        case "HR":      path = "house-bill"
        case "S":       path = "senate-bill"
        case "HJRES":   path = "house-joint-resolution"
        case "SJRES":   path = "senate-joint-resolution"
        case "HCONRES": path = "house-concurrent-resolution"
        case "SCONRES": path = "senate-concurrent-resolution"
        case "HRES":    path = "house-resolution"
        case "SRES":    path = "senate-resolution"
        default:        return nil
        }
        return URL(string: "https://www.congress.gov/bill/\(congress)/\(path)/\(number)")
    }
}

// MARK: - Decodables

private nonisolated struct MemberListResp: Decodable { let members: [M]?
    struct M: Decodable {
        let bioguideId: String?; let name: String?; let partyName: String?
        let state: String?; let district: Int?; let depiction: Dep?; let terms: Terms?
    }
    struct Dep: Decodable { let imageUrl: String? }
    struct Terms: Decodable { let item: [T]? }
    struct T: Decodable { let chamber: String? }
}

private nonisolated struct VoteListResp: Decodable { let houseRollCallVotes: [HouseVote]? }
private nonisolated struct HouseVote: Decodable {
    let rollCallNumber: Int?; let sessionNumber: Int?
    let legislationType: String?; let legislationNumber: String?
    let result: String?; let startDate: String?
    let url: String?; let legislationUrl: String?
}

private nonisolated struct MemberVotesResp: Decodable { let houseRollCallVoteMemberVotes: MV?
    struct MV: Decodable { let results: [Item]? }
    struct Item: Decodable {
        let bioguideID: String?; let voteCast: String?
        let firstName: String?; let lastName: String?; let voteState: String?
    }
}

private nonisolated struct SponsoredResp: Decodable { let sponsoredLegislation: [SL]?
    struct SL: Decodable {
        let congress: Int?; let number: String?; let type: String?
        let title: String?; let introducedDate: String?; let latestAction: LA?
    }
    struct LA: Decodable { let actionDate: String?; let text: String? }
}

// MARK: - Date formatting

nonisolated enum DateFmt {
    /// Formatters are created per call (DateFormatter isn't thread-safe and this
    /// runs from concurrent tasks).
    static func pretty(_ raw: String?) -> String {
        guard let raw, !raw.isEmpty else { return "" }
        let out = DateFormatter()
        out.dateFormat = "MMM d, yyyy"; out.locale = Locale(identifier: "en_US")

        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime]
        if let d = iso.date(from: raw) { return out.string(from: d) }

        let ymd = DateFormatter()
        ymd.dateFormat = "yyyy-MM-dd"; ymd.locale = Locale(identifier: "en_US_POSIX")
        if let d = ymd.date(from: String(raw.prefix(10))) { return out.string(from: d) }

        return String(raw.prefix(10))
    }
}
