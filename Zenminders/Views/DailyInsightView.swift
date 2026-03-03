//
//  DailyInsightView.swift
//  Zenminders
//
//  Created by Caleb on 2026-03-03.
//

import EventKit
import FoundationModels
import SwiftUI

struct DailyInsightView: View {
	let store: ReminderStore
	
	private var model: SystemLanguageModel { .default }
	
	private var todayReminders: [EKReminder] { store.todayReminders }
	private var allReminders: [EKReminder] { store.reminders }
	
	@State private var insightText: String?
	@State private var isLoading = true
	@State private var isUnavailable = false
	@State private var errorMessage: String?
	@State private var hasGenerated = false
	
	var body: some View {
		VStack {
			if isUnavailable {
				EmptyView()
			} else if isLoading {
				HStack(spacing: 8) {
					ProgressView()
						.tint(.white.opacity(0.7))
					Text("Thinking...")
						.font(.subheadline)
						.foregroundStyle(.white.opacity(0.5))
				}
				.frame(maxWidth: .infinity, alignment: .leading)
				.padding()
			} else if let errorMessage {
				HStack {
					Text(errorMessage)
						.font(.caption)
						.foregroundStyle(.red.opacity(0.7))
						.frame(maxWidth: .infinity, alignment: .leading)
					
					// Refresh button for error state
					Button {
						Task { await generateInsight(forceRefresh: true) }
					} label: {
						Image(systemName: "arrow.clockwise")
							.foregroundStyle(.red.opacity(0.7))
							.padding(4)
					}
				}
				.padding()
			} else if let insightText {
				HStack(alignment: .top, spacing: 12) {
					Text(insightText)
						.font(.subheadline)
						.foregroundStyle(.white.opacity(0.85))
						.frame(maxWidth: .infinity, alignment: .leading)
					
					// Refresh button for success state
					Button {
						Task { await generateInsight(forceRefresh: true) }
					} label: {
						Image(systemName: "arrow.clockwise")
							.font(.system(size: 14, weight: .semibold))
							.foregroundStyle(.white.opacity(0.6))
							.padding(6)
							.background(.white.opacity(0.1), in: Circle())
					}
					.buttonStyle(.plain) // Prevents the whole row from acting as a button if placed in a List
				}
				.padding()
				.background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
				.padding(.horizontal)
			}
		}
		.onChange(of: allReminders.count) {
			// Re-generate once reminders have been fetched
			if !hasGenerated {
				Task { await generateInsight() }
			}
		}
		.task {
			// Wait briefly for reminders to load before generating
			try? await Task.sleep(for: .milliseconds(500))
			await generateInsight()
		}
	}
	
	// UPDATE: Added forceRefresh parameter to bypass the guard and reset states
	private func generateInsight(forceRefresh: Bool = false) async {
		if forceRefresh {
			hasGenerated = false
			isLoading = true
			errorMessage = nil
			insightText = nil
		}
		
		guard !hasGenerated else { return }
		
		let availability = model.availability
		print("[DailyInsight] Availability: \(availability)")
		
		guard case .available = availability else {
			print("[DailyInsight] Model unavailable: \(availability)")
			isLoading = false
			isUnavailable = true
			return
		}
		
		let today = todayReminders
		let all = allReminders
		print("[DailyInsight] Today: \(today.count), All: \(all.count)")
		
		let instructions = """
				You are a calm, friendly mindfulness assistant for a reminders app. \
				When analyzing tasks, your rule is to prioritize urgency (time-sensitive tasks)(TIMES AT 12:00AM are considered All Day Events, NOT MIDNIGHT) first, \
				followed by precedence (high priority tasks). \
				Keep responses to 2-3 short sentences. Be warm but concise. \
				Do not use emojis. Do not use quotation marks.
				"""
		
		let prompt: String
		if today.isEmpty && all.isEmpty {
			prompt = "The user has no reminders at all. Give a brief encouraging message to enjoy their day."
		} else if today.isEmpty {
			let allList = all.prefix(10).map { "- \($0.title ?? "Untitled")" }.joined(separator: "\n")
			prompt = """
						The user has no reminders due today, but has \(all.count) reminders overall including:
						\(allList)
						Briefly note they have a clear day today. If any upcoming tasks have high priority, gently remind them, then give brief encouragement.
						"""
		} else {
			let reminderList = today.map { reminder -> String in
				let title = reminder.title ?? "Untitled"
				let priority = ReminderPriority(rawPriority: reminder.priority)
				let priorityLabel = priority != .none ? " (\(priority.label) priority)" : ""
				
				var timeLabel = ""
				if let dueDate = reminder.dueDateComponents?.date {
					let formatter = DateFormatter()
					formatter.timeStyle = .short
					timeLabel = " [Due at \(formatter.string(from: dueDate))]"
				}
				
				return "- \(title)\(priorityLabel)\(timeLabel)"
			}.joined(separator: "\n")
			
			prompt = """
						Here are the user's reminders due today:
						\(reminderList)
						
						Based on the list above, summarize their day by focusing FIRST on the most urgent tasks (based on upcoming due times) (TIMES AT 12:00AM are considered All Day Events, NOT MIDNIGHT). \
						THEN, draw attention to tasks with the highest precedence (priority level). \
						Finally, summarize the rest of the workload and end with brief encouragement.
						"""
		}
		
		print("[DailyInsight] Sending prompt...")
		
		do {
			let session = LanguageModelSession(instructions: instructions)
			let response = try await session.respond(to: prompt)
			print("[DailyInsight] Response: \(response.content)")
			hasGenerated = true
			insightText = response.content
			isLoading = false
		} catch {
			print("[DailyInsight] Error: \(error)")
			hasGenerated = true
			isLoading = false
			errorMessage = "Could not generate insight: \(error.localizedDescription)"
		}
	}
}
