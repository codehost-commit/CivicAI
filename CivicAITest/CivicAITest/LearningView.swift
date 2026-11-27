//
//  LearningView.swift
//  CivicAI
//
//  FEATURE 10: Civic Learning Mode (Gamified).
//
//  A full learning hub:
//   • Multiple themed QUIZ SETS the user can choose from (each its own topic
//     + difficulty), instead of one fixed quiz.
//   • A persistent PROGRESS system (XP, levels/ranks, streaks, accuracy,
//     best score per set) saved across launches via UserDefaults.
//   • EARNABLE BADGES with real unlock criteria, descriptions, and the perk
//     they grant — they light up the moment you actually meet the condition,
//     and newly-earned ones are celebrated on the results screen.
//
//  Everything the Learn tab needs is defined in this file so it stays
//  self-contained and easy to reason about.
//

import SwiftUI
import Combine

// MARK: - Content Models

/// One themed collection of questions the user can pick from the hub.
struct QuizSet: Identifiable {
    let id: String
    let title: String
    let blurb: String
    let icon: String
    let difficulty: Difficulty
    let questions: [QuizQuestion]

    var count: Int { questions.count }

    enum Difficulty: String {
        case beginner = "Beginner"
        case intermediate = "Intermediate"
        case advanced = "Advanced"

        var color: Color {
            switch self {
            case .beginner:     return CivicColor.positive
            case .intermediate: return CivicColor.gold
            case .advanced:     return CivicColor.caution
            }
        }
    }
}

/// A question whose options have been shuffled for display, so the correct
/// answer isn't always in the same position. `correctIndex` points at the
/// right option *after* shuffling.
struct PresentedQuestion: Identifiable {
    let id = UUID()
    let prompt: String
    let options: [String]
    let correctIndex: Int
    let explanation: String

    /// Build a shuffled presentation from an authored question.
    init(_ q: QuizQuestion) {
        let correctText = q.options[q.correctIndex]
        let shuffled = q.options.shuffled()
        prompt = q.prompt
        options = shuffled
        correctIndex = shuffled.firstIndex(of: correctText) ?? 0
        explanation = q.explanation
    }
}

/// A badge with a real, checkable unlock condition and the perk it grants.
struct LearnBadge: Identifiable {
    let id: String
    let name: String
    let icon: String
    let blurb: String          // what it celebrates
    let perk: String           // the benefit / reason it matters
    let requirement: String    // human-readable unlock condition
    let isEarned: (LearnStats) -> Bool

    /// 0...1 progress toward earning (for the locked state).
    let progress: (LearnStats) -> Double
}

/// An immutable snapshot of the player's stats, used to evaluate badges.
struct LearnStats {
    var xp: Int
    var totalAnswered: Int
    var totalCorrect: Int
    var bestStreak: Int
    var completedSetIDs: Set<String>
    var perfectSetIDs: Set<String>
    var totalSets: Int

    var setsCompleted: Int { completedSetIDs.count }
    var perfectSets: Int { perfectSetIDs.count }
    var accuracy: Double {
        totalAnswered == 0 ? 0 : Double(totalCorrect) / Double(totalAnswered)
    }
}

// MARK: - Ranks

/// A rank tier unlocked by reaching a level. The "perk" is the title itself —
/// a visible mark of civic know-how.
struct Rank {
    let minLevel: Int
    let title: String
    let icon: String

    static let ladder: [Rank] = [
        Rank(minLevel: 0,  title: "New Citizen",       icon: "leaf.fill"),
        Rank(minLevel: 1,  title: "Informed Citizen",  icon: "book.fill"),
        Rank(minLevel: 2,  title: "Active Voter",      icon: "checkmark.circle.fill"),
        Rank(minLevel: 4,  title: "Delegate",          icon: "person.2.fill"),
        Rank(minLevel: 6,  title: "Legislator",        icon: "building.columns.fill"),
        Rank(minLevel: 9,  title: "Senator",           icon: "star.fill"),
        Rank(minLevel: 13, title: "Statesperson",      icon: "crown.fill")
    ]

    static func forLevel(_ level: Int) -> Rank {
        ladder.last { level >= $0.minLevel } ?? ladder[0]
    }
    static func next(after level: Int) -> Rank? {
        ladder.first { $0.minLevel > level }
    }
}

// MARK: - Persistent Progress Store

/// Persists learning progress across launches via UserDefaults. Kept simple
/// and observable so the UI updates the instant stats change.
final class LearnStore: ObservableObject {

    /// Shared instance so bill quizzes and the Learn tab update the same XP.
    static let shared = LearnStore()

    private let d = UserDefaults.standard
    static let xpPerLevel = 100

    @Published var xp: Int                  { didSet { d.set(xp, forKey: K.xp) } }
    @Published var totalAnswered: Int       { didSet { d.set(totalAnswered, forKey: K.answered) } }
    @Published var totalCorrect: Int        { didSet { d.set(totalCorrect, forKey: K.correct) } }
    @Published var bestStreak: Int          { didSet { d.set(bestStreak, forKey: K.streak) } }
    @Published var completedSetIDs: Set<String> { didSet { d.set(Array(completedSetIDs), forKey: K.completed) } }
    @Published var perfectSetIDs: Set<String>   { didSet { d.set(Array(perfectSetIDs), forKey: K.perfect) } }
    /// Best number-correct achieved per set id.
    @Published var bestScores: [String: Int]    { didSet { d.set(bestScores, forKey: K.best) } }

    private enum K {
        static let xp = "learn.xp"
        static let answered = "learn.answered"
        static let correct = "learn.correct"
        static let streak = "learn.bestStreak"
        static let completed = "learn.completedSets"
        static let perfect = "learn.perfectSets"
        static let best = "learn.bestScores"
    }

    init() {
        xp = d.integer(forKey: K.xp)
        totalAnswered = d.integer(forKey: K.answered)
        totalCorrect = d.integer(forKey: K.correct)
        bestStreak = d.integer(forKey: K.streak)
        completedSetIDs = Set(d.stringArray(forKey: K.completed) ?? [])
        perfectSetIDs = Set(d.stringArray(forKey: K.perfect) ?? [])
        bestScores = (d.dictionary(forKey: K.best) as? [String: Int]) ?? [:]
    }

    // Derived

    var level: Int { xp / Self.xpPerLevel }
    var xpIntoLevel: Int { xp % Self.xpPerLevel }
    var rank: Rank { Rank.forLevel(level) }
    var nextRank: Rank? { Rank.next(after: level) }

    func stats(totalSets: Int) -> LearnStats {
        LearnStats(xp: xp, totalAnswered: totalAnswered, totalCorrect: totalCorrect,
                   bestStreak: bestStreak, completedSetIDs: completedSetIDs,
                   perfectSetIDs: perfectSetIDs, totalSets: totalSets)
    }

    func best(for setID: String) -> Int { bestScores[setID] ?? 0 }

    /// Apply the outcome of one completed set. Returns the XP earned.
    @discardableResult
    func record(set: QuizSet, correct: Int, longestStreak: Int) -> Int {
        let perfect = correct == set.count
        let earned = correct * 10 + (perfect ? 25 : 0)   // 10 XP / right answer, perfect bonus

        xp += earned
        totalAnswered += set.count
        totalCorrect += correct
        bestStreak = max(bestStreak, longestStreak)
        completedSetIDs.insert(set.id)
        if perfect { perfectSetIDs.insert(set.id) }
        bestScores[set.id] = max(best(for: set.id), correct)
        return earned
    }

    /// Record a quiz that isn't one of the built-in sets (e.g. an AI-generated
    /// bill quiz). Awards XP and counts toward stats/streak/perfect badges, but
    /// does NOT touch completedSetIDs (so the "Sets X/6" total stays accurate).
    @discardableResult
    func recordExternalQuiz(id: String, total: Int, correct: Int, longestStreak: Int) -> Int {
        guard total > 0 else { return 0 }
        let perfect = correct == total
        let earned = correct * 10 + (perfect ? 25 : 0)
        xp += earned
        totalAnswered += total
        totalCorrect += correct
        bestStreak = max(bestStreak, longestStreak)
        if perfect { perfectSetIDs.insert(id) }
        return earned
    }

    func resetAll() {
        xp = 0; totalAnswered = 0; totalCorrect = 0; bestStreak = 0
        completedSetIDs = []; perfectSetIDs = []; bestScores = [:]
    }
}

// MARK: - The Content (sets + badges)

enum LearnContent {

    static let sets: [QuizSet] = [
        QuizSet(
            id: "branches",
            title: "The Three Branches",
            blurb: "How power is split across government.",
            icon: "building.columns.fill",
            difficulty: .beginner,
            questions: [
                QuizQuestion(prompt: "How many branches does the U.S. federal government have?",
                             options: ["Three", "Two", "Four"], correctIndex: 0,
                             explanation: "Three: legislative (makes laws), executive (carries them out), and judicial (interprets them)."),
                QuizQuestion(prompt: "Which branch interprets the laws and the Constitution?",
                             options: ["Judicial", "Legislative", "Executive"], correctIndex: 0,
                             explanation: "The judicial branch — the courts, topped by the Supreme Court — interprets the law."),
                QuizQuestion(prompt: "Congress is part of which branch?",
                             options: ["Legislative", "Executive", "Judicial"], correctIndex: 0,
                             explanation: "Congress (the House and Senate) is the legislative branch — it writes and passes laws."),
                QuizQuestion(prompt: "Who leads the executive branch?",
                             options: ["The President", "The Chief Justice", "The Speaker"], correctIndex: 0,
                             explanation: "The President heads the executive branch and is responsible for enforcing federal law."),
                QuizQuestion(prompt: "The system that stops any one branch from gaining too much power is called…",
                             options: ["Checks and balances", "Due process", "Filibuster"], correctIndex: 0,
                             explanation: "Checks and balances let each branch limit the others — e.g. the President can veto, courts can strike down laws.")
            ]),

        QuizSet(
            id: "bill",
            title: "How a Bill Becomes Law",
            blurb: "Trace a bill from idea to signature.",
            icon: "doc.text.fill",
            difficulty: .beginner,
            questions: [
                QuizQuestion(prompt: "Where does a federal bill usually start?",
                             options: ["A member of Congress introduces it", "The President writes it", "The Supreme Court files it"], correctIndex: 0,
                             explanation: "Almost all bills begin when a Representative or Senator introduces them in their chamber."),
                QuizQuestion(prompt: "After introduction, where is a bill usually studied first?",
                             options: ["A committee", "The White House", "The press room"], correctIndex: 0,
                             explanation: "Bills go to committees, where members hold hearings, debate, and amend the text."),
                QuizQuestion(prompt: "To reach the President's desk, a bill must pass…",
                             options: ["Both the House and the Senate", "Only the House", "Only the Senate"], correctIndex: 0,
                             explanation: "Both chambers must pass identical text before it can become law."),
                QuizQuestion(prompt: "What can the President do to reject a bill?",
                             options: ["Veto it", "Filibuster it", "Impeach it"], correctIndex: 0,
                             explanation: "A veto sends the bill back to Congress unsigned."),
                QuizQuestion(prompt: "Congress can override a veto with what vote?",
                             options: ["Two-thirds of both chambers", "A simple majority", "A unanimous vote"], correctIndex: 0,
                             explanation: "A two-thirds vote in BOTH the House and Senate overrides a presidential veto."),
                QuizQuestion(prompt: "A Senate ‘filibuster’ is…",
                             options: ["A tactic to delay or block a vote", "A kind of committee", "A budget document"], correctIndex: 0,
                             explanation: "A filibuster extends debate to stall a vote; ending one normally needs 60 votes (cloture).")
            ]),

        QuizSet(
            id: "constitution",
            title: "The Constitution & Your Rights",
            blurb: "The founding rules and the Bill of Rights.",
            icon: "scroll.fill",
            difficulty: .intermediate,
            questions: [
                QuizQuestion(prompt: "The first ten amendments are known as…",
                             options: ["The Bill of Rights", "The Articles", "The Federalist Papers"], correctIndex: 0,
                             explanation: "The Bill of Rights (1791) lists core protections like free speech and a fair trial."),
                QuizQuestion(prompt: "Which amendment protects freedom of speech, religion, and the press?",
                             options: ["The First", "The Second", "The Fifth"], correctIndex: 0,
                             explanation: "The First Amendment protects speech, religion, press, assembly, and petition."),
                QuizQuestion(prompt: "How many amendments does the Constitution have today?",
                             options: ["27", "10", "50"], correctIndex: 0,
                             explanation: "There are 27 ratified amendments — the most recent in 1992."),
                QuizQuestion(prompt: "The Constitution opens with which words?",
                             options: ["“We the People”", "“Four score and seven”", "“When in the Course”"], correctIndex: 0,
                             explanation: "The Preamble begins “We the People of the United States…”."),
                QuizQuestion(prompt: "Amending the Constitution requires ratification by…",
                             options: ["Three-fourths of the states", "The President", "The Supreme Court"], correctIndex: 0,
                             explanation: "An amendment needs a two-thirds proposal in Congress and ratification by three-fourths (38) of the states.")
            ]),

        QuizSet(
            id: "congress",
            title: "Congress 101",
            blurb: "Chambers, seats, and terms.",
            icon: "person.3.fill",
            difficulty: .intermediate,
            questions: [
                QuizQuestion(prompt: "Congress is made up of which two chambers?",
                             options: ["The House and the Senate", "The House and the Cabinet", "The Senate and the Court"], correctIndex: 0,
                             explanation: "Congress is bicameral: the House of Representatives and the Senate."),
                QuizQuestion(prompt: "How many U.S. Senators are there in total?",
                             options: ["100", "435", "50"], correctIndex: 0,
                             explanation: "Two Senators per state × 50 states = 100."),
                QuizQuestion(prompt: "How many voting members are in the House of Representatives?",
                             options: ["435", "100", "538"], correctIndex: 0,
                             explanation: "The House has 435 voting seats, divided among states by population."),
                QuizQuestion(prompt: "How long is a U.S. Senator's term?",
                             options: ["6 years", "2 years", "4 years"], correctIndex: 0,
                             explanation: "Senators serve six-year terms, with about a third up for election every two years."),
                QuizQuestion(prompt: "How long is a House member's term?",
                             options: ["2 years", "6 years", "4 years"], correctIndex: 0,
                             explanation: "The entire House is up for election every two years."),
                QuizQuestion(prompt: "How is the number of House seats per state decided?",
                             options: ["By population", "Equally for every state", "By land area"], correctIndex: 0,
                             explanation: "Seats are apportioned by population, recounted every 10 years in the census.")
            ]),

        QuizSet(
            id: "elections",
            title: "Elections & Voting",
            blurb: "How Americans choose their leaders.",
            icon: "checkmark.seal.fill",
            difficulty: .intermediate,
            questions: [
                QuizQuestion(prompt: "How often are U.S. presidential elections held?",
                             options: ["Every 4 years", "Every 2 years", "Every 6 years"], correctIndex: 0,
                             explanation: "Presidential elections happen every four years."),
                QuizQuestion(prompt: "The body that formally elects the President is the…",
                             options: ["Electoral College", "Senate", "Supreme Court"], correctIndex: 0,
                             explanation: "Voters choose electors; the Electoral College then formally elects the President."),
                QuizQuestion(prompt: "How many electoral votes are needed to win the presidency?",
                             options: ["270", "218", "100"], correctIndex: 0,
                             explanation: "A majority of the 538 electoral votes — that's 270."),
                QuizQuestion(prompt: "What is the minimum age to vote in U.S. federal elections?",
                             options: ["18", "21", "16"], correctIndex: 0,
                             explanation: "The 26th Amendment (1971) set the national voting age at 18."),
                QuizQuestion(prompt: "‘Midterm’ elections take place…",
                             options: ["Halfway through a president's term", "Only in presidential years", "Every six years"], correctIndex: 0,
                             explanation: "Midterms fall two years into a presidential term and decide many congressional seats."),
                QuizQuestion(prompt: "Which amendment secured women's right to vote?",
                             options: ["The 19th", "The 15th", "The 13th"], correctIndex: 0,
                             explanation: "The 19th Amendment (1920) prohibited denying the vote based on sex.")
            ]),

        QuizSet(
            id: "landmark",
            title: "Landmark & Current Law",
            blurb: "Real bills and how modern lawmaking works.",
            icon: "flag.fill",
            difficulty: .advanced,
            questions: [
                QuizQuestion(prompt: "The Laken Riley Act (2025) mainly does what?",
                             options: ["Requires detention of certain immigrant suspects", "Raises the federal minimum wage", "Funds clean-energy projects"], correctIndex: 0,
                             explanation: "It requires federal detention of unauthorized immigrants charged with theft and certain other crimes."),
                QuizQuestion(prompt: "Why was the Laken Riley Act historically notable?",
                             options: ["It was the first bill signed into law in the 119th Congress", "It amended the Constitution", "It was a Supreme Court ruling"], correctIndex: 0,
                             explanation: "It became Public Law 119-1 — the first enacted law of the 119th Congress."),
                QuizQuestion(prompt: "A ‘budget reconciliation’ bill is special because, in the Senate, it…",
                             options: ["Can't be filibustered, so it passes by simple majority", "Needs 67 votes", "Skips the House entirely"], correctIndex: 0,
                             explanation: "Reconciliation bills are shielded from the filibuster, so 51 votes can pass them."),
                QuizQuestion(prompt: "The label ‘Public Law 119-1’ means…",
                             options: ["The 1st law enacted by the 119th Congress", "A law with 119 sections", "A law passed in 2019"], correctIndex: 0,
                             explanation: "The first number is the Congress; the second is the order it was enacted."),
                QuizQuestion(prompt: "What does the Congressional Budget Office (CBO) do?",
                             options: ["Gives nonpartisan cost estimates of legislation", "Writes the bills", "Runs federal elections"], correctIndex: 0,
                             explanation: "The CBO scores the budgetary impact of proposed laws for Congress."),
                QuizQuestion(prompt: "Whose signature gives a passed bill final force as law?",
                             options: ["The President's", "The Chief Justice's", "The Speaker's"], correctIndex: 0,
                             explanation: "After both chambers pass identical text, the President signs it into law.")
            ])
    ]

    static var totalQuestions: Int { sets.reduce(0) { $0 + $1.count } }

    static let badges: [LearnBadge] = [
        LearnBadge(id: "firststeps", name: "First Steps", icon: "shoe.fill",
                   blurb: "Finished your very first quiz set.",
                   perk: "Unlocks your progress profile and rank tracking.",
                   requirement: "Complete any 1 set",
                   isEarned: { $0.setsCompleted >= 1 },
                   progress: { min(1, Double($0.setsCompleted)) }),

        LearnBadge(id: "perfect", name: "Flawless", icon: "checkmark.seal.fill",
                   blurb: "Aced a whole set with no mistakes.",
                   perk: "+25 bonus XP every time you score 100%.",
                   requirement: "Score 100% on any set",
                   isEarned: { $0.perfectSets >= 1 },
                   progress: { min(1, Double($0.perfectSets)) }),

        LearnBadge(id: "onfire", name: "On Fire", icon: "flame.fill",
                   blurb: "Strung together 5 correct answers in a row.",
                   perk: "Proof you can keep a streak under pressure.",
                   requirement: "Reach a 5-answer streak",
                   isEarned: { $0.bestStreak >= 5 },
                   progress: { min(1, Double($0.bestStreak) / 5) }),

        LearnBadge(id: "constitution", name: "Constitution Scholar", icon: "scroll.fill",
                   blurb: "Mastered the founding rules and rights.",
                   perk: "Bragging rights on the Bill of Rights.",
                   requirement: "Complete the Constitution set",
                   isEarned: { $0.completedSetIDs.contains("constitution") },
                   progress: { $0.completedSetIDs.contains("constitution") ? 1 : 0 }),

        LearnBadge(id: "billbuff", name: "Bill Buff", icon: "flag.fill",
                   blurb: "Cleared the advanced Landmark & Current Law set.",
                   perk: "You can read real laws like a pro.",
                   requirement: "Complete the Landmark set",
                   isEarned: { $0.completedSetIDs.contains("landmark") },
                   progress: { $0.completedSetIDs.contains("landmark") ? 1 : 0 }),

        LearnBadge(id: "answered25", name: "Quick Study", icon: "bolt.fill",
                   blurb: "Answered 25 questions across the app.",
                   perk: "A solid foundation of civics reps.",
                   requirement: "Answer 25 questions total",
                   isEarned: { $0.totalAnswered >= 25 },
                   progress: { min(1, Double($0.totalAnswered) / 25) }),

        LearnBadge(id: "marathoner", name: "Marathoner", icon: "figure.run",
                   blurb: "Answered 60 questions across the app.",
                   perk: "Serious dedication to civic fitness.",
                   requirement: "Answer 60 questions total",
                   isEarned: { $0.totalAnswered >= 60 },
                   progress: { min(1, Double($0.totalAnswered) / 60) }),

        LearnBadge(id: "sharp", name: "Sharpshooter", icon: "scope",
                   blurb: "Earned a perfect score on 3 different sets.",
                   perk: "Precision badge — few players reach it.",
                   requirement: "Perfect score on 3 sets",
                   isEarned: { $0.perfectSets >= 3 },
                   progress: { min(1, Double($0.perfectSets) / 3) }),

        LearnBadge(id: "scholar", name: "Civic Scholar", icon: "graduationcap.fill",
                   blurb: "Completed every quiz set in the app.",
                   perk: "The mark of a true civics graduate.",
                   requirement: "Complete all sets",
                   isEarned: { $0.setsCompleted >= $0.totalSets && $0.totalSets > 0 },
                   progress: { $0.totalSets == 0 ? 0 : min(1, Double($0.setsCompleted) / Double($0.totalSets)) }),

        LearnBadge(id: "master", name: "Constitution Master", icon: "crown.fill",
                   blurb: "Reached 300 XP — top-tier civic standing.",
                   perk: "Unlocks the highest rank titles.",
                   requirement: "Earn 300 XP",
                   isEarned: { $0.xp >= 300 },
                   progress: { min(1, Double($0.xp) / 300) })
    ]
}

// MARK: - Main View

struct LearningView: View {

    private enum Screen { case hub, quiz, results }

    @ObservedObject private var store = LearnStore.shared

    @State private var screen: Screen = .hub
    @State private var activeSet: QuizSet?
    @State private var detailBadge: LearnBadge?

    // Per-run quiz state
    @State private var run: [PresentedQuestion] = []   // shuffled questions + options
    @State private var index = 0
    @State private var correct = 0
    @State private var selected: Int?
    @State private var answered = false
    @State private var streak = 0
    @State private var longestStreak = 0

    // Results state
    @State private var earnedXP = 0
    @State private var newBadges: [LearnBadge] = []

    var body: some View {
        NavigationStack {
            ScrollView {
                Group {
                    switch screen {
                    case .hub:     hub
                    case .quiz:    quizRunner
                    case .results: results
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(CivicColor.background.ignoresSafeArea())
            .navigationTitle("Learn")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(item: $detailBadge) { badge in
                BadgeDetailSheet(badge: badge, stats: stats)
            }
        }
    }

    private var stats: LearnStats { store.stats(totalSets: LearnContent.sets.count) }

    // MARK: Hub

    private var hub: some View {
        VStack(alignment: .leading, spacing: 20) {
            CivicHeader(title: "Civic Learning",
                        subtitle: "Level up your government know-how")

            rankCard
            statStrip

            sectionHeader("Choose a Quiz Set", system: "square.grid.2x2.fill")
            VStack(spacing: 12) {
                ForEach(LearnContent.sets) { set in
                    QuizSetCard(set: set, best: store.best(for: set.id),
                                completed: store.completedSetIDs.contains(set.id),
                                perfect: store.perfectSetIDs.contains(set.id)) {
                        start(set)
                    }
                }
            }

            badgeSection
            ranksSection
        }
    }

    private var rankCard: some View {
        let toNext = LearnStore.xpPerLevel - store.xpIntoLevel
        return CivicCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 14) {
                    ZStack {
                        Circle().fill(LinearGradient.civicGold)
                            .frame(width: 58, height: 58)
                        Image(systemName: store.rank.icon)
                            .font(.title2).foregroundStyle(.white)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text(store.rank.title)
                            .font(.title3.bold())
                            .foregroundStyle(CivicColor.textPrimary)
                        Text("Level \(store.level) • \(store.xp) XP")
                            .font(.subheadline)
                            .foregroundStyle(CivicColor.textSecondary)
                    }
                    Spacer()
                }

                VStack(alignment: .leading, spacing: 5) {
                    ProgressView(value: Double(store.xpIntoLevel),
                                 total: Double(LearnStore.xpPerLevel))
                        .tint(CivicColor.gold)
                    HStack {
                        Text("\(store.xpIntoLevel) / \(LearnStore.xpPerLevel) XP this level")
                        Spacer()
                        if let next = store.nextRank {
                            Text("\(toNext) XP → \(next.title)")
                        } else {
                            Text("Top rank reached")
                        }
                    }
                    .font(.caption2)
                    .foregroundStyle(CivicColor.textSecondary)
                }
            }
        }
    }

    private var statStrip: some View {
        HStack(spacing: 10) {
            StatTile(value: "\(store.completedSetIDs.count)/\(LearnContent.sets.count)",
                     label: "Sets", icon: "checklist", tint: CivicColor.bronze)
            StatTile(value: "\(Int(stats.accuracy * 100))%",
                     label: "Accuracy", icon: "target", tint: CivicColor.positive)
            StatTile(value: "\(store.bestStreak)",
                     label: "Best streak", icon: "flame.fill", tint: CivicColor.caution)
            StatTile(value: "\(earnedBadgeCount)/\(LearnContent.badges.count)",
                     label: "Badges", icon: "rosette", tint: CivicColor.gold)
        }
    }

    private var earnedBadgeCount: Int {
        LearnContent.badges.filter { $0.isEarned(stats) }.count
    }

    // MARK: Badges section

    private var badgeSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader("Badges", system: "rosette",
                          trailing: "\(earnedBadgeCount) of \(LearnContent.badges.count)")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3),
                      spacing: 14) {
                ForEach(LearnContent.badges) { badge in
                    let earned = badge.isEarned(stats)
                    Button { detailBadge = badge } label: {
                        BadgeChip(badge: badge, earned: earned,
                                  progress: badge.progress(stats))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: Ranks section

    private var ranksSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader("Ranks & Perks", system: "chart.bar.fill")
            CivicCard {
                VStack(spacing: 0) {
                    ForEach(Array(Rank.ladder.enumerated()), id: \.offset) { i, rank in
                        let reached = store.level >= rank.minLevel
                        HStack(spacing: 12) {
                            Image(systemName: rank.icon)
                                .font(.subheadline)
                                .foregroundStyle(reached ? CivicColor.gold : CivicColor.textSecondary)
                                .frame(width: 24)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(rank.title)
                                    .font(.subheadline.weight(reached ? .semibold : .regular))
                                    .foregroundStyle(reached ? CivicColor.textPrimary : CivicColor.textSecondary)
                                Text("Level \(rank.minLevel) • \(rank.minLevel * LearnStore.xpPerLevel) XP")
                                    .font(.caption2)
                                    .foregroundStyle(CivicColor.textSecondary)
                            }
                            Spacer()
                            if reached {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(CivicColor.positive)
                            } else {
                                Image(systemName: "lock.fill")
                                    .font(.caption)
                                    .foregroundStyle(CivicColor.textSecondary)
                            }
                        }
                        .padding(.vertical, 9)
                        if i < Rank.ladder.count - 1 {
                            Divider().background(CivicColor.border)
                        }
                    }
                }
            }
        }
    }

    // MARK: Quiz runner

    private var quizRunner: some View {
        guard let set = activeSet, index < run.count else { return AnyView(EmptyView()) }
        let q = run[index]
        return AnyView(
            VStack(alignment: .leading, spacing: 18) {
                // Top bar
                HStack {
                    Button { withAnimation { screen = .hub } } label: {
                        Label("Sets", systemImage: "chevron.left")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(CivicColor.bronze)
                    }
                    Spacer()
                    CivicTag(text: set.difficulty.rawValue, color: set.difficulty.color)
                }

                CivicCard {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Label(set.title, systemImage: set.icon)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(CivicColor.bronze)
                            Spacer()
                            Text("Q \(index + 1)/\(set.count)")
                                .font(.caption).foregroundStyle(CivicColor.textSecondary)
                        }
                        ProgressView(value: Double(index), total: Double(set.count))
                            .tint(set.difficulty.color)
                        HStack(spacing: 14) {
                            Label("\(correct) correct", systemImage: "checkmark.circle.fill")
                                .foregroundStyle(CivicColor.positive)
                            if streak >= 2 {
                                Label("\(streak) streak", systemImage: "flame.fill")
                                    .foregroundStyle(CivicColor.caution)
                            }
                        }
                        .font(.caption.weight(.semibold))
                    }
                }

                CivicCard {
                    VStack(alignment: .leading, spacing: 14) {
                        Text(q.prompt)
                            .font(.headline)
                            .foregroundStyle(CivicColor.textPrimary)

                        ForEach(Array(q.options.enumerated()), id: \.offset) { i, option in
                            Button { choose(i, in: q) } label: {
                                HStack {
                                    Text(option)
                                        .font(.subheadline)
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
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(optionBorder(i: i, correct: q.correctIndex), lineWidth: 1)
                                )
                            }
                            .disabled(answered)
                        }

                        if answered {
                            HStack(alignment: .top, spacing: 8) {
                                Image(systemName: selected == q.correctIndex
                                      ? "lightbulb.fill" : "info.circle.fill")
                                    .foregroundStyle(CivicColor.gold)
                                Text(q.explanation)
                                    .font(.caption)
                                    .foregroundStyle(CivicColor.textSecondary)
                            }
                            .padding(.top, 2)

                            Button { advance(in: set) } label: {
                                Label(index == set.count - 1 ? "See Results" : "Next Question",
                                      systemImage: "arrow.right")
                            }
                            .buttonStyle(CivicButtonStyle())
                        }
                    }
                }
            }
        )
    }

    private func optionBackground(i: Int, correct: Int) -> Color {
        guard answered else { return CivicColor.cardMuted }
        if i == correct { return CivicColor.positive.opacity(0.16) }
        if i == selected { return CivicColor.caution.opacity(0.16) }
        return CivicColor.cardMuted
    }
    private func optionBorder(i: Int, correct: Int) -> Color {
        guard answered else { return .clear }
        if i == correct { return CivicColor.positive.opacity(0.5) }
        if i == selected { return CivicColor.caution.opacity(0.5) }
        return .clear
    }

    // MARK: Results

    private var results: some View {
        guard let set = activeSet else { return AnyView(EmptyView()) }
        let perfect = correct == set.count
        return AnyView(
            VStack(alignment: .leading, spacing: 18) {
                CivicCard {
                    VStack(spacing: 14) {
                        Image(systemName: perfect ? "trophy.fill" : "rosette")
                            .font(.system(size: 46))
                            .foregroundStyle(LinearGradient.civicGold)
                        Text(perfect ? "Perfect Score!" : "Set Complete")
                            .font(.title3.bold())
                            .foregroundStyle(CivicColor.textPrimary)
                        Text("\(correct) / \(set.count) correct on \(set.title)")
                            .font(.subheadline)
                            .multilineTextAlignment(.center)
                            .foregroundStyle(CivicColor.textSecondary)

                        HStack(spacing: 22) {
                            resultStat("+\(earnedXP)", "XP earned")
                            resultStat("\(Int(Double(correct) / Double(set.count) * 100))%", "Score")
                            resultStat("\(longestStreak)", "Best streak")
                        }
                        .padding(.top, 4)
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
                                            .frame(width: 44, height: 44)
                                        Image(systemName: badge.icon)
                                            .foregroundStyle(.white)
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

                VStack(spacing: 10) {
                    Button { start(set) } label: {
                        Label("Try Again", systemImage: "arrow.clockwise")
                    }
                    .buttonStyle(CivicButtonStyle())

                    Button { withAnimation { screen = .hub } } label: {
                        Label("Back to Sets", systemImage: "square.grid.2x2")
                    }
                    .buttonStyle(CivicOutlineButtonStyle())
                }
            }
        )
    }

    private func resultStat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.title3.bold()).foregroundStyle(CivicColor.gold)
            Text(label).font(.caption2).foregroundStyle(CivicColor.textSecondary)
        }
    }

    // MARK: Shared bits

    private func sectionHeader(_ title: String, system: String, trailing: String? = nil) -> some View {
        HStack {
            Label(title, systemImage: system)
                .font(.headline)
                .foregroundStyle(CivicColor.textPrimary)
            Spacer()
            if let trailing {
                Text(trailing).font(.caption.weight(.semibold))
                    .foregroundStyle(CivicColor.textSecondary)
            }
        }
    }

    // MARK: Logic

    private func start(_ set: QuizSet) {
        activeSet = set
        run = set.questions.shuffled().map(PresentedQuestion.init)   // shuffle order + options
        index = 0; correct = 0; selected = nil; answered = false
        streak = 0; longestStreak = 0
        withAnimation { screen = .quiz }
    }

    private func choose(_ i: Int, in q: PresentedQuestion) {
        guard !answered else { return }
        selected = i
        answered = true
        if i == q.correctIndex {
            correct += 1
            streak += 1
            longestStreak = max(longestStreak, streak)
        } else {
            streak = 0
        }
    }

    private func advance(in set: QuizSet) {
        if index == set.count - 1 {
            finish(set)
        } else {
            withAnimation {
                index += 1; selected = nil; answered = false
            }
        }
    }

    private func finish(_ set: QuizSet) {
        let before = Set(LearnContent.badges.filter { $0.isEarned(stats) }.map(\.id))
        earnedXP = store.record(set: set, correct: correct, longestStreak: longestStreak)
        let after = LearnContent.badges.filter { $0.isEarned(stats) }
        newBadges = after.filter { !before.contains($0.id) }
        withAnimation { screen = .results }
    }
}

// MARK: - Reusable subviews

private struct StatTile: View {
    let value: String, label: String, icon: String, tint: Color
    var body: some View {
        VStack(spacing: 5) {
            Image(systemName: icon).font(.subheadline).foregroundStyle(tint)
            Text(value).font(.headline).foregroundStyle(CivicColor.textPrimary)
            Text(label).font(.caption2).foregroundStyle(CivicColor.textSecondary)
                .lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(CivicColor.card)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(CivicColor.border, lineWidth: 1))
    }
}

private struct QuizSetCard: View {
    let set: QuizSet
    let best: Int
    let completed: Bool
    let perfect: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            CivicCard {
                HStack(spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .fill(set.difficulty.color.opacity(0.15))
                            .frame(width: 52, height: 52)
                        Image(systemName: set.icon)
                            .font(.title3).foregroundStyle(set.difficulty.color)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Text(set.title)
                                .font(.subheadline.bold())
                                .foregroundStyle(CivicColor.textPrimary)
                            if perfect {
                                Image(systemName: "trophy.fill")
                                    .font(.caption2).foregroundStyle(CivicColor.gold)
                            } else if completed {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.caption2).foregroundStyle(CivicColor.positive)
                            }
                        }
                        Text(set.blurb)
                            .font(.caption)
                            .foregroundStyle(CivicColor.textSecondary)
                            .lineLimit(2)
                        HStack(spacing: 8) {
                            CivicTag(text: set.difficulty.rawValue, color: set.difficulty.color)
                            Text("\(set.count) Q")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(CivicColor.textSecondary)
                            if completed {
                                Text("Best \(best)/\(set.count)")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(CivicColor.bronze)
                            }
                        }
                    }
                    Spacer()
                    Image(systemName: completed ? "arrow.clockwise" : "play.fill")
                        .font(.subheadline)
                        .foregroundStyle(CivicColor.gold)
                }
            }
        }
        .buttonStyle(.plain)
    }
}

private struct BadgeChip: View {
    let badge: LearnBadge
    let earned: Bool
    let progress: Double

    var body: some View {
        VStack(spacing: 7) {
            ZStack {
                Circle()
                    .fill(earned ? AnyShapeStyle(LinearGradient.civicGold)
                                 : AnyShapeStyle(CivicColor.cardMuted))
                    .frame(width: 58, height: 58)
                if !earned {
                    Circle()
                        .trim(from: 0, to: progress)
                        .stroke(CivicColor.gold.opacity(0.6),
                                style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .frame(width: 58, height: 58)
                }
                Image(systemName: earned ? badge.icon : "lock.fill")
                    .font(.title3)
                    .foregroundStyle(earned ? .white : CivicColor.textSecondary)
            }
            Text(badge.name)
                .font(.caption2.weight(earned ? .semibold : .regular))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .foregroundStyle(earned ? CivicColor.textPrimary : CivicColor.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .opacity(earned ? 1 : 0.85)
    }
}

private struct BadgeDetailSheet: View {
    let badge: LearnBadge
    let stats: LearnStats
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let earned = badge.isEarned(stats)
        let progress = badge.progress(stats)
        return NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    ZStack {
                        Circle()
                            .fill(earned ? AnyShapeStyle(LinearGradient.civicGold)
                                         : AnyShapeStyle(CivicColor.cardMuted))
                            .frame(width: 96, height: 96)
                        Image(systemName: earned ? badge.icon : "lock.fill")
                            .font(.system(size: 40))
                            .foregroundStyle(earned ? .white : CivicColor.textSecondary)
                    }
                    .padding(.top, 12)

                    VStack(spacing: 6) {
                        Text(badge.name)
                            .font(.title2.bold())
                            .foregroundStyle(CivicColor.textPrimary)
                        CivicTag(text: earned ? "Earned" : "Locked",
                                 systemImage: earned ? "checkmark.seal.fill" : "lock.fill",
                                 color: earned ? CivicColor.positive : CivicColor.textSecondary)
                    }

                    CivicCard {
                        VStack(alignment: .leading, spacing: 14) {
                            detailRow("About", badge.blurb, "info.circle.fill")
                            Divider().background(CivicColor.border)
                            detailRow("How to earn it", badge.requirement, "target")
                            Divider().background(CivicColor.border)
                            detailRow("Perk", badge.perk, "gift.fill")

                            if !earned {
                                Divider().background(CivicColor.border)
                                VStack(alignment: .leading, spacing: 6) {
                                    Text("Progress")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(CivicColor.bronze)
                                    ProgressView(value: progress).tint(CivicColor.gold)
                                    Text("\(Int(progress * 100))% there")
                                        .font(.caption2)
                                        .foregroundStyle(CivicColor.textSecondary)
                                }
                            }
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(16)
            }
            .background(CivicColor.background.ignoresSafeArea())
            .navigationTitle("Badge")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func detailRow(_ title: String, _ body: String, _ icon: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.subheadline)
                .foregroundStyle(CivicColor.gold)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.caption.weight(.semibold))
                    .foregroundStyle(CivicColor.bronze)
                Text(body).font(.subheadline)
                    .foregroundStyle(CivicColor.textPrimary)
            }
            Spacer()
        }
    }
}

#Preview {
    LearningView()
}
