//
//  ReminderFormView.swift
//  Zenminders
//
//  Created by Caleb on 2026-03-03.
//

import EventKit
import PhotosUI
import SwiftUI

struct ReminderFormView: View {
    let store: ReminderStore
    let existing: EKReminder?

    @Environment(\.dismiss) private var dismiss

    @State private var title: String = ""
    @State private var notes: String = ""
    @State private var hasDueDate: Bool = false
    @State private var dueDate: Date = .now
    @State private var priority: ReminderPriority = .none
    @State private var selectedCalendar: EKCalendar?

    // Location
    @State private var hasLocation: Bool = false
    @State private var locationName: String = ""
    @State private var proximity: EKAlarmProximity = .enter

    // Image
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var attachedImage: UIImage?

    private var isEditing: Bool { existing != nil }

    private var reminderCalendars: [EKCalendar] {
        store.eventStore.calendars(for: .reminder)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Title", text: $title)
                    TextField("Notes", text: $notes)
                }

                Section {
                    Picker("List", selection: $selectedCalendar) {
                        ForEach(reminderCalendars, id: \.calendarIdentifier) { calendar in
                            Text(calendar.title).tag(Optional(calendar))
                        }
                    }
                }

                Section {
                    Toggle("Due Date", isOn: $hasDueDate)
                    if hasDueDate {
                        DatePicker(
                            "Date",
                            selection: $dueDate,
                            displayedComponents: [.date, .hourAndMinute]
                        )
                    }
                }

                Section {
                    Picker("Priority", selection: $priority) {
                        ForEach(ReminderPriority.allCases, id: \.self) { p in
                            Text(p.label).tag(p)
                        }
                    }
                }

                Section {
                    Toggle("Location Reminder", isOn: $hasLocation)
                    if hasLocation {
                        TextField("Location Name", text: $locationName)
                        Picker("Trigger", selection: $proximity) {
                            Text("When Arriving").tag(EKAlarmProximity.enter)
                            Text("When Leaving").tag(EKAlarmProximity.leave)
                        }
                    }
                }

                Section("Image") {
                    PhotosPicker(
                        selection: $selectedPhoto,
                        matching: .images
                    ) {
                        Label(
                            attachedImage == nil ? "Attach Image" : "Change Image",
                            systemImage: "photo"
                        )
                    }

                    if let attachedImage {
                        Image(uiImage: attachedImage)
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 200)
                            .clipShape(RoundedRectangle(cornerRadius: 8))

                        Button("Remove Image", role: .destructive) {
                            self.attachedImage = nil
                            selectedPhoto = nil
                        }
                    }
                }
            }
            .navigationTitle(isEditing ? "Edit Reminder" : "New Reminder")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        store.save(
                            title: title,
                            notes: notes.isEmpty ? nil : notes,
                            dueDate: hasDueDate ? dueDate : nil,
                            priority: priority,
                            calendar: selectedCalendar,
                            locationName: hasLocation ? locationName : nil,
                            proximity: hasLocation ? proximity : .none,
                            existing: existing
                        )

                        // Save or remove attached image
                        if let existing {
                            if let attachedImage {
                                store.saveImage(attachedImage, for: existing.calendarItemIdentifier)
                            } else {
                                store.removeImage(for: existing.calendarItemIdentifier)
                            }
                        }
                        // For new reminders, image saving happens after fetch
                        // since we don't have the identifier yet

                        dismiss()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                if let existing {
                    title = existing.title ?? ""
                    notes = existing.notes ?? ""
                    priority = ReminderPriority(rawPriority: existing.priority)
                    selectedCalendar = existing.calendar
                    if let components = existing.dueDateComponents,
                       let date = Calendar.current.date(from: components) {
                        hasDueDate = true
                        dueDate = date
                    }
                    // Load location
                    if let alarm = existing.locationAlarm {
                        hasLocation = true
                        locationName = alarm.structuredLocation?.title ?? ""
                        proximity = alarm.proximity
                    }
                    // Load image
                    attachedImage = store.loadImage(for: existing.calendarItemIdentifier)
                } else {
                    selectedCalendar = store.eventStore.defaultCalendarForNewReminders()
                }
            }
            .onChange(of: selectedPhoto) {
                Task {
                    if let data = try? await selectedPhoto?.loadTransferable(type: Data.self),
                       let image = UIImage(data: data) {
                        attachedImage = image
                    }
                }
            }
        }
    }
}
