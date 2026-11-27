//
//  MainNavigationView.swift
//  CivicAI
//
//  The core navigation architecture. A 5-tab TabView gives quick access to
//  the major areas; the Dashboard tab itself links out to the deeper
//  features (Impact, Pros/Cons, Comparison, Q&A, Media Bias) so all 10
//  features are reachable within a couple of taps for the demo.
//

import SwiftUI

struct MainNavigationView: View {
    @EnvironmentObject var appState: AppState

    init() {
        // Theme the tab bar to match the brand.
        let appearance = UITabBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = UIColor(CivicColor.card)
        UITabBar.appearance().standardAppearance = appearance
        UITabBar.appearance().scrollEdgeAppearance = appearance
    }

    var body: some View {
        TabView {
            DashboardView()
                .tabItem { Label("Bills", systemImage: "doc.text.magnifyingglass") }

            BillTrackerView(bill: appState.activeBill)
                .tabItem { Label("Tracker", systemImage: "point.topleft.down.curvedto.point.bottomright.up") }

            RepFinderView()
                .tabItem { Label("Reps", systemImage: "person.2.fill") }

            LearningView()
                .tabItem { Label("Learn", systemImage: "gamecontroller.fill") }
        }
        .tint(CivicColor.gold)
    }
}

#Preview {
    MainNavigationView()
        .environmentObject(AppState())
}
