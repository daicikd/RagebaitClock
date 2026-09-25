//
//  AlarmStore.swift
//  RagebaitClock
//
//  The single source of truth for the user's alarms. It persists the list
//  locally and mirrors enabled alarms into AlarmKit (scheduling / cancelling)
//  so they actually ring. The whole module defaults to @MainActor isolation,
//  so this class is main-actor bound.
//

import ActivityKit
import AlarmKit
import Foundation
import SwiftUI

@Observable
final class AlarmStore {
    /// All alarms the user has created, newest changes persisted to disk.
    private(set) var alarms: [WakeAlarm] = []

    /// The crazy-mode alarm driving the current takeover. It stays set for the
    /// whole session — even while a re-arm countdown is mid-flight — and is only
    /// cleared when the mission is solved.
    private(set) var crazySessionAlarmID: UUID?

    /// True while the user is previewing crazy mode from the alarm list.
    private(set) var isPreviewingCrazyMode = false

    /// Whether the full-screen crazy-mode takeover should be shown.
    var shouldShowCrazyMode: Bool {
        crazySessionAlarmID != nil || isPreviewingCrazyMode
    }

    private let manager = AlarmManager.shared
    private let defaultsKey = "wake_alarms"
    private let scheduledIDsKey = "scheduled_ids"
    private var observationTask: Task<Void, Never>?

    /// AlarmKit ids scheduled for each WakeAlarm — its primary plus, for crazy
    /// alarms, a burst of 1-minute "nag" alarms. Persisted so we can cancel the
    /// whole burst later. Keyed/valued by UUID strings.
    private var scheduledIDs: [String: [String]] = [:]

    /// How many nag alarms follow the primary for a crazy alarm. The OS fires a
    /// fresh alarm each minute (surviving backgrounding / force-quit) until the
    /// mission is solved — roughly this many minutes of relentless ringing.
    /// Capped at ~1 hour so a single alarm doesn't exhaust AlarmKit's shared
    /// alarm budget and block other alarms/timers; scheduling stops gracefully
    /// if the system limit is hit sooner.
    private let crazyNagCount = 60

    init() {
        load()
        observeAlarmUpdates()
    }

    // MARK: - Crazy mode

    /// Shows crazy mode immediately for testing, without waiting for an alarm.
    func startCrazyModePreview() {
        isPreviewingCrazyMode = true
    }

    /// Called when the mission is solved: cancels the entire nag burst so no
    /// further alarms fire this occurrence, and (for repeating alarms) rebuilds
    /// the burst for the next occurrence.
    func dismissCrazyMode() {
        if let alertingID = crazySessionAlarmID {
            crazySessionAlarmID = nil
            if let parent = parentAlarm(forScheduledID: alertingID) {
                Task {
                    await cancel(parent)
                    if parent.isEnabled && !parent.repeatDays.isEmpty {
                        await schedule(parent)
                    }
                }
            } else {
                try? manager.cancel(id: alertingID)
            }
        }
        isPreviewingCrazyMode = false
    }

    /// Re-reads the current alarm states. Call when the app becomes active so a
    /// crazy alarm that fired while backgrounded takes over on return.
    func refreshAlertingState() {
        updateAlerting((try? manager.alarms) ?? [])
    }

    /// The WakeAlarm that owns a given AlarmKit id (its primary or a nag).
    private func parentAlarm(forScheduledID id: UUID) -> WakeAlarm? {
        alarms.first { alarm in
            alarm.id == id || (scheduledIDs[alarm.id.uuidString]?.contains(id.uuidString) ?? false)
        }
    }

    private func observeAlarmUpdates() {
        observationTask = Task { [self] in
            for await alarms in manager.alarmUpdates {
                updateAlerting(alarms)
            }
        }
    }

    /// Starts (or continues) the crazy takeover when any alarm from a crazy
    /// alarm's nag burst is firing. The session id stays set until the mission
    /// is solved, so the takeover doesn't flicker between nags.
    private func updateAlerting(_ incoming: [Alarm]) {
        let crazyIDs = crazyAlarmKitIDs()
        if let alertingID = incoming.first(where: { crazyIDs.contains($0.id) && isAlerting($0) })?.id {
            crazySessionAlarmID = alertingID
        }
    }

    /// Every AlarmKit id belonging to a crazy alarm (primary + nag burst).
    private func crazyAlarmKitIDs() -> Set<UUID> {
        var ids = Set<UUID>()
        for alarm in alarms where alarm.isCrazyMode {
            if let list = scheduledIDs[alarm.id.uuidString] {
                for string in list { if let id = UUID(uuidString: string) { ids.insert(id) } }
            } else {
                ids.insert(alarm.id)
            }
        }
        return ids
    }

    private func isAlerting(_ alarm: Alarm) -> Bool {
        if case .alerting = alarm.state { return true }
        return false
    }

    // MARK: - Mutating the alarm list

    /// Adds a new alarm and, if it's enabled, schedules it with AlarmKit.
    func add(_ alarm: WakeAlarm) async {
        alarms.append(alarm)
        persist()
        if alarm.isEnabled {
            await schedule(alarm)
        }
    }

    /// Replaces an existing alarm with edited values and reschedules it so
    /// AlarmKit reflects the new time, label, or repeat schedule.
    func update(_ alarm: WakeAlarm) async {
        guard let index = alarms.firstIndex(where: { $0.id == alarm.id }) else { return }
        alarms[index] = alarm
        persist()

        // Rebuild the AlarmKit schedule from scratch.
        await cancel(alarm)
        if alarm.isEnabled {
            await schedule(alarm)
        }
    }

    /// Deletes an alarm and cancels any scheduled instance.
    func delete(_ alarm: WakeAlarm) async {
        await cancel(alarm)
        alarms.removeAll { $0.id == alarm.id }
        persist()
    }

    /// Turns an alarm on or off, scheduling or cancelling it accordingly.
    func setEnabled(_ isEnabled: Bool, for alarm: WakeAlarm) async {
        guard let index = alarms.firstIndex(where: { $0.id == alarm.id }) else { return }
        alarms[index].isEnabled = isEnabled
        persist()

        if isEnabled {
            await schedule(alarms[index])
        } else {
            await cancel(alarms[index])
        }
    }

    // MARK: - AlarmKit bridging

    /// Requests authorization if needed. Returns true when we're allowed to
    /// schedule alarms.
    private func ensureAuthorized() async -> Bool {
        switch manager.authorizationState {
        case .authorized:
            return true
        case .denied:
            return false
        case .notDetermined:
            do {
                return try await manager.requestAuthorization() == .authorized
            } catch {
                print("AlarmKit authorization failed: \(error)")
                return false
            }
        @unknown default:
            return false
        }
    }

    /// Schedules an alarm with AlarmKit. Crazy alarms also get a burst of
    /// 1-minute nag alarms so the OS keeps re-firing until the puzzle is solved,
    /// even if our app never runs.
    private func schedule(_ alarm: WakeAlarm) async {
        guard await ensureAuthorized() else { return }

        let recurrence: Alarm.Schedule.Relative.Recurrence = alarm.repeatDays.isEmpty
            ? .never
            : .weekly(alarm.repeatDays.sorted().map(Self.weekday(from:)))

        let openIntent: OpenRagebaitAppIntent? = alarm.isCrazyMode ? OpenRagebaitAppIntent() : nil
        let attrs = attributes(for: alarm)
        let sound = alarm.sound.alertSound
        let nagCount = alarm.isCrazyMode ? crazyNagCount : 0

        var scheduled: [String] = []
        for offset in 0...nagCount {
            let total = ((alarm.hour * 60 + alarm.minute + offset) % 1440 + 1440) % 1440
            let time = Alarm.Schedule.Relative.Time(hour: total / 60, minute: total % 60)
            let relativeSchedule = Alarm.Schedule.relative(.init(time: time, repeats: recurrence))
            let id = offset == 0 ? alarm.id : UUID()
            let configuration = AlarmManager.AlarmConfiguration.alarm(
                schedule: relativeSchedule,
                attributes: attrs,
                stopIntent: openIntent,
                secondaryIntent: openIntent,
                sound: sound
            )
            do {
                _ = try await manager.schedule(id: id, configuration: configuration)
                scheduled.append(id.uuidString)
            } catch {
                print("Failed to schedule alarm \(id) (nag \(offset)): \(error)")
                break // e.g. hit the alarm limit — keep whatever scheduled.
            }
        }

        scheduledIDs[alarm.id.uuidString] = scheduled
        persistScheduledIDs()
    }

    /// Builds the AlarmKit presentation attributes for an alarm. Crazy alarms
    /// get an "Open" button so the Lock Screen / Dynamic Island can launch the
    /// app into the wake-up mission.
    private func attributes(for alarm: WakeAlarm) -> AlarmAttributes<RagebaitAlarmMetadata> {
        let title = alarm.label.isEmpty ? "Wake up!" : alarm.label
        let alert: AlarmPresentation.Alert
        if alarm.isCrazyMode {
            let openButton = AlarmButton(
                text: "Open",
                textColor: .white,
                systemImageName: "arrow.up.forward.app.fill"
            )
            alert = AlarmPresentation.Alert(
                title: LocalizedStringResource(stringLiteral: title),
                secondaryButton: openButton,
                secondaryButtonBehavior: .custom
            )
        } else {
            alert = AlarmPresentation.Alert(title: LocalizedStringResource(stringLiteral: title))
        }

        let presentation = AlarmPresentation(alert: alert)
        return AlarmAttributes(
            presentation: presentation,
            metadata: RagebaitAlarmMetadata(isCrazyMode: alarm.isCrazyMode),
            tintColor: alarm.isCrazyMode ? Color.orange : Color.accentColor
        )
    }

    /// Cancels every AlarmKit alarm scheduled for a WakeAlarm (primary + nags).
    private func cancel(_ alarm: WakeAlarm) async {
        let ids = scheduledIDs[alarm.id.uuidString]?.compactMap(UUID.init(uuidString:)) ?? [alarm.id]
        for id in ids {
            try? manager.cancel(id: id)
        }
        scheduledIDs[alarm.id.uuidString] = nil
        persistScheduledIDs()
    }

    /// Maps our 1 = Sunday ... 7 = Saturday convention to `Locale.Weekday`.
    private static func weekday(from value: Int) -> Locale.Weekday {
        switch value {
        case 1: .sunday
        case 2: .monday
        case 3: .tuesday
        case 4: .wednesday
        case 5: .thursday
        case 6: .friday
        default: .saturday
        }
    }

    // MARK: - Persistence

    private func persist() {
        guard let data = try? JSONEncoder().encode(alarms) else { return }
        UserDefaults.standard.set(data, forKey: defaultsKey)
    }

    private func persistScheduledIDs() {
        UserDefaults.standard.set(scheduledIDs, forKey: scheduledIDsKey)
    }

    private func load() {
        if let data = UserDefaults.standard.data(forKey: defaultsKey),
           let saved = try? JSONDecoder().decode([WakeAlarm].self, from: data) {
            alarms = saved
        }
        scheduledIDs = (UserDefaults.standard.dictionary(forKey: scheduledIDsKey) as? [String: [String]]) ?? [:]
    }
}
