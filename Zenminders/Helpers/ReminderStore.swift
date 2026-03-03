//
//  ReminderStore.swift
//  Zenminders
//
//  Created by Caleb on 2026-03-03.
//

import EventKit
import Foundation
import UIKit

extension EKReminder: @retroactive Identifiable {
    public var id: String { calendarItemIdentifier }
}

// MARK: - Priority

enum ReminderPriority: CaseIterable, Hashable {
    case none
    case low
    case medium
    case high
    case urgent

    var intValue: Int {
        switch self {
        case .none: 0
        case .low: 9
        case .medium: 5
        case .high: 2
        case .urgent: 1
        }
    }

    var label: String {
        switch self {
        case .none: "None"
        case .low: "Low"
        case .medium: "Medium"
        case .high: "High"
        case .urgent: "Urgent"
        }
    }

    init(rawPriority: Int) {
        switch rawPriority {
        case 0: self = .none
        case 1: self = .urgent
        case 2...4: self = .high
        case 5: self = .medium
        case 6...9: self = .low
        default: self = .none
        }
    }
}

// MARK: - Location helpers

extension EKReminder {
    var locationAlarm: EKAlarm? {
        alarms?.first { $0.structuredLocation != nil && $0.proximity != .none }
    }

    var locationName: String? {
        locationAlarm?.structuredLocation?.title
    }
}

// MARK: - Store

@Observable
final class ReminderStore {
    private(set) var reminders: [EKReminder] = []
    private(set) var authorizationDenied = false

    let eventStore = EKEventStore()

    // MARK: - Filtered lists

    var todayReminders: [EKReminder] {
        let calendar = Calendar.current
        return reminders.filter { reminder in
            guard !reminder.isCompleted,
                  let dueDateComponents = reminder.dueDateComponents,
                  let dueDate = calendar.date(from: dueDateComponents) else {
                return false
            }
            return calendar.isDateInToday(dueDate)
        }
    }

    var flaggedReminders: [EKReminder] {
        reminders.filter { $0.priority > 0 }
    }

    // MARK: - Fetch

    func fetchReminders() async {
        do {
            let granted = try await eventStore.requestFullAccessToReminders()
            guard granted else {
                authorizationDenied = true
                return
            }

            let predicate = eventStore.predicateForReminders(in: nil)
            let fetched = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<[EKReminder], Error>) in
                eventStore.fetchReminders(matching: predicate) { result in
                    continuation.resume(returning: result ?? [])
                }
            }
            reminders = fetched
        } catch {
            authorizationDenied = true
        }
    }

    // MARK: - Toggle completion

    func toggleCompletion(_ reminder: EKReminder) {
        reminder.isCompleted.toggle()
        do {
            try eventStore.save(reminder, commit: true)
        } catch {
            reminder.isCompleted.toggle()
        }
        Task { await fetchReminders() }
    }

    // MARK: - Delete

    func delete(_ reminder: EKReminder) {
        // Also remove stored image
        removeImage(for: reminder.calendarItemIdentifier)
        do {
            try eventStore.remove(reminder, commit: true)
        } catch {
            // Silently fail
        }
        Task { await fetchReminders() }
    }

    // MARK: - Save (add or edit)

    func save(
        title: String,
        notes: String?,
        dueDate: Date?,
        priority: ReminderPriority,
        calendar: EKCalendar?,
        locationName: String?,
        proximity: EKAlarmProximity,
        existing: EKReminder?
    ) {
        let reminder = existing ?? EKReminder(eventStore: eventStore)

        reminder.calendar = calendar ?? eventStore.defaultCalendarForNewReminders()
        reminder.title = title
        reminder.notes = notes

        if let dueDate {
            reminder.dueDateComponents = Calendar.current.dateComponents(
                [.year, .month, .day, .hour, .minute],
                from: dueDate
            )
        } else {
            reminder.dueDateComponents = nil
        }

        reminder.priority = priority.intValue

        // Handle location alarm
        if let existingAlarm = reminder.locationAlarm {
            reminder.removeAlarm(existingAlarm)
        }

        if let locationName, !locationName.isEmpty {
            let structuredLocation = EKStructuredLocation(title: locationName)
            structuredLocation.radius = 100 // default 100m radius
            let alarm = EKAlarm(relativeOffset: 0)
            alarm.structuredLocation = structuredLocation
            alarm.proximity = proximity
            reminder.addAlarm(alarm)
        }

        do {
            try eventStore.save(reminder, commit: true)
        } catch {
            // Silently fail
        }
        Task { await fetchReminders() }
    }

    // MARK: - Image storage

    private var imagesDirectory: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent("ReminderImages", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    func saveImage(_ image: UIImage, for reminderID: String) {
        guard let data = image.jpegData(compressionQuality: 0.7) else { return }
        let url = imagesDirectory.appendingPathComponent("\(reminderID).jpg")
        try? data.write(to: url)
    }

    func loadImage(for reminderID: String) -> UIImage? {
        let url = imagesDirectory.appendingPathComponent("\(reminderID).jpg")
        guard let data = try? Data(contentsOf: url) else { return nil }
        return UIImage(data: data)
    }

    func removeImage(for reminderID: String) {
        let url = imagesDirectory.appendingPathComponent("\(reminderID).jpg")
        try? FileManager.default.removeItem(at: url)
    }
}
