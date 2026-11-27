//
//  PreviewData.swift
//  CivicAI
//
//  The data layer. Facts come from a REAL local dataset; GPT only explains.
//
//   • BillDatabase — loads `bills.csv` (16,737 real 119th-Congress bills) that
//     ships in the app bundle. Source of truth for bill numbers, titles,
//     descriptions, status, and official links. No network, no timeouts.
//   • CongressService — REAL members of Congress by ZIP→state (Congress.gov)
//     for the Reps tab (the CSV has bills, not representatives).
//   • AIService — OpenAI (GPT) ONLY rewrites the real bill into 5 reading
//     levels + impact / pros-cons / media / Q&A. Never a source of facts.
//   • AppState — the app-wide MVVM view model.
//   • PreviewData (below) — two bundled real laws for instant content.
//
//  ── ADD THE DATA FILE ──────────────────────────────────────────
//  Drag `bills.csv` (in your CAC folder) into the Xcode project navigator and
//  CHECK "Copy items if needed" + the app target. That's what makes search work.
//
//  ── OPTIONAL KEYS (paste below) ────────────────────────────────
//   • OpenAI (AI explanations): https://platform.openai.com/api-keys → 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
//   • Congress.gov (Reps tab):  https://api.congress.gov/sign-up/   → Gca1gxBNKCAKZeSoxMTwumaUCCWzMQGuP8jKFSRG
//

import SwiftUI
import Combine

enum APIError: Error { case network, http(Int), decoding, server(Int, String) }

/// OpenAI returns an error body like { "error": { "message": "..." } }.
private struct OpenAIErr: Decodable { struct E: Decodable { let message: String? }; let error: E? }

// MARK: - Local bill dataset (bills.csv → real facts)

final class BillDatabase {
    static let shared = BillDatabase()

    private var byNumber: [String: CSVBill] = [:]
    private var recentCache: [Bill] = []
    private var loaded = false

    /// True when bills.csv is present in the app bundle.
    var isAvailable: Bool {
        Bundle.main.url(forResource: "bills", withExtension: "csv") != nil
    }

    /// Parse the CSV once (called off the main thread).
    private func loadIfNeeded() {
        guard !loaded else { return }
        loaded = true
        guard let url = Bundle.main.url(forResource: "bills", withExtension: "csv"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return }

        let rows = CSV.parse(text)
        guard let header = rows.first else { return }
        var idx: [String: Int] = [:]
        for (i, name) in header.enumerated() { idx[name.trimmingCharacters(in: .whitespaces)] = i }
        func col(_ r: [String], _ name: String) -> String {
            guard let i = idx[name], i < r.count else { return "" }
            return r[i]
        }

        var recents: [(date: String, bill: CSVBill)] = []
        for r in rows.dropFirst() where r.count >= header.count {
            let number = col(r, "bill_number").uppercased()
            guard !number.isEmpty else { continue }
            let b = CSVBill(
                number: number,
                title: col(r, "title"),
                description: col(r, "description"),
                statusDesc: col(r, "status_desc"),
                statusDate: col(r, "status_date"),
                lastAction: col(r, "last_action"),
                url: col(r, "url"),
                stateLink: col(r, "state_link"))
            byNumber[number] = b
            // Eligible for the "recent" feed: has a real status + isn't a placeholder.
            if !b.statusDesc.isEmpty, !b.statusDate.isEmpty,
               b.title != "Reserved for the Speaker." {
                recents.append((b.statusDate, b))
            }
        }
        recentCache = recents
            .sorted { $0.date > $1.date }
            .prefix(40)
            .map { $0.bill.toBill() }
    }

    /// Find a bill by a typed number, translating Congress-style → LegiScan-style.
    func find(_ input: String) -> Bill? {
        loadIfNeeded()
        for candidate in Self.candidates(input) {
            if let hit = byNumber[candidate] { return hit.toBill() }
        }
        return nil
    }

    func recent(limit: Int = 18) -> [Bill] {
        loadIfNeeded()
        return Array(recentCache.prefix(limit))
    }

    /// Ordered candidate keys. "HR 1234" → ["HB1234","HR1234"] because in the
    /// LegiScan dataset a House *bill* is "HB" and "HR" is a House *resolution*.
    static func candidates(_ input: String) -> [String] {
        let norm = input.uppercased().filter { $0.isLetter || $0.isNumber }
        guard !norm.isEmpty else { return [] }
        let letters = String(norm.prefix { $0.isLetter })
        let digits = String(norm.drop { $0.isLetter })
        guard !digits.isEmpty else { return [norm] }
        switch letters {
        case "HR":              return ["HB" + digits, "HR" + digits]
        case "S":               return ["SB" + digits, "S" + digits]
        case "HRES":            return ["HR" + digits]
        case "SRES":            return ["SR" + digits]
        case "HJRES", "HJ":     return ["HJR" + digits]
        case "SJRES", "SJ":     return ["SJR" + digits]
        case "HCONRES":         return ["HCR" + digits]
        case "SCONRES":         return ["SCR" + digits]
        default:                return [letters + digits]   // HB, SB, HR, SR, HJR…
        }
    }
}

private struct CSVBill {
    let number: String
    let title: String
    let description: String
    let statusDesc: String
    let statusDate: String
    let lastAction: String
    let url: String
    let stateLink: String

    func toBill() -> Bill {
        Bill(
            number: BillNum.pretty(number),
            title: title.isEmpty ? BillNum.pretty(number) : title,
            scope: .federal,
            sponsor: "119th Congress",
            summaryTag: BillNum.chamberTag(number),
            congress: 119,
            billType: BillNum.type(number),
            billNumberRaw: BillNum.digits(number),
            originalText: title,
            simplified: nil,
            plainSummary: description.isEmpty ? (title.isEmpty ? "No description available." : title) : description,
            currentStage: BillStatus.stage(desc: statusDesc, action: lastAction),
            stageDetail: lastAction.isEmpty ? (statusDesc.isEmpty ? nil : statusDesc) : lastAction,
            impacts: [:], pros: [], cons: [], outlets: [],
            suggestedQuestions: ["What does this bill do?",
                                 "Who does it affect?",
                                 "What's its current status?"],
            answers: [:], isLive: true,
            legiscanID: nil,
            sourceURL: stateLink.isEmpty ? (url.isEmpty ? nil : url) : stateLink)
    }
}

// A small, quote-aware CSV parser (handles commas + "" inside quoted fields).
enum CSV {
    static func parse(_ text: String) -> [[String]] {
        var rows: [[String]] = []
        var row: [String] = []
        var field = ""
        var inQuotes = false
        var i = text.startIndex
        while i < text.endIndex {
            let ch = text[i]
            if inQuotes {
                if ch == "\"" {
                    let next = text.index(after: i)
                    if next < text.endIndex && text[next] == "\"" { field.append("\""); i = next }
                    else { inQuotes = false }
                } else { field.append(ch) }
            } else {
                switch ch {
                case "\"": inQuotes = true
                case ",": row.append(field); field = ""
                case "\n": row.append(field); field = ""; rows.append(row); row = []
                case "\r": break
                default: field.append(ch)
                }
            }
            i = text.index(after: i)
        }
        if !field.isEmpty || !row.isEmpty { row.append(field); rows.append(row) }
        return rows
    }
}

enum BillNum {
    static func type(_ n: String) -> String { String(n.lowercased().prefix { $0.isLetter }) }
    static func digits(_ n: String) -> String { n.filter(\.isNumber) }
    static func pretty(_ n: String) -> String {
        let letters = n.prefix { $0.isLetter }
        let nums = n.drop { $0.isLetter }
        return nums.isEmpty ? n : "\(letters.uppercased()) \(nums)"
    }
    /// Friendly chamber tag for the header pill.
    static func chamberTag(_ n: String) -> String {
        switch String(n.uppercased().prefix { $0.isLetter }) {
        case "HB":  return "House Bill"
        case "SB":  return "Senate Bill"
        case "HR":  return "House Resolution"
        case "SR":  return "Senate Resolution"
        case "HJR": return "House Joint Res."
        case "SJR": return "Senate Joint Res."
        case "HCR": return "House Concurrent Res."
        case "SCR": return "Senate Concurrent Res."
        default:    return "Federal"
        }
    }
}

enum BillStatus {
    static func stage(desc: String, action: String) -> BillStage {
        let a = action.lowercased()
        if a.contains("public law") || a.contains("signed") || a.contains("chaptered")
            || a.contains("became law") { return .signed }
        switch desc.lowercased() {
        case "passed":   return .signed
        case "enrolled": return .senateVote
        case "engrossed": return .houseVote
        case "vetoed", "failed": return .senateVote
        case "introduced":
            return (a.contains("committee") || a.contains("referred")) ? .committee : .introduced
        default: return .introduced
        }
    }
}

// MARK: - Congress.gov client (REAL reps by ZIP→state)

struct CongressService {

    /// 👉 PASTE YOUR FREE CONGRESS.GOV KEY HERE (powers the Reps tab).
    static let apiKey = "Gca1gxBNKCAKZeSoxMTwumaUCCWzMQGuP8jKFSRG"
    private let base = "https://api.congress.gov/v3"

    static var isConfigured: Bool {
        !apiKey.isEmpty && apiKey != "PASTE_YOUR_CONGRESS_KEY"
    }

    func members(stateCode: String) async throws -> [Representative] {
        var comps = URLComponents(string: base + "/member/\(stateCode)")!
        comps.queryItems = [URLQueryItem(name: "currentMember", value: "true"),
                            URLQueryItem(name: "limit", value: "25"),
                            URLQueryItem(name: "format", value: "json"),
                            URLQueryItem(name: "api_key", value: Self.apiKey)]
        var req = URLRequest(url: comps.url!)
        req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1",
                     forHTTPHeaderField: "User-Agent")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, response) = try await Self.session.data(for: req)
        guard let http = response as? HTTPURLResponse else { throw APIError.network }
        guard (200...299).contains(http.statusCode) else { throw APIError.http(http.statusCode) }
        let resp: MembersResponse
        do { resp = try JSONDecoder().decode(MembersResponse.self, from: data) }
        catch { throw APIError.decoding }

        let reps = resp.members.map { m -> Representative in
            let chamber = m.terms?.item?.last?.chamber ?? ""
            let isSenate = chamber.lowercased().contains("senate")
            let baseRole = isSenate ? "U.S. Senator" : "U.S. Representative"
            let role = (!isSenate && m.district != nil)
                ? "\(baseRole) · District \(m.district!)"
                : "\(baseRole) · \(ZIPLocator.name(for: stateCode))"
            return Representative(
                name: invert(m.name), role: role, party: .from(m.partyName ?? ""),
                committees: [chamber.isEmpty ? "Member of Congress" : chamber],
                phone: "", website: "", imageURL: m.depiction?.imageUrl,
                photoSymbol: "person.crop.circle.fill")
        }
        return reps.sorted { ($0.role.contains("Senator") ? 0 : 1) < ($1.role.contains("Senator") ? 0 : 1) }
    }

    private func invert(_ s: String?) -> String {
        guard let s else { return "—" }
        let p = s.split(separator: ",", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
        return p.count == 2 ? "\(p[1]) \(p[0])" : s
    }

    private static let session: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 25; cfg.timeoutIntervalForResource = 30
        return URLSession(configuration: cfg)
    }()

    static func friendlyMessage(_ error: Error, context: String) -> String {
        if let api = error as? APIError {
            switch api {
            case .http(401), .http(403): return "Congress.gov rejected the key. Check CongressService.apiKey."
            case .http(let c): return "Congress.gov returned HTTP \(c)."
            case .server(let c, _): return "Congress.gov error \(c)."
            case .decoding: return "Congress.gov sent an unexpected response."
            case .network: return "Couldn't reach Congress.gov."
            }
        }
        if let u = error as? URLError, u.code == .timedOut { return "Congress.gov timed out." }
        return "Couldn't \(context)."
    }
}

private struct MembersResponse: Decodable { let members: [MemberItem] }
private struct MemberItem: Decodable {
    let name: String?; let partyName: String?; let district: Int?
    let depiction: Depiction?; let terms: TermsContainer?
}
private struct TermsContainer: Decodable { let item: [TermItem]? }
private struct TermItem: Decodable { let chamber: String? }
private struct Depiction: Decodable { let imageUrl: String? }

// MARK: - OpenAI (GPT) — EXPLANATION ONLY, never a fact source

struct AIService {

    /// 👉 PASTE YOUR OPENAI KEY HERE (optional — adds the AI explanations).
    static let apiKey = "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"
    static let model = "gpt-4o-mini"
    private let endpoint = URL(string: "https://api.openai.com/v1/chat/completions")!

    static var isConfigured: Bool {
        !apiKey.isEmpty && apiKey != "PASTE_YOUR_OPENAI_KEY"
    }

    func enrich(_ bill: Bill) async throws -> Bill {
        let system = """
        You are CivicAI, a nonpartisan explainer. You are given a REAL bill (its \
        real number, title and official description). Do NOT change or invent facts \
        about it — only explain the provided text. Return ONLY a JSON object.
        """
        let user = """
        Here is the real bill to explain. Use ALL of this identifying info:
        • Number: \(bill.number)
        • Title: \(bill.title)
        • Chamber / type: \(bill.summaryTag)
        • Current status: \(bill.currentStage.title)
        • Latest action: \(bill.stageDetail ?? "n/a")
        • Official description: \(bill.plainSummary)

        From that, generate the content for every section of the app. Return JSON:
        {
          "levels": {"elementary":"","middle":"","high":"","college":"","expert":""},
          "impacts": {
            "students":[{"area":"","detail":"","sentiment":"positive|neutral|concern"}],
            "families":[{"area":"","detail":"","sentiment":"positive|neutral|concern"}],
            "businesses":[{"area":"","detail":"","sentiment":"positive|neutral|concern"}]
          },
          "pros":[{"title":"","detail":""}],
          "cons":[{"title":"","detail":""}],
          "media":[{"name":"","lean":"left|center|right","headline":"","left":0.6,"center":0.3,"right":0.1}],
          "keyfacts":[{"label":"Main focus","value":""},{"label":"Who it affects","value":""},{"label":"Estimated cost","value":""},{"label":"Timeline","value":""},{"label":"Funding / source","value":""},{"label":"Bipartisan support","value":""}],
          "questions":["q1","q2","q3"],
          "answers":[{"q":"q1","a":"","citation":"\(bill.number)"}]
        }
        Rules: 2-3 impacts per group, 3 pros, 3 cons, exactly 3 media outlets
        (one left, one center, one right), 5-6 keyfacts, 3 questions each with an
        answer. Base everything ONLY on the real bill above; if a value is unknown,
        write a reasonable estimate or "Not specified". Keep each field concise.
        """
        let data = try await chat(system: system, user: user)
        let e = try JSONDecoder().decode(EnrichAI.self, from: data)
        return e.apply(to: bill)
    }

    /// Turn a real bill into a short 3-question multiple-choice quiz.
    func generateQuiz(for bill: Bill) async throws -> [QuizQuestion] {
        let system = """
        You are CivicAI, a nonpartisan civics teacher. Create a short \
        multiple-choice quiz about the provided REAL bill. Base every question \
        ONLY on the given facts — do not invent details. Return ONLY JSON.
        """
        let user = """
        Bill: \(bill.number) — \(bill.title)
        Current status: \(bill.currentStage.title)
        Official description: \(bill.plainSummary)

        Return JSON:
        {"questions":[{"prompt":"","options":["","",""],"correctIndex":0,"explanation":""}]}
        Exactly 3 questions. Each has exactly 3 options, one correct answer
        (correctIndex 0-2), and a one-sentence explanation. Vary which option is
        correct. Write for a high-school reading level.
        """
        let data = try await chat(system: system, user: user)
        let decoded = try JSONDecoder().decode(QuizAI.self, from: data)
        return decoded.questions.prefix(3).compactMap { q in
            guard q.options.count >= 2, q.correctIndex >= 0, q.correctIndex < q.options.count
            else { return nil }
            return QuizQuestion(prompt: q.prompt, options: q.options,
                                correctIndex: q.correctIndex, explanation: q.explanation)
        }
    }

    func answer(question: String, about bill: Bill) async throws -> ChatMessage {
        let system = "You are CivicAI, neutral and factual. Answer in 2-4 sentences about the provided real bill only."
        let user = "Bill: \(bill.number) — \(bill.title).\nDescription: \(bill.plainSummary)\n\nQuestion: \(question)"
        let text = try await chatText(system: system, user: user, jsonMode: false)
        return ChatMessage(isUser: false, text: text, citation: "\(bill.number) · CivicAI")
    }

    /// A one-shot connectivity test that returns a human-readable result —
    /// used by the "Test AI key" button to diagnose key/quota/network issues.
    func ping() async -> String {
        guard Self.isConfigured else {
            return "No key set — AIService.apiKey still holds the placeholder."
        }
        let keyHint = "Key starts \(Self.apiKey.prefix(7))…, length \(Self.apiKey.count)."
        do {
            let text = try await chatText(system: "Reply with exactly: OK",
                                          user: "ping", jsonMode: false)
            return "✅ Success — model replied: \"\(text)\". \(keyHint)"
        } catch {
            return "❌ \(AIService.friendlyMessage(error))\n\n\(keyHint)"
        }
    }

    private func chat(system: String, user: String) async throws -> Data {
        Data(try await chatText(system: system, user: user, jsonMode: true).utf8)
    }
    private func chatText(system: String, user: String, jsonMode: Bool) async throws -> String {
        let body = ChatRequest(model: Self.model,
                               messages: [.init(role: "system", content: system),
                                          .init(role: "user", content: user)],
                               temperature: 0.4, jsonMode: jsonMode)
        var req = URLRequest(url: endpoint)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("Bearer \(Self.apiKey)", forHTTPHeaderField: "Authorization")
        req.httpBody = try JSONEncoder().encode(body)
        let (data, response) = try await Self.session.data(for: req)
        guard let http = response as? HTTPURLResponse else { throw APIError.network }
        guard (200...299).contains(http.statusCode) else {
            // Surface OpenAI's actual error text (e.g. "exceeded your quota").
            let body = (try? JSONDecoder().decode(OpenAIErr.self, from: data))?.error?.message
                ?? String(data: data, encoding: .utf8) ?? ""
            throw APIError.server(http.statusCode, String(body.prefix(160)))
        }
        let decoded = try JSONDecoder().decode(ChatResponse.self, from: data)
        guard let content = decoded.choices.first?.message.content, !content.isEmpty else { throw APIError.decoding }
        return content
    }
    private static let session: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 60; cfg.timeoutIntervalForResource = 90
        return URLSession(configuration: cfg)
    }()
    static func friendlyMessage(_ error: Error) -> String {
        if let api = error as? APIError {
            switch api {
            case .http(401), .http(403): return "OpenAI rejected the key (check it's correct)."
            case .http(429): return "OpenAI quota/limit reached — your account likely needs billing/credits."
            case .http(let c): return "OpenAI HTTP \(c)."
            case .server(let code, let msg):
                if code == 401 { return "OpenAI key invalid (401): \(msg)" }
                if code == 429 { return "OpenAI 429 — add credits/billing. \(msg)" }
                return "OpenAI error \(code): \(msg)"
            case .decoding: return "GPT sent an unexpected response."
            case .network: return "Couldn't reach OpenAI (network)."
            }
        }
        if let u = error as? URLError {
            if u.code == .timedOut { return "OpenAI request timed out." }
            if u.code == .notConnectedToInternet { return "No internet connection." }
        }
        return "AI unavailable: \(error.localizedDescription)"
    }
}

private struct ChatRequest: Encodable {
    let model: String; let messages: [Message]; let temperature: Double; let jsonMode: Bool
    struct Message: Encodable { let role: String; let content: String }
    enum CodingKeys: String, CodingKey { case model, messages, temperature, response_format }
    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(model, forKey: .model)
        try c.encode(messages, forKey: .messages)
        try c.encode(temperature, forKey: .temperature)
        if jsonMode { try c.encode(["type": "json_object"], forKey: .response_format) }
    }
}
private struct ChatResponse: Decodable {
    let choices: [Choice]
    struct Choice: Decodable { let message: Message }
    struct Message: Decodable { let content: String }
}

private struct QuizAI: Decodable {
    struct Q: Decodable {
        let prompt: String; let options: [String]; let correctIndex: Int; let explanation: String
    }
    let questions: [Q]
}

private struct EnrichAI: Decodable {
    let levels: Levels?
    let impacts: Impacts?
    let pros: [TitleDetail]?
    let cons: [TitleDetail]?
    let media: [MediaAI]?
    let keyfacts: [Fact]?
    let questions: [String]?
    let answers: [QA]?
    struct Levels: Decodable { let elementary, middle, high, college, expert: String? }
    struct Impacts: Decodable { let students, families, businesses: [ImpactAI]? }
    struct ImpactAI: Decodable { let area, detail, sentiment: String? }
    struct TitleDetail: Decodable { let title, detail: String? }
    struct MediaAI: Decodable { let name, lean, headline: String?; let left, center, right: Double? }
    struct Fact: Decodable { let label, value: String? }
    struct QA: Decodable { let q, a, citation: String? }

    func apply(to bill: Bill) -> Bill {
        func sent(_ s: String?) -> ImpactItem.Sentiment {
            switch (s ?? "").lowercased() {
            case "positive": return .positive
            case "concern", "negative", "caution": return .concern
            default: return .neutral
            }
        }
        func lean(_ s: String?) -> MediaOutlet.Lean {
            switch (s ?? "").lowercased() {
            case "left": return .left
            case "right": return .right
            default: return .center
            }
        }
        func items(_ a: [ImpactAI]?) -> [ImpactItem] {
            (a ?? []).map { ImpactItem(area: $0.area ?? "", detail: $0.detail ?? "", sentiment: sent($0.sentiment)) }
        }
        var lv: [ReadingLevel: String] = [:]
        if let l = levels {
            if let v = l.elementary { lv[.elementary] = v }
            if let v = l.middle { lv[.middle] = v }
            if let v = l.high { lv[.high] = v }
            if let v = l.college { lv[.college] = v }
            if let v = l.expert { lv[.expert] = v }
        }
        var imp: [ImpactAudience: [ImpactItem]] = [:]
        if let s = impacts?.students, !s.isEmpty { imp[.students] = items(s) }
        if let f = impacts?.families, !f.isEmpty { imp[.families] = items(f) }
        if let b = impacts?.businesses, !b.isEmpty { imp[.businesses] = items(b) }
        let prosM = (pros ?? []).compactMap { td -> ProConItem? in
            guard let t = td.title else { return nil }
            return ProConItem(title: t, detail: td.detail ?? "")
        }
        let consM = (cons ?? []).compactMap { td -> ProConItem? in
            guard let t = td.title else { return nil }
            return ProConItem(title: t, detail: td.detail ?? "")
        }
        let outletsM = (media ?? []).map {
            MediaOutlet(name: $0.name ?? "Outlet", lean: lean($0.lean), headline: $0.headline ?? "",
                        left: $0.left ?? 0.33, center: $0.center ?? 0.34, right: $0.right ?? 0.33)
        }
        var ans: [String: ChatMessage] = [:]
        for qa in (answers ?? []) where qa.q != nil && qa.a != nil {
            ans[qa.q!] = ChatMessage(isUser: false, text: qa.a!, citation: qa.citation)
        }
        let metricsM = (keyfacts ?? []).compactMap { f -> BillMetric? in
            guard let l = f.label, !l.isEmpty else { return nil }
            return BillMetric(label: l, value: f.value ?? "Not specified")
        }
        var result = Bill(
            number: bill.number, title: bill.title, scope: bill.scope,
            sponsor: bill.sponsor, summaryTag: bill.summaryTag,
            congress: bill.congress, billType: bill.billType, billNumberRaw: bill.billNumberRaw,
            originalText: bill.originalText,
            simplified: lv.isEmpty ? nil : lv,
            plainSummary: bill.plainSummary,
            currentStage: bill.currentStage, stageDetail: bill.stageDetail,
            impacts: imp, pros: prosM, cons: consM, outlets: outletsM,
            suggestedQuestions: (questions ?? []).isEmpty ? bill.suggestedQuestions : questions!,
            answers: ans, isLive: true,
            legiscanID: bill.legiscanID, sourceURL: bill.sourceURL)
        result.metrics = metricsM
        return result
    }
}

// MARK: - App-wide view model (MVVM)

@MainActor
final class AppState: ObservableObject {

    @Published var activeBill: Bill
    @Published var comparisonBill: Bill
    @Published var recentBills: [Bill] = []
    @Published var reps: [Representative] = []
    @Published var lastDistrict: DistrictResult?

    @Published var readingLevel: ReadingLevel = .high
    @Published var isProcessing = false
    @Published var processingLabel = ""
    @Published var statusMessage: String?
    /// Exact reason the AI enrichment didn't run (shown on analysis pages).
    @Published var aiError: String?
    /// Result of the "Test AI key" button (shown in an alert).
    @Published var aiTestResult: String?

    /// Becomes true once the initial bill has been loaded + AI-enriched, so the
    /// splash screen knows when it can hand off to the dashboard.
    @Published var initialReady = false

    // Quiz-from-bill state
    @Published var billQuiz: [QuizQuestion] = []
    @Published var billQuizTitle = ""
    @Published var isGeneratingQuiz = false
    @Published var billQuizError: String?

    let isLiveConfigured = BillDatabase.shared.isAvailable   // bills.csv present?
    let repsConfigured = CongressService.isConfigured
    let aiConfigured = AIService.isConfigured

    private let congress = CongressService()
    private let ai = AIService()

    init() {
        activeBill = PreviewData.lakenRileyAct
        comparisonBill = PreviewData.bigBeautifulBill
        recentBills = PreviewData.bundledBills
    }

    /// Loads + AI-enriches the initial bill (all sections), then flags ready.
    /// Runs while the splash animates; the splash waits on `initialReady`.
    func loadInitialBill() async {
        await refreshRecentBills()
        await loadBill(number: "HR 8340")

        // Preload the default district's reps + the House member's votes/bills
        // so the Reps tab and that member's detail open instantly.
        await findReps(zip: "63367")
        if let house = reps.first(where: { !$0.isSenator }) {
            await RepActivityLoader(rep: house).loadIfNeeded()
        }
        initialReady = true
    }

    func refreshRecentBills() async {
        guard isLiveConfigured else {
            statusMessage = "Add bills.csv to the Xcode project (drag it in, check the app target) to search all 119th-Congress bills. Showing bundled samples."
            return
        }
        let bills = BillDatabase.shared.recent(limit: 18)
        if !bills.isEmpty { recentBills = bills; statusMessage = nil }
    }

    /// Search the local CSV for a typed bill number, then add the AI explanation.
    func loadBill(number raw: String) async {
        let q = raw.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return }
        guard isLiveConfigured else {
            let digits = q.filter(\.isNumber)
            if let m = PreviewData.bundledBills.first(where: { $0.number.filter(\.isNumber) == digits }) { activeBill = m }
            statusMessage = "Add bills.csv to the project to search real bills. Showing a bundled example."
            return
        }
        await runProcessing(steps: ["Searching the 119th Congress for \(q)…"])
        let found = BillDatabase.shared.find(q)
        guard let base = found else {
            statusMessage = "No bill matching “\(q)”. Try like HR1234, S5, or HJR12."
            return
        }
        activeBill = await explain(base)
    }

    /// Tapping a bill from the feed — it already has real data; just explain it.
    func select(_ bill: Bill) async {
        guard bill.isLive else { activeBill = bill; return }
        activeBill = await explain(bill)
    }

    /// Best-effort GPT enrichment — never blocks the real bill data.
    private func explain(_ bill: Bill) async -> Bill {
        guard aiConfigured else {
            aiError = "No OpenAI key set. Paste it into AIService.apiKey in PreviewData.swift."
            statusMessage = "Real bill from bills.csv. Add an OpenAI key for AI reading-levels & analysis."
            return bill
        }
        isProcessing = true
        processingLabel = "CivicAI is explaining \(bill.number)…"
        defer { isProcessing = false; processingLabel = "" }
        do {
            let enriched = try await ai.enrich(bill)
            aiError = nil
            statusMessage = "Facts: bills.csv (real). Explanations: AI — verify details."
            return enriched
        } catch {
            let reason = AIService.friendlyMessage(error)
            aiError = reason
            statusMessage = "Real bill from bills.csv. AI analysis failed: \(reason)"
            return bill
        }
    }

    func uploadPDF() async {
        await runProcessing(steps: ["Reading uploaded PDF…", "Extracting text…", "Summarizing…"])
        activeBill = PreviewData.lakenRileyAct
    }

    /// Runs the one-shot AI connectivity test (for the "Test AI key" button).
    func testAI() async {
        aiTestResult = "Testing…"
        aiTestResult = await ai.ping()
    }

    func findReps(zip: String) async {
        reps = []
        lastDistrict = nil
        let digits = zip.filter(\.isNumber)
        guard digits.count >= 5 else {
            statusMessage = "Enter a 5-digit ZIP code."; return
        }
        guard DistrictLocator.shared.isAvailable, PeopleDatabase.shared.isAvailable else {
            statusMessage = "Add zip-to-district.txt and people.csv to the Xcode target to look up your representatives."
            return
        }
        await runProcessing(steps: ["Locating your congressional district…"])
        guard let district = DistrictLocator.shared.lookup(zip: digits) else {
            statusMessage = "Couldn't find a U.S. congressional district for ZIP \(digits)."
            return
        }
        let found = PeopleDatabase.shared.representatives(for: district)
        reps = found
        lastDistrict = district
        statusMessage = found.isEmpty
            ? "Found district \(district.label) but no current members in people.csv."
            : nil

        // Pull official portraits (one Congress.gov call covers the whole state).
        if !found.isEmpty { await enrichRepImages(state: district.stateAbbr) }
    }

    /// Fetches member portraits for the current reps list and merges them in.
    private func enrichRepImages(state: String) async {
        guard CongressService.isConfigured else { return }
        let portraits = await RepAPI.statePortraits(stateAbbr: state,
                                                    apiKey: CongressService.apiKey)
        guard !portraits.isEmpty else { return }
        reps = reps.map { rep in
            var r = rep
            let candidates = portraits.filter {
                $0.lastName.lowercased() == rep.lastName.lowercased() && $0.isSenator == rep.isSenator
            }
            if let match = candidates.first(where: { $0.district == rep.districtNumber }) ?? candidates.first {
                r.imageURL = match.imageUrl
            }
            return r
        }
    }

    /// Generate a quiz for the active bill. Returns true if questions were made.
    @discardableResult
    func generateBillQuiz() async -> Bool {
        billQuizError = nil
        guard aiConfigured else {
            billQuizError = "Add an OpenAI key (AIService.apiKey) to generate a quiz from this bill."
            return false
        }
        isGeneratingQuiz = true
        defer { isGeneratingQuiz = false }
        do {
            let questions = try await ai.generateQuiz(for: activeBill)
            guard !questions.isEmpty else {
                billQuizError = "Couldn't build a quiz from this bill. Try another."
                return false
            }
            billQuiz = questions
            billQuizTitle = activeBill.number
            return true
        } catch {
            billQuizError = AIService.friendlyMessage(error)
            return false
        }
    }

    func answer(for question: String) async -> ChatMessage {
        if aiConfigured, let r = try? await ai.answer(question: question, about: activeBill) { return r }
        if let canned = activeBill.answers[question] { return canned }
        return ChatMessage(isUser: false,
                           text: "Here's the official description of \(activeBill.number): \(activeBill.plainSummary)",
                           citation: activeBill.number)
    }

    private func runProcessing(steps: [String]) async {
        statusMessage = nil
        isProcessing = true
        for step in steps { processingLabel = step; try? await Task.sleep(nanoseconds: 350_000_000) }
        isProcessing = false
        processingLabel = ""
    }
}

enum PreviewData {

    static var bundledBills: [Bill] { [lakenRileyAct, bigBeautifulBill] }

    static let quiz: [QuizQuestion] = [
        QuizQuestion(
            prompt: "The Laken Riley Act was the first bill signed into law in the 119th Congress. What does it mainly do?",
            options: ["Requires detention of certain immigrant suspects",
                      "Raises the federal minimum wage",
                      "Funds clean energy projects"],
            correctIndex: 0,
            explanation: "It requires federal detention of unauthorized immigrants charged with theft and certain other crimes."),
        QuizQuestion(
            prompt: "How many votes does a bill normally need to pass the U.S. Senate (simple majority)?",
            options: ["51 of 100", "67 of 100", "All 100"],
            correctIndex: 0,
            explanation: "A simple majority is 51 (or 50 plus the Vice President's tie-breaking vote)."),
        QuizQuestion(
            prompt: "Who signs a federal bill into law after both chambers pass it?",
            options: ["The President", "The Speaker of the House", "The Chief Justice"],
            correctIndex: 0,
            explanation: "Once the House and Senate pass identical text, the President signs it into law.")
    ]

    static let badges: [Badge] = [
        Badge(name: "First Steps", icon: "shoe.fill", earned: true),
        Badge(name: "Bill Buff", icon: "doc.text.fill", earned: true),
        Badge(name: "Vote Counter", icon: "checkmark.seal.fill", earned: true),
        Badge(name: "Committee Pro", icon: "person.3.fill", earned: false),
        Badge(name: "Civic Scholar", icon: "graduationcap.fill", earned: false),
        Badge(name: "Constitution Master", icon: "crown.fill", earned: false)
    ]

    static let comparisonRows: [ComparisonRow] = [
        ComparisonRow(metric: "Main Focus",
                      billA: "Immigration enforcement & detention",
                      billB: "Taxes, spending & border"),
        ComparisonRow(metric: "Type",
                      billA: "Standalone enforcement bill",
                      billB: "Budget reconciliation package"),
        ComparisonRow(metric: "Budget Impact",
                      billA: "Added detention/enforcement costs",
                      billB: "≈ $3–4T added to deficit / 10 yrs (CBO est.)"),
        ComparisonRow(metric: "Status",
                      billA: "Public Law 119-1 (Jan 2025)",
                      billB: "Public Law 119-21 (Jul 2025)"),
        ComparisonRow(metric: "Implementation",
                      billA: "Immediate on enactment",
                      billB: "Phased over 2025–2034")
    ]

    // MARK: Bundled Bill #1 — Laken Riley Act (H.R. 29) — real, enacted.

    static let lakenRileyAct = Bill(
        number: "H.R. 29",
        title: "Laken Riley Act",
        scope: .federal,
        sponsor: "Rep. Mike Collins (R-GA)",
        summaryTag: "Immigration",
        congress: 119, billType: "hr", billNumberRaw: "29",
        originalText: """
        A BILL To require the Secretary of Homeland Security to take into custody \
        aliens who have been charged in the United States with theft, and for other \
        purposes. … the Secretary shall issue a detainer for, and … take into custody, \
        any alien who … is charged with, is arrested for, is convicted of, or admits \
        having committed acts that constitute the essential elements of any burglary, \
        theft, larceny, or shoplifting offense.
        """,
        simplified: [
            .elementary: "This law says the government must hold certain people who are in the country without permission if the police arrest them for stealing.",
            .middle: "This law requires immigration officials to detain (hold) people who are in the U.S. illegally if they are arrested or charged with crimes like theft or burglary. It also lets states take the federal government to court if it doesn't enforce immigration rules.",
            .high: "The Laken Riley Act requires the Department of Homeland Security to detain unauthorized immigrants who are arrested for or charged with theft-related crimes, assaulting police, or crimes causing serious injury or death. It also gives state attorneys general standing to sue the federal government over certain immigration-enforcement decisions.",
            .college: "H.R. 29 amends the Immigration and Nationality Act to mandate DHS detention of removable aliens charged with burglary, theft, larceny, or shoplifting (later expanded to assault on law enforcement and offenses causing death/serious bodily injury), and confers standing on state attorneys general to seek injunctive relief against the federal government for enumerated enforcement failures.",
            .expert: "The Act amends INA §236 to impose a non-discretionary detention mandate triggered by arrest or charge (not conviction) for specified predicate offenses, and creates a private-state cause of action permitting AGs to pursue equitable relief for alleged DHS noncompliance with detention/removal obligations, raising separation-of-powers and standing questions."
        ],
        plainSummary: "Requires federal immigration officials to detain unauthorized immigrants who are arrested for or charged with theft-related crimes (and certain violent offenses), and lets states sue the federal government over immigration enforcement.",
        currentStage: .signed,
        stageDetail: "Became Public Law No. 119-1 on Jan 29, 2025.",
        impacts: [
            .students: [
                ImpactItem(area: "Campus Policy", detail: "Universities may review how they cooperate with immigration detainers.", sentiment: .neutral),
                ImpactItem(area: "International Students", detail: "No direct change to lawful student-visa holders.", sentiment: .neutral)
            ],
            .families: [
                ImpactItem(area: "Public Safety", detail: "Supporters say mandatory detention improves community safety.", sentiment: .positive),
                ImpactItem(area: "Due Process", detail: "Critics note detention can be triggered by a charge, before conviction.", sentiment: .concern)
            ],
            .businesses: [
                ImpactItem(area: "Detention Capacity", detail: "Increases demand on ICE detention facilities and budgets.", sentiment: .neutral),
                ImpactItem(area: "Labor", detail: "Industries reliant on immigrant labor may see workforce effects.", sentiment: .concern)
            ]
        ],
        pros: [
            ProConItem(title: "Public-safety rationale", detail: "Aims to detain those charged with theft and violent crimes."),
            ProConItem(title: "State enforcement role", detail: "Gives states legal tools to push for enforcement.")
        ],
        cons: [
            ProConItem(title: "Pre-conviction detention", detail: "Detention can begin on a charge, before a court rules."),
            ProConItem(title: "Cost & capacity", detail: "Expands federal detention costs and caseloads.")
        ],
        outlets: [
            MediaOutlet(name: "National Ledger", lean: .left,
                        headline: "\"Critics warn law detains people before conviction\"",
                        left: 0.65, center: 0.3, right: 0.05),
            MediaOutlet(name: "Capitol Wire", lean: .center,
                        headline: "\"Laken Riley Act signed as first law of new Congress\"",
                        left: 0.2, center: 0.6, right: 0.2),
            MediaOutlet(name: "Liberty Daily", lean: .right,
                        headline: "\"New law cracks down on criminal illegal immigration\"",
                        left: 0.05, center: 0.25, right: 0.7)
        ],
        suggestedQuestions: [
            "What crimes trigger detention?",
            "Is it already law?",
            "Can states really sue?"
        ],
        answers: [
            "What crimes trigger detention?": ChatMessage(
                isUser: false,
                text: "Being arrested for or charged with burglary, theft, larceny, or shoplifting triggers mandatory detention. The final law also covers assaulting a law-enforcement officer and crimes that cause death or serious bodily injury.",
                citation: "H.R. 29 · Section 3"),
            "Is it already law?": ChatMessage(
                isUser: false,
                text: "Yes. The Laken Riley Act became Public Law 119-1 when it was signed on January 29, 2025 — the first bill enacted in the 119th Congress.",
                citation: "H.R. 29 · Public Law 119-1"),
            "Can states really sue?": ChatMessage(
                isUser: false,
                text: "The law lets state attorneys general seek court orders against the federal government over certain immigration-enforcement decisions. How far that standing reaches is expected to be tested in court.",
                citation: "H.R. 29 · State enforcement provision")
        ],
        isLive: false
    )

    // MARK: Bundled Bill #2 — One Big Beautiful Bill Act (H.R. 1) — real, enacted.

    static let bigBeautifulBill = Bill(
        number: "H.R. 1",
        title: "One Big Beautiful Bill Act",
        scope: .federal,
        sponsor: "Rep. Jodey Arrington (R-TX)",
        summaryTag: "Taxation",
        congress: 119, billType: "hr", billNumberRaw: "1",
        originalText: """
        To provide for reconciliation pursuant to title II of H. Con. Res. 14 … \
        amendments to the Internal Revenue Code of 1986 to make permanent certain \
        individual and business tax provisions, to modify funding for border security \
        and national defense, and to adjust the statutory debt limit.
        """,
        simplified: [
            .elementary: "This is a very big money law. It keeps taxes lower, spends more on the border and the military, and changes some help programs.",
            .middle: "This is a large budget law. It keeps the 2017 tax cuts going, adds money for border security and defense, changes programs like Medicaid and food assistance, and raises the limit on how much the government can borrow.",
            .high: "The One Big Beautiful Bill Act is a budget reconciliation package. It makes many 2017 tax cuts permanent, adds new tax breaks (like temporary relief on tips and overtime), boosts border and defense spending, adds work requirements to some safety-net programs, and raises the debt ceiling.",
            .college: "H.R. 1 is an omnibus reconciliation measure extending and expanding TCJA-era individual and business tax provisions, appropriating additional border-security and defense funds, restructuring Medicaid and SNAP eligibility (including work requirements), and raising the statutory debt limit; CBO projected a multi-trillion-dollar deficit increase over the budget window.",
            .expert: "The reconciliation vehicle permanently extends select TCJA provisions, introduces temporary above-the-line exclusions (tips/overtime), reallocates discretionary and mandatory outlays toward border and defense, imposes new mandatory-program eligibility conditions, and lifts the debt ceiling — with distributional and dynamic-scoring effects debated across CBO, JCT, and outside modelers."
        ],
        plainSummary: "A sweeping budget reconciliation law that makes many 2017 tax cuts permanent, adds new tax breaks, increases border and defense spending, changes Medicaid and food-assistance rules, and raises the debt limit.",
        currentStage: .signed,
        stageDetail: "Became Public Law No. 119-21 on Jul 4, 2025.",
        impacts: [
            .students: [
                ImpactItem(area: "Student Aid", detail: "Adjusts some education and loan provisions within the package.", sentiment: .neutral),
                ImpactItem(area: "Job Market", detail: "Lower business taxes are argued to support hiring.", sentiment: .positive)
            ],
            .families: [
                ImpactItem(area: "Taxes", detail: "Keeps lower individual rates; adds temporary tip/overtime relief.", sentiment: .positive),
                ImpactItem(area: "Healthcare", detail: "New Medicaid work requirements may affect some recipients.", sentiment: .concern),
                ImpactItem(area: "Food Assistance", detail: "Tightens SNAP eligibility for some households.", sentiment: .concern)
            ],
            .businesses: [
                ImpactItem(area: "Business Taxes", detail: "Makes several business tax breaks permanent.", sentiment: .positive),
                ImpactItem(area: "Deficit", detail: "CBO estimates a large increase in federal borrowing.", sentiment: .concern)
            ]
        ],
        pros: [
            ProConItem(title: "Tax certainty", detail: "Locks in lower rates many households and firms were relying on."),
            ProConItem(title: "Security funding", detail: "Adds resources for border and national defense.")
        ],
        cons: [
            ProConItem(title: "Deficit impact", detail: "Projected to add trillions to the national debt over a decade."),
            ProConItem(title: "Safety-net cuts", detail: "New work requirements could reduce Medicaid/SNAP coverage.")
        ],
        outlets: [
            MediaOutlet(name: "National Ledger", lean: .left,
                        headline: "\"Sweeping law cuts safety-net programs to fund tax breaks\"",
                        left: 0.7, center: 0.25, right: 0.05),
            MediaOutlet(name: "Capitol Wire", lean: .center,
                        headline: "\"Trump signs major tax-and-spending reconciliation bill\"",
                        left: 0.2, center: 0.6, right: 0.2),
            MediaOutlet(name: "Liberty Daily", lean: .right,
                        headline: "\"Historic tax relief and border funding become law\"",
                        left: 0.05, center: 0.25, right: 0.7)
        ],
        suggestedQuestions: [
            "How much does it add to the debt?",
            "What changes for my taxes?",
            "Is it law yet?"
        ],
        answers: [
            "How much does it add to the debt?": ChatMessage(
                isUser: false,
                text: "Independent estimates from the Congressional Budget Office projected the package would add roughly $3–4 trillion to federal deficits over 10 years, though estimates vary with assumptions about growth.",
                citation: "H.R. 1 · CBO score"),
            "What changes for my taxes?": ChatMessage(
                isUser: false,
                text: "It keeps the lower individual income-tax rates from 2017 and adds temporary breaks such as relief on tips and overtime pay. Exact effects depend on your income and situation.",
                citation: "H.R. 1 · Title I, Tax provisions"),
            "Is it law yet?": ChatMessage(
                isUser: false,
                text: "Yes — it became Public Law 119-21 when it was signed on July 4, 2025.",
                citation: "H.R. 1 · Public Law 119-21")
        ],
        isLive: false
    )
}
