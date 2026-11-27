//
//  DashboardView.swift
//  CivicAI
//
//  FEATURE 1: Bill Simplifier  — input + Before/After translation cards.
//  FEATURE 2: "Explain Like I'm 15" — 5-tier reading-level toggle.
//
//  Also the hub: a live "recent bills" feed from Congress.gov, plus cards
//  that push into the deeper features.
//

import SwiftUI

struct DashboardView: View {
    @EnvironmentObject var appState: AppState
    @State private var billNumber: String = "HR 8340"
    @State private var scope: BillScope = .federal
    @State private var showAITest = false
    @State private var showSaved = false
    @State private var showBillQuiz = false
    @State private var showResetConfirm = false
    @StateObject private var bookmarks = BookmarkStore()

    var bill: Bill { appState.activeBill }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    inputCard
                    liveFeed
                    statusBanner

                    if appState.isProcessing {
                        processingCard
                    } else {
                        billHeaderCard
                        readingLevelCard          // FEATURE 2
                        beforeAfterCards          // FEATURE 1
                        quizCard
                        featureHub
                    }
                }
                .padding(16)
            }
            .background(CivicColor.background.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    HStack(spacing: 8) {
                        CivicAILogo(size: 26, detailed: false)
                        Text("CivicAI").font(.headline.bold())
                            .foregroundStyle(CivicColor.textPrimary)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showSaved = true } label: {
                        Image(systemName: bookmarks.saved.isEmpty ? "bookmark" : "bookmark.fill")
                            .foregroundStyle(CivicColor.gold)
                    }
                    .accessibilityLabel("Saved bills")
                }
            }
            .sheet(isPresented: $showSaved) {
                SavedBillsSheet(store: bookmarks) { number in
                    Task { await appState.loadBill(number: number) }
                }
            }
            .sheet(isPresented: $showBillQuiz) {
                BillQuizView(title: appState.billQuizTitle, questions: appState.billQuiz)
            }
            .task { await appState.refreshRecentBills() }
        }
    }

    // MARK: Input

    private var inputCard: some View {
        CivicCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("Look up a bill")
                        .font(.headline).foregroundStyle(CivicColor.textPrimary)
                    Spacer()
                    CivicTag(text: appState.isLiveConfigured ? "Live" : "Sample data",
                             systemImage: appState.isLiveConfigured ? "dot.radiowaves.left.and.right" : "tray.full",
                             color: appState.isLiveConfigured ? CivicColor.positive : CivicColor.textSecondary)
                }

                Picker("Scope", selection: $scope) {
                    ForEach(BillScope.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)

                HStack {
                    Image(systemName: "number").foregroundStyle(CivicColor.gold)
                    TextField("Type a bill number, e.g. HR1234, S5, HB1", text: $billNumber)
                        .textFieldStyle(.plain)
                        .autocorrectionDisabled()
                }
                .padding(12)
                .background(CivicColor.cardMuted)
                .clipShape(RoundedRectangle(cornerRadius: 12))

                HStack(spacing: 12) {
                    Button {
                        Task { await appState.loadBill(number: billNumber) }
                    } label: { Label("Simplify", systemImage: "wand.and.stars") }
                    .buttonStyle(CivicButtonStyle())

                    Button {
                        Task { await appState.uploadPDF() }
                    } label: {
                        Image(systemName: "doc.badge.arrow.up")
                            .font(.headline)
                            .foregroundStyle(CivicColor.bronze)
                            .frame(width: 52, height: 52)
                            .background(CivicColor.gold.opacity(0.12))
                            .clipShape(RoundedRectangle(cornerRadius: 13))
                    }
                    .accessibilityLabel("Upload PDF")
                }

                HStack {
                    Button {
                        Task { await appState.testAI(); showAITest = true }
                    } label: {
                        Label("Test AI key", systemImage: "stethoscope")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(CivicColor.bronze)
                    }
                    Spacer()
                    Button(role: .destructive) {
                        showResetConfirm = true
                    } label: {
                        Label("Reset app", systemImage: "trash")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(CivicColor.caution)
                    }
                }
            }
        }
        .alert("AI key test", isPresented: $showAITest) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(appState.aiTestResult ?? "—")
        }
        .confirmationDialog("Reset app?", isPresented: $showResetConfirm, titleVisibility: .visible) {
            Button("Reset everything", role: .destructive) { resetApp() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Clears badges, XP, saved bills, and the intro. The app will close — reopen it to start fresh.")
        }
    }

    /// Wipes all saved app data and quits so the next launch starts clean.
    private func resetApp() {
        if let id = Bundle.main.bundleIdentifier {
            UserDefaults.standard.removePersistentDomain(forName: id)
        }
        UserDefaults.standard.synchronize()
        exit(0)
    }

    // MARK: Live feed

    @ViewBuilder
    private var liveFeed: some View {
        if !appState.recentBills.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text(appState.isLiveConfigured ? "Recently updated in Congress" : "Sample bills")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(CivicColor.textPrimary)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(appState.recentBills) { b in
                            Button { Task { await appState.select(b) } } label: {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(b.number)
                                        .font(.caption.monospaced().bold())
                                        .foregroundStyle(CivicColor.gold)
                                    Text(b.title)
                                        .font(.caption2)
                                        .foregroundStyle(CivicColor.textPrimary)
                                        .lineLimit(3)
                                        .multilineTextAlignment(.leading)
                                    Spacer(minLength: 0)
                                    CivicTag(text: b.currentStage.title, systemImage: b.currentStage.icon)
                                }
                                .frame(width: 170, height: 130, alignment: .topLeading)
                                .padding(12)
                                .background(CivicColor.card)
                                .clipShape(RoundedRectangle(cornerRadius: 14))
                                .overlay(RoundedRectangle(cornerRadius: 14)
                                    .stroke(CivicColor.border, lineWidth: 1))
                            }
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var statusBanner: some View {
        if let msg = appState.statusMessage {
            CivicCard(muted: true) {
                Label(msg, systemImage: "info.circle")
                    .font(.footnote)
                    .foregroundStyle(CivicColor.textSecondary)
            }
        }
    }

    private var processingCard: some View {
        CivicCard {
            HStack(spacing: 14) {
                ProgressView().tint(CivicColor.gold)
                VStack(alignment: .leading, spacing: 2) {
                    Text("CivicAI is working…")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(CivicColor.textPrimary)
                    Text(appState.processingLabel)
                        .font(.caption).foregroundStyle(CivicColor.textSecondary)
                }
                Spacer()
            }
        }
    }

    // MARK: Bill header

    private var billHeaderCard: some View {
        CivicCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    CivicTag(text: bill.summaryTag, systemImage: "tag.fill")
                    CivicTag(text: bill.scope.rawValue, systemImage: "building.columns.fill")
                    Spacer()
                    Text(bill.number)
                        .font(.subheadline.monospaced().weight(.bold))
                        .foregroundStyle(CivicColor.gold)
                }
                Text(bill.title)
                    .font(.title3.bold())
                    .foregroundStyle(CivicColor.textPrimary)
                Text("Sponsored by \(bill.sponsor)")
                    .font(.caption).foregroundStyle(CivicColor.textSecondary)
                if let detail = bill.stageDetail {
                    Label(detail, systemImage: "clock")
                        .font(.caption2)
                        .foregroundStyle(CivicColor.textSecondary)
                        .lineLimit(2)
                }
                HStack(spacing: 10) {
                    Button { bookmarks.toggle(bill) } label: {
                        Label(bookmarks.isSaved(bill.number) ? "Following" : "Follow",
                              systemImage: bookmarks.isSaved(bill.number) ? "bookmark.fill" : "bookmark")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(bookmarks.isSaved(bill.number) ? .white : CivicColor.bronze)
                            .padding(.horizontal, 12).padding(.vertical, 7)
                            .background(bookmarks.isSaved(bill.number)
                                        ? CivicColor.gold : CivicColor.gold.opacity(0.12))
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)

                    if let url = bill.detailURL {
                        Link(destination: url) {
                            Label("Read the full bill", systemImage: "arrow.up.right.square")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(CivicColor.bronze)
                        }
                    }
                }
                .padding(.top, 2)
            }
        }
    }

    // MARK: FEATURE 2 — reading level

    private var readingLevelCard: some View {
        CivicCard {
            VStack(alignment: .leading, spacing: 12) {
                Label("Explain Like I'm 15", systemImage: "slider.horizontal.3")
                    .font(.headline).foregroundStyle(CivicColor.textPrimary)
                Text(bill.simplified == nil
                     ? "Showing the official plain-language summary."
                     : "Slide to change how simple the summary is.")
                    .font(.caption).foregroundStyle(CivicColor.textSecondary)

                Picker("Level", selection: $appState.readingLevel) {
                    ForEach(ReadingLevel.allCases) { Text($0.shortLabel).tag($0) }
                }
                .pickerStyle(.segmented)
                .disabled(bill.simplified == nil)
                .opacity(bill.simplified == nil ? 0.5 : 1)

                HStack(spacing: 6) {
                    Image(systemName: appState.readingLevel.icon)
                    Text(appState.readingLevel.label + " level")
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(CivicColor.gold)
            }
        }
    }

    // MARK: FEATURE 1 — Before / After

    private var beforeAfterCards: some View {
        VStack(spacing: 14) {
            CivicCard(muted: true) {
                VStack(alignment: .leading, spacing: 8) {
                    Label("Original Legal Text", systemImage: "doc.plaintext")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(CivicColor.caution)
                    Text(bill.originalText)
                        .font(.footnote.monospaced())
                        .foregroundStyle(CivicColor.textSecondary)
                }
            }
            Image(systemName: "arrow.down")
                .font(.title3.bold()).foregroundStyle(CivicColor.gold)
            CivicCard {
                VStack(alignment: .leading, spacing: 8) {
                    Label("CivicAI Plain English", systemImage: "sparkles")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(CivicColor.positive)
                    Text(bill.simplifiedText(for: appState.readingLevel))
                        .font(.body).foregroundStyle(CivicColor.textPrimary)
                        .animation(.easeInOut, value: appState.readingLevel)
                }
            }
        }
    }

    // MARK: Quiz from this bill

    private var quizCard: some View {
        CivicCard {
            VStack(alignment: .leading, spacing: 10) {
                Label("Test yourself on \(bill.number)", systemImage: "graduationcap.fill")
                    .font(.headline).foregroundStyle(CivicColor.textPrimary)
                Text("CivicAI turns this bill into a quick 3-question quiz.")
                    .font(.caption).foregroundStyle(CivicColor.textSecondary)

                if let err = appState.billQuizError {
                    Text(err).font(.caption2).foregroundStyle(CivicColor.caution)
                }

                Button {
                    Task { if await appState.generateBillQuiz() { showBillQuiz = true } }
                } label: {
                    HStack(spacing: 8) {
                        if appState.isGeneratingQuiz {
                            ProgressView().tint(.white)
                            Text("Writing questions…")
                        } else {
                            Image(systemName: "play.fill")
                            Text("Start quiz")
                        }
                    }
                }
                .buttonStyle(CivicButtonStyle())
                .disabled(appState.isGeneratingQuiz)
            }
        }
    }

    // MARK: Feature hub

    private var featureHub: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Explore this bill")
                .font(.headline).foregroundStyle(CivicColor.textPrimary)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                NavigationLink { ImpactView(bill: bill) } label: {
                    hubTile("Impact", "person.3.fill", "Who it affects") }
                NavigationLink { ProsConsView(bill: bill) } label: {
                    hubTile("Pros & Cons", "scalemass.fill", "Balanced view") }
                NavigationLink { ComparisonView() } label: {
                    hubTile("Key Facts", "list.bullet.rectangle.fill", "AI overview") }
                NavigationLink { ChatQAView(bill: bill) } label: {
                    hubTile("Ask CivicAI", "bubble.left.and.text.bubble.right.fill", "Q&A") }
                NavigationLink { MediaBiasView(bill: bill) } label: {
                    hubTile("Media Bias", "newspaper.fill", "How it's framed") }
                NavigationLink { BillTrackerView(bill: bill) } label: {
                    hubTile("Tracker", "flag.checkered", "Bill status") }
            }
        }
    }

    private func hubTile(_ title: String, _ icon: String, _ sub: String) -> some View {
        CivicCard {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: icon).font(.title2).foregroundStyle(CivicColor.gold)
                Text(title).font(.subheadline.bold()).foregroundStyle(CivicColor.textPrimary)
                Text(sub).font(.caption2).foregroundStyle(CivicColor.textSecondary)
            }
        }
    }
}

#Preview {
    DashboardView().environmentObject(AppState())
}
