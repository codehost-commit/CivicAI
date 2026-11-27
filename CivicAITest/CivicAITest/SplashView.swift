//
//  SplashView.swift
//  CivicAI
//
//  The animated launch screen. The emblem appears with a metallic gleam and a
//  continuously spinning accent ring. The splash stays up — ring spinning —
//  until GPT has finished enriching the initial bill (appState.initialReady),
//  then fades to the dashboard. A short minimum keeps the intro from flashing
//  by if the AI is fast.
//

import SwiftUI

struct SplashView: View {
    @ObservedObject var appState: AppState
    /// Called once the bill is enriched (and the minimum splash time elapsed).
    var onFinished: () -> Void

    // Animation drivers.
    @State private var emblemScale: CGFloat = 0.6
    @State private var emblemOpacity: CGFloat = 0
    @State private var gleam: CGFloat = -0.4      // off-screen left
    @State private var titleOpacity: CGFloat = 0
    @State private var ringRotation: Double = 0

    var body: some View {
        ZStack {
            // Deep, premium backdrop with a soft radial gold glow.
            CivicColor.background
                .ignoresSafeArea()
            RadialGradient(
                colors: [CivicColor.gold.opacity(0.18), .clear],
                center: .center, startRadius: 10, endRadius: 320
            )
            .ignoresSafeArea()

            VStack(spacing: 28) {
                // The emblem with the gleam sweeping across it.
                CivicAILogo(size: 160)
                    .scaleEffect(emblemScale)
                    .opacity(emblemOpacity)
                    .metallicGleam(progress: gleam)
                    .overlay(
                        // The spinning accent ring — keeps looping until ready.
                        Circle()
                            .trim(from: 0.0, to: 0.18)
                            .stroke(LinearGradient.civicGold,
                                    style: StrokeStyle(lineWidth: 3, lineCap: .round))
                            .frame(width: 188, height: 188)
                            .rotationEffect(.degrees(ringRotation))
                            .opacity(emblemOpacity * 0.7)
                    )

                VStack(spacing: 6) {
                    Text("CivicAI")
                        .font(.system(size: 38, weight: .bold, design: .rounded))
                        .foregroundStyle(CivicColor.gold)
                    Text("Making Government Understandable for Everyone")
                        .font(.subheadline)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(CivicColor.textSecondary)
                        .padding(.horizontal, 40)
                }
                .opacity(titleOpacity)
            }
        }
        .onAppear(perform: runSequence)
        .task { await waitForReadyThenFinish() }
    }

    /// Choreographs the launch animation (visuals only — handoff is gated on AI).
    private func runSequence() {
        // 1. Emblem fades + scales in.
        withAnimation(.easeOut(duration: 0.7)) {
            emblemScale = 1.0
            emblemOpacity = 1.0
        }
        // Continuous ring spin — fast enough to read as a loader, loops forever.
        withAnimation(.linear(duration: 1.4).repeatForever(autoreverses: false)) {
            ringRotation = 360
        }
        // 2. Title fades in shortly after.
        withAnimation(.easeOut(duration: 0.6).delay(0.5)) {
            titleOpacity = 1.0
        }
        // 3. The rapid "knife-light" gleam sweep.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
            withAnimation(.easeIn(duration: 0.55)) { gleam = 1.4 }
        }
        // 4. A second, quicker gleam for a "double flash" shimmer.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.55) {
            gleam = -0.4
            withAnimation(.easeInOut(duration: 0.45)) { gleam = 1.4 }
        }
    }

    /// Waits until GPT has finished enriching the initial bill, keeping a short
    /// minimum on-screen time so the intro animation is always seen.
    private func waitForReadyThenFinish() async {
        let minimumNanos: UInt64 = 2_000_000_000   // 2.0s minimum
        let start = DispatchTime.now().uptimeNanoseconds

        while !appState.initialReady {
            if Task.isCancelled { return }
            try? await Task.sleep(nanoseconds: 80_000_000)   // poll every 0.08s
        }

        let elapsed = DispatchTime.now().uptimeNanoseconds - start
        if elapsed < minimumNanos {
            try? await Task.sleep(nanoseconds: minimumNanos - elapsed)
        }
        onFinished()
    }
}

#Preview {
    SplashView(appState: AppState(), onFinished: {})
}
