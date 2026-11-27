//
//  BookmarkStore.swift
//  CivicAI
//
//  Lets users follow/bookmark bills and keep a saved list across launches
//  (persisted to UserDefaults). Tapping a saved bill reloads it from the
//  local database so its latest status shows.
//

import SwiftUI
import Combine

struct SavedBill: Identifiable, Codable, Equatable {
    var id: String { number }
    let number: String        // display form, e.g. "H.R. 29"
    let title: String
    let stage: String         // last-seen stage title, for the saved row
}

final class BookmarkStore: ObservableObject {
    @Published private(set) var saved: [SavedBill] = []

    private let key = "civic.savedBills"
    private let d = UserDefaults.standard

    init() {
        if let data = d.data(forKey: key),
           let decoded = try? JSONDecoder().decode([SavedBill].self, from: data) {
            saved = decoded
        }
    }

    func isSaved(_ number: String) -> Bool { saved.contains { $0.number == number } }

    func toggle(_ bill: Bill) {
        if isSaved(bill.number) {
            remove(bill.number)
        } else {
            saved.insert(SavedBill(number: bill.number,
                                   title: bill.title,
                                   stage: bill.currentStage.title), at: 0)
            persist()
        }
    }

    func remove(_ number: String) {
        saved.removeAll { $0.number == number }
        persist()
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(saved) { d.set(data, forKey: key) }
    }
}

// MARK: - Saved list sheet

struct SavedBillsSheet: View {
    @ObservedObject var store: BookmarkStore
    let onOpen: (String) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if store.saved.isEmpty {
                    emptyState
                } else {
                    ScrollView {
                        VStack(spacing: 12) {
                            ForEach(store.saved) { bill in
                                row(bill)
                            }
                        }
                        .padding(16)
                    }
                }
            }
            .background(CivicColor.background.ignoresSafeArea())
            .navigationTitle("Saved Bills")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "bookmark.slash")
                .font(.system(size: 44))
                .foregroundStyle(CivicColor.textSecondary)
            Text("No saved bills yet")
                .font(.headline).foregroundStyle(CivicColor.textPrimary)
            Text("Tap “Follow” on any bill to keep it here.")
                .font(.subheadline)
                .multilineTextAlignment(.center)
                .foregroundStyle(CivicColor.textSecondary)
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func row(_ bill: SavedBill) -> some View {
        Button {
            onOpen(bill.number)
            dismiss()
        } label: {
            CivicCard {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(bill.number)
                            .font(.subheadline.monospaced().bold())
                            .foregroundStyle(CivicColor.gold)
                        Text(bill.title)
                            .font(.subheadline)
                            .foregroundStyle(CivicColor.textPrimary)
                            .lineLimit(2)
                        CivicTag(text: bill.stage, systemImage: "flag.checkered")
                    }
                    Spacer()
                    Button {
                        store.remove(bill.number)
                    } label: {
                        Image(systemName: "trash")
                            .foregroundStyle(CivicColor.caution)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .buttonStyle(.plain)
    }
}
