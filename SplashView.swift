//
//  SplashView.swift
//  CivicAI
//
//  The animated launch screen. The gold emblem appears, then a sharp
//  "knife of light" sweeps rapidly across it (the metallic gleam), after
//  which the view calls `onFinished()` so the app can fade to the dashboard.
//

import SwiftUI

struct SplashView: View {
    /// Called once the launch animation completes.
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
                        // A faint rotating accent ring for extra polish.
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
    }

    /// Choreographs the launch animation timeline.
    private func runSequence() {
        // 1. Emblem fades + scales in.
        withAnimation(.easeOut(duration: 0.7)) {
            emblemScale = 1.0
            emblemOpacity = 1.0
        }
        // Continuous slow ring spin.
        withAnimation(.linear(duration: 8).repeatForever(autoreverses: false)) {
            ringRotation = 360
        }
        // 2. Title fades in shortly after.
        withAnimation(.easeOut(duration: 0.6).delay(0.5)) {
            titleOpacity = 1.0
        }
        // 3. The rapid "knife-light" gleam sweep.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
            withAnimation(.easeIn(duration: 0.55)) {
                gleam = 1.4   // shoots off-screen right
            }
        }
        // 4. A second, quicker gleam for a "double flash" shimmer.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.55) {
            gleam = -0.4
            withAnimation(.easeInOut(duration: 0.45)) {
                gleam = 1.4
            }
        }
        // 5. Hand off to the main app.
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
            onFinished()
        }
    }
}

#Preview {
    SplashView(onFinished: {})
}
