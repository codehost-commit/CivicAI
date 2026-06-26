//
//  ChatQAView.swift
//  CivicAI
//
//  FEATURE 6: Interactive Q&A (Ask CivicAI) — a conversational chat where
//  users tap suggested questions or type their own and get structured,
//  bill-sourced answers (with a citation line).
//

import SwiftUI

struct ChatQAView: View {
    let bill: Bill
    @EnvironmentObject var appState: AppState

    @State private var messages: [ChatMessage] = []
    @State private var draft: String = ""
    @State private var isThinking = false

    var body: some View {
        VStack(spacing: 0) {
            // Conversation
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        // Intro bubble
                        if messages.isEmpty {
                            bubble(ChatMessage(
                                isUser: false,
                                text: "Hi! Ask me anything about \(bill.number) — \(bill.title). Tap a suggestion below or type your own question."
                            ))
                        }
                        ForEach(messages) { bubble($0) }
                        if isThinking {
                            HStack(spacing: 6) {
                                ProgressView().tint(CivicColor.gold)
                                Text("CivicAI is reading the bill…")
                                    .font(.caption)
                                    .foregroundStyle(CivicColor.textSecondary)
                            }
                            .padding(.leading, 8)
                            .id("thinking")
                        }
                    }
                    .padding(16)
                }
                .onChange(of: messages) { _, _ in
                    if let last = messages.last {
                        withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                    }
                }
            }

            // Suggested questions
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(bill.suggestedQuestions, id: \.self) { q in
                        Button { send(q) } label: {
                            Text(q)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(CivicColor.bronze)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(CivicColor.gold.opacity(0.15))
                                .clipShape(Capsule())
                        }
                    }
                }
                .padding(.horizontal, 16)
            }
            .padding(.bottom, 6)

            // Input bar
            HStack(spacing: 10) {
                TextField("Ask about this bill…", text: $draft)
                    .textFieldStyle(.plain)
                    .padding(12)
                    .background(CivicColor.cardMuted)
                    .clipShape(Capsule())
                Button { send(draft) } label: {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.system(size: 34))
                        .foregroundStyle(LinearGradient.civicGold)
                }
                .disabled(draft.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding(12)
            .background(CivicColor.card)
        }
        .background(CivicColor.background.ignoresSafeArea())
        .navigationTitle("Ask CivicAI")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: Bubble

    @ViewBuilder
    private func bubble(_ msg: ChatMessage) -> some View {
        HStack {
            if msg.isUser { Spacer(minLength: 40) }
            VStack(alignment: .leading, spacing: 6) {
                Text(msg.text)
                    .font(.subheadline)
                    .foregroundStyle(msg.isUser ? .white : CivicColor.textPrimary)
                if let cite = msg.citation {
                    Label(cite, systemImage: "doc.text.magnifyingglass")
                        .font(.caption2)
                        .foregroundStyle(msg.isUser ? .white.opacity(0.8) : CivicColor.gold)
                }
            }
            .padding(12)
            .background(
                msg.isUser
                ? AnyShapeStyle(LinearGradient.civicGold)
                : AnyShapeStyle(CivicColor.card)
            )
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(CivicColor.gold.opacity(msg.isUser ? 0 : 0.18), lineWidth: 1)
            )
            if !msg.isUser { Spacer(minLength: 40) }
        }
        .id(msg.id)
    }

    // MARK: Send

    private func send(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        messages.append(ChatMessage(isUser: true, text: trimmed))
        draft = ""
        isThinking = true
        Task {
            let reply = await appState.answer(for: trimmed)
            isThinking = false
            messages.append(reply)
        }
    }
}

#Preview {
    NavigationStack {
        ChatQAView(bill: PreviewData.lakenRileyAct)
            .environmentObject(AppState())
    }
}
