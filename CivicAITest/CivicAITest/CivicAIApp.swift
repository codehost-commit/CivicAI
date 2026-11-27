//
//  CivicAIApp.swift
//  CivicAI
//
//  App entry point. It owns the single source of truth (`AppState`) and
//  decides whether to show the animated launch screen or the main app,
//  fading smoothly between them.
//

import SwiftUI

@main
struct CivicAIApp: App {
    // Shared app-wide view model injected into the whole view tree.
    @StateObject private var appState = AppState()
    // Controls the splash → dashboard transition.
    @State private var showSplash = true

    var body: some Scene {
        WindowGroup {
            ZStack {
                if showSplash {
                    SplashView(appState: appState) {
                        // Called once GPT has finished enriching the first bill.
                        withAnimation(.easeInOut(duration: 0.6)) {
                            showSplash = false
                        }
                    }
                    .transition(.opacity)
                } else {
                    MainNavigationView()
                        .environmentObject(appState)
                        .transition(.opacity)
                }
            }
            // Load + AI-enrich the initial bill while the splash animates.
            .task { await appState.loadInitialBill() }
        }
    }
}
