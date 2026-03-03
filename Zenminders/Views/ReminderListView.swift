//
//  ReminderListView.swift
//  Zenminders
//
//  Created by Caleb on 2026-03-03.
//

import EventKit
import SwiftUI

struct ReminderListView<Header: View>: View {
    let title: String
    let reminders: [EKReminder]
    let store: ReminderStore
    var emptyTitle: String = "No Reminders"
    var emptyMessage: String = "Nothing here."
    @ViewBuilder var header: () -> Header

    @State private var showingAddSheet = false
    @State private var reminderToEdit: EKReminder?
    @State private var sortAscending = true
    @State private var showCompleted = true

    private let backgroundGradient = LinearGradient(
        colors: [Color(red: 0.05, green: 0.05, blue: 0.15), .black],
        startPoint: .top,
        endPoint: .bottom
    )

    private var filteredReminders: [EKReminder] {
        let visible = showCompleted ? reminders : reminders.filter { !$0.isCompleted }
        return visible.sorted { a, b in
            let dateA = a.dueDateComponents.flatMap { Calendar.current.date(from: $0) } ?? .distantFuture
            let dateB = b.dueDateComponents.flatMap { Calendar.current.date(from: $0) } ?? .distantFuture
            return sortAscending ? dateA < dateB : dateA > dateB
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                backgroundGradient
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    header()

                    if store.authorizationDenied {
                        ContentUnavailableView(
                            "No Access",
                            systemImage: "lock.shield",
                            description: Text("Please grant Reminders access in Settings.")
                        )
                    } else if filteredReminders.isEmpty {
                        Spacer()
                        ContentUnavailableView(
                            emptyTitle,
                            systemImage: "checklist",
                            description: Text(emptyMessage)
                        )
                        Spacer()
                    } else {
                        List(filteredReminders, id: \.calendarItemIdentifier) { reminder in
                            ReminderRow(reminder: reminder, store: store)
                                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                    Button(role: .destructive) {
                                        store.delete(reminder)
                                    } label: {
                                        Label("Delete", systemImage: "trash")
                                    }

                                    Button {
                                        reminderToEdit = reminder
                                    } label: {
                                        Label("Edit", systemImage: "pencil")
                                    }
                                    .tint(.blue)
                                }
                                .listRowBackground(Color.clear)
                        }
                        .scrollContentBackground(.hidden)
                    }
                }
            }
            .navigationTitle(title)
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) {
                    Button {
                        withAnimation {
                            sortAscending.toggle()
                        }
                    } label: {
                        Image(systemName: sortAscending ? "arrow.up" : "arrow.down")
                            .contentTransition(.symbolEffect(.replace))
                            .foregroundStyle(.white)
                    }

                    Button {
                        withAnimation {
                            showCompleted.toggle()
                        }
                    } label: {
                        Image(systemName: showCompleted ? "eye" : "eye.slash")
                            .contentTransition(.symbolEffect(.replace))
                            .foregroundStyle(.white)
                    }
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingAddSheet = true
                    } label: {
                        Image(systemName: "plus")
                            .fontWeight(.semibold)
                            .foregroundStyle(.white)
                            .frame(width: 30, height: 30)
                            .background(.white.opacity(0.2), in: Circle())
                    }
                }
            }
            .sheet(isPresented: $showingAddSheet) {
                ReminderFormView(store: store, existing: nil)
            }
            .sheet(item: $reminderToEdit) { reminder in
                ReminderFormView(store: store, existing: reminder)
            }
        }
    }
}
