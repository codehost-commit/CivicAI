//
//  Models.swift
//  CivicAI
//
//  Domain models used across the app, plus the ZIP→state locator used by
//  the Representative Finder. These are plain value types; the live API
//  decoding lives in PreviewData.swift (AIService).
//

import SwiftUI

// MARK: - Reading Level (Explain Like I'm 15)

enum ReadingLevel: Int, CaseIterable, Identifiable {
    case elementary, middle, high, college, expert
    var id: Int { rawValue }

    var label: String {
        switch self {
        case .elementary: return "Elementary"
        case .middle:     return "Middle"
        case .high:       return "High School"
        case .college:    return "College"
        case .expert:     return "Expert"
        }
    }
    var shortLabel: String {
        switch self {
        case .elementary: return "ES"
        case .middle:     return "MS"
        case .high:       return "HS"
        case .college:    return "College"
        case .expert:     return "Expert"
        }
    }
    var icon: String {
        switch self {
        case .elementary: return "figure.child"
        case .middle:     return "backpack"
        case .high:       return "graduationcap"
        case .college:    return "books.vertical"
        case .expert:     return "brain.head.profile"
        }
    }
}

// MARK: - Scope

enum BillScope: String, CaseIterable, Identifiable {
    case federal = "Federal"
    case state = "State"
    var id: String { rawValue }
}

// MARK: - Bill Tracker Stages

enum BillStage: Int, CaseIterable, Identifiable {
    case introduced, committee, houseVote, senateVote, signed
    var id: Int { rawValue }

    var title: String {
        switch self {
        case .introduced: return "Introduced"
        case .committee:  return "Committee Review"
        case .houseVote:  return "House Vote"
        case .senateVote: return "Senate Vote"
        case .signed:     return "Signed into Law"
        }
    }
    var icon: String {
        switch self {
        case .introduced: return "doc.badge.plus"
        case .committee:  return "person.3.sequence"
        case .houseVote:  return "building.columns"
        case .senateVote: return "checkmark.seal"
        case .signed:     return "signature"
        }
    }
}

// MARK: - Impact Analyzer

enum ImpactAudience: String, CaseIterable, Identifiable {
    case students = "Students"
    case families = "Families"
    case businesses = "Businesses"
    var id: String { rawValue }

    var icon: String {
        switch self {
        case .students:   return "graduationcap.fill"
        case .families:   return "house.fill"
        case .businesses: return "briefcase.fill"
        }
    }
}

struct ImpactItem: Identifiable {
    let id = UUID()
    let area: String
    let detail: String
    let sentiment: Sentiment

    enum Sentiment {
        case positive, neutral, concern
        var color: Color {
            switch self {
            case .positive: return CivicColor.positive
            case .neutral:  return CivicColor.textSecondary
            case .concern:  return CivicColor.caution
            }
        }
        var icon: String {
            switch self {
            case .positive: return "arrow.up.circle.fill"
            case .neutral:  return "minus.circle.fill"
            case .concern:  return "exclamationmark.circle.fill"
            }
        }
    }
}

// MARK: - Pros & Cons

struct ProConItem: Identifiable {
    let id = UUID()
    let title: String
    let detail: String
}

// MARK: - Media Bias

struct MediaOutlet: Identifiable {
    let id = UUID()
    let name: String
    let lean: Lean
    let headline: String
    let left: Double
    let center: Double
    let right: Double

    enum Lean: String {
        case left = "Left"
        case center = "Center"
        case right = "Right"
        var color: Color {
            switch self {
            case .left:   return CivicColor.partyBlue
            case .center: return CivicColor.textSecondary
            case .right:  return CivicColor.partyRed
            }
        }
    }
}

// MARK: - Representatives

struct Representative: Identifiable {
    let id = UUID()
    let name: String
    let role: String
    let party: Party
    let committees: [String]
    let phone: String
    let website: String
    var imageURL: String?        // live portrait from Congress.gov, if any
    let photoSymbol: String      // SF Symbol fallback

    // Detail-screen context (populated by the people.csv lookup; defaults keep
    // older call sites compiling unchanged).
    var stateAbbr: String = ""
    var districtNumber: Int? = nil   // nil for senators / at-large
    var lastName: String = ""
    var isSenator: Bool = false
    var districtLabel: String = ""    // e.g. "NY-12" or "New York"

    enum Party: String {
        case democrat = "Democratic"
        case republican = "Republican"
        case independent = "Independent"

        var color: Color {
            switch self {
            case .democrat:    return CivicColor.partyBlue
            case .republican:  return CivicColor.partyRed
            case .independent: return CivicColor.gold
            }
        }
        var abbrev: String {
            switch self {
            case .democrat: return "D"
            case .republican: return "R"
            case .independent: return "I"
            }
        }
        /// Map an API partyName string to our enum.
        static func from(_ apiName: String) -> Party {
            let n = apiName.lowercased()
            if n.contains("republican") { return .republican }
            if n.contains("democrat")   { return .democrat }
            return .independent
        }
    }
}

// MARK: - Q&A Chat

struct ChatMessage: Identifiable, Equatable {
    let id = UUID()
    let isUser: Bool
    let text: String
    var citation: String? = nil
    static func == (l: ChatMessage, r: ChatMessage) -> Bool { l.id == r.id }
}

// MARK: - Policy Comparison

struct ComparisonRow: Identifiable {
    let id = UUID()
    let metric: String
    let billA: String
    let billB: String
}

/// A single AI-generated "key fact" about a bill (label → value), shown on
/// the Compare / At-a-Glance screen.
struct BillMetric: Identifiable {
    let id = UUID()
    let label: String
    let value: String
}

// MARK: - Civic Learning

struct QuizQuestion: Identifiable {
    let id = UUID()
    let prompt: String
    let options: [String]
    let correctIndex: Int
    let explanation: String
}

struct Badge: Identifiable {
    let id = UUID()
    let name: String
    let icon: String
    let earned: Bool
}

// MARK: - The Bill (top-level domain object)

struct Bill: Identifiable {
    let id = UUID()
    let number: String                  // "H.R. 1" (display)
    let title: String
    let scope: BillScope
    let sponsor: String
    let summaryTag: String              // policy area, e.g. "Immigration"

    // API identifiers (for live fetch + congress.gov deep link).
    let congress: Int
    let billType: String                // "hr", "s", etc. (lowercase)
    let billNumberRaw: String           // "1"

    let originalText: String            // legal-text excerpt (the "before")
    /// Per-level plain English (bundled bills). If nil, `plainSummary` is used.
    let simplified: [ReadingLevel: String]?
    /// The real CRS / written plain-English summary (the "after").
    let plainSummary: String

    let currentStage: BillStage
    let stageDetail: String?            // latest action text from the API

    // Analytical sections. Empty for live-fetched bills (these require an
    // AI analysis pass — see README), populated for bundled demo bills.
    let impacts: [ImpactAudience: [ImpactItem]]
    let pros: [ProConItem]
    let cons: [ProConItem]
    let outlets: [MediaOutlet]
    let suggestedQuestions: [String]
    let answers: [String: ChatMessage]

    /// True when this bill came from a live API (sparse analytical data).
    let isLive: Bool

    /// LegiScan's internal bill_id (when sourced from LegiScan), used to
    /// fetch full detail. nil for bundled bills. Declared last with a default
    /// so existing initializers keep working unchanged.
    var legiscanID: Int? = nil
    /// Direct link to the bill's official page (LegiScan/state), if known.
    var sourceURL: String? = nil
    /// AI-generated "at a glance" key facts (Compare screen). Empty until enriched.
    var metrics: [BillMetric] = []

    /// Deep link to the bill on Congress.gov.
    var congressURL: URL? {
        let typeSlug: String
        switch billType.lowercased() {
        case "hr":      typeSlug = "house-bill"
        case "s":       typeSlug = "senate-bill"
        case "hjres":   typeSlug = "house-joint-resolution"
        case "sjres":   typeSlug = "senate-joint-resolution"
        case "hconres": typeSlug = "house-concurrent-resolution"
        case "sconres": typeSlug = "senate-concurrent-resolution"
        case "hres":    typeSlug = "house-resolution"
        case "sres":    typeSlug = "senate-resolution"
        default:        typeSlug = "house-bill"
        }
        return URL(string: "https://www.congress.gov/bill/\(congress)th-congress/\(typeSlug)/\(billNumberRaw)")
    }

    /// The best external link for "read the full bill": the source page from
    /// LegiScan/state when available, otherwise the Congress.gov deep link.
    var detailURL: URL? {
        if let s = sourceURL, let u = URL(string: s) { return u }
        return congressURL
    }

    func simplifiedText(for level: ReadingLevel) -> String {
        simplified?[level] ?? plainSummary
    }
    var hasAnalysis: Bool { !pros.isEmpty || !impacts.isEmpty }
}

// MARK: - ZIP → State Locator

/// Maps a 5-digit ZIP code to its 2-letter state code using the standard
/// 3-digit ZIP prefix ranges. Senators are assigned by state, so this gives
/// an accurate lookup for the Representative Finder.
enum ZIPLocator {

    /// (lowPrefix, highPrefix, stateCode) — inclusive 3-digit prefix ranges.
    private static let ranges: [(Int, Int, String)] = [
        (6, 9, "PR"), (10, 27, "MA"), (28, 29, "RI"), (30, 38, "NH"),
        (39, 49, "ME"), (50, 59, "VT"), (60, 69, "CT"), (70, 89, "NJ"),
        (100, 149, "NY"), (150, 196, "PA"), (197, 199, "DE"), (200, 205, "DC"),
        (206, 219, "MD"), (220, 246, "VA"), (247, 268, "WV"), (270, 289, "NC"),
        (290, 299, "SC"), (300, 319, "GA"), (320, 349, "FL"), (350, 369, "AL"),
        (370, 385, "TN"), (386, 397, "MS"), (398, 399, "GA"), (400, 427, "KY"),
        (430, 459, "OH"), (460, 479, "IN"), (480, 499, "MI"), (500, 528, "IA"),
        (530, 549, "WI"), (550, 567, "MN"), (570, 577, "SD"), (580, 588, "ND"),
        (590, 599, "MT"), (600, 629, "IL"), (630, 658, "MO"), (660, 679, "KS"),
        (680, 693, "NE"), (700, 714, "LA"), (716, 729, "AR"), (730, 749, "OK"),
        (750, 799, "TX"), (800, 816, "CO"), (820, 831, "WY"), (832, 838, "ID"),
        (840, 847, "UT"), (850, 865, "AZ"), (870, 884, "NM"), (889, 898, "NV"),
        (900, 961, "CA"), (967, 968, "HI"), (970, 979, "OR"), (980, 994, "WA"),
        (995, 999, "AK")
    ]

    /// Returns the 2-letter state code for a ZIP, or nil if unrecognized.
    static func state(for zip: String) -> String? {
        let digits = zip.filter(\.isNumber)
        guard digits.count >= 3, let prefix = Int(digits.prefix(3)) else { return nil }
        return ranges.first { prefix >= $0.0 && prefix <= $0.1 }?.2
    }

    static let stateNames: [String: String] = [
        "AL":"Alabama","AK":"Alaska","AZ":"Arizona","AR":"Arkansas","CA":"California",
        "CO":"Colorado","CT":"Connecticut","DE":"Delaware","DC":"District of Columbia",
        "FL":"Florida","GA":"Georgia","HI":"Hawaii","ID":"Idaho","IL":"Illinois",
        "IN":"Indiana","IA":"Iowa","KS":"Kansas","KY":"Kentucky","LA":"Louisiana",
        "ME":"Maine","MD":"Maryland","MA":"Massachusetts","MI":"Michigan","MN":"Minnesota",
        "MS":"Mississippi","MO":"Missouri","MT":"Montana","NE":"Nebraska","NV":"Nevada",
        "NH":"New Hampshire","NJ":"New Jersey","NM":"New Mexico","NY":"New York",
        "NC":"North Carolina","ND":"North Dakota","OH":"Ohio","OK":"Oklahoma","OR":"Oregon",
        "PA":"Pennsylvania","PR":"Puerto Rico","RI":"Rhode Island","SC":"South Carolina",
        "SD":"South Dakota","TN":"Tennessee","TX":"Texas","UT":"Utah","VT":"Vermont",
        "VA":"Virginia","WA":"Washington","WV":"West Virginia","WI":"Wisconsin","WY":"Wyoming"
    ]

    static func name(for code: String) -> String { stateNames[code] ?? code }
}
