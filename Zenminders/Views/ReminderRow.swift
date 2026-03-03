//
//  ReminderRow.swift
//  Zenminders
//
//  Created by Caleb on 2026-03-03.
//

import EventKit
import SwiftUI

struct ReminderRow: View {
    let reminder: EKReminder
    let store: ReminderStore

    private var priority: ReminderPriority {
        ReminderPriority(rawPriority: reminder.priority)
    }

    var body: some View {
        Button {
            store.toggleCompletion(reminder)
        } label: {
            HStack {
                Image(systemName: reminder.isCompleted ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(.white)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(reminder.title ?? "Untitled")
                            .strikethrough(reminder.isCompleted)
                            .foregroundStyle(reminder.isCompleted ? Color.secondary : Color.white)

                        if priority != .none {
                            Text(priority.label)
                                .font(.caption2)
                                .fontWeight(.medium)
                                .foregroundStyle(.white)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(priorityColor.opacity(0.7), in: Capsule())
                        }

                        if reminder.locationAlarm != nil {
                            Image(systemName: "location.fill")
                                .font(.caption2)
                                .foregroundStyle(.white.opacity(0.7))
                        }

                        if priority != .none {
                            Image(systemName: "flag.fill")
                                .font(.caption2)
                                .foregroundStyle(.orange)
                        }
                    }

                    if let image = store.loadImage(for: reminder.calendarItemIdentifier) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 48, height: 48)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                }

                Spacer()

                if let listName = reminder.calendar?.title {
                    Text(listName)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.6))
                }
            }
        }
    }

    private var priorityColor: Color {
        switch priority {
        case .none: .clear
        case .low: .blue
        case .medium: .yellow
        case .high: .orange
        case .urgent: .red
        }
    }
}
