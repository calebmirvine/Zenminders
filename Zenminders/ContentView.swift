//
//  ContentView.swift
//  Zenminders
//
//  Created by Caleb on 2026-03-02.
//

import SwiftUI

struct ContentView: View {
    @State private var store = ReminderStore()
    @State private var selectedTab = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            Tab("Today", systemImage: "calendar", value: 0) {
                ReminderListView(
                    title: "Today",
                    reminders: store.todayReminders,
                    store: store,
                    emptyTitle: "All Clear",
                    emptyMessage: "No reminders due today."
                ) {
								DailyInsightView(store: store)
                }
            }

            Tab("Flagged", systemImage: "flag.fill", value: 1) {
                ReminderListView(
                    title: "Flagged",
                    reminders: store.flaggedReminders,
                    store: store,
                    emptyTitle: "No Flagged",
                    emptyMessage: "You have no flagged reminders."
                ) {
                    EmptyView()
                }
            }

            Tab("All", systemImage: "tray.full", value: 2) {
                ReminderListView(
                    title: "All Reminders",
                    reminders: store.reminders,
                    store: store,
                    emptyTitle: "No Reminders",
                    emptyMessage: "You don't have any reminders yet."
                ) {
                    EmptyView()
                }
            }
        }
        .tabViewStyle(.automatic)
        .preferredColorScheme(.dark)
        .animation(.easeInOut(duration: 0.25), value: selectedTab)
        .task {
            await store.fetchReminders()
        }
    }
}

#Preview {
    ContentView()
}

