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

    /// Set to true when the user has denied alarm authorization, so the UI
    /// can explain why alarms won't ring.
    var authorizationDenied = false

    /// The id of a crazy-mode alarm that is currently firing, if any. When set,
    /// the app takes over the screen with the wake-up mission.
    private(set) var alertingCrazyAlarmID: UUID?

    /// True while the user is previewing crazy mode from the alarm list.
    private(set) var isPreviewingCrazyMode = false

    /// Whether the full-screen crazy-mode takeover should be shown.
    var shouldShowCrazyMode: Bool {
        alertingCrazyAlarmID != nil || isPreviewingCrazyMode
    }

    private let manager = AlarmManager.shared
    private let defaultsKey = "wake_alarms"
    private var observationTask: Task<Void, Never>?

    /// Crazy alarms that were alerting on the previous update, so we can detect
    /// when one stops ringing.
    private var previouslyAlertingCrazy: Set<UUID> = []

    /// Crazy alarms whose mission was just solved, so stopping them is allowed
    /// and doesn't trigger a re-arm.
    private var solvedAlarmIDs: Set<UUID> = []

    /// How soon a stopped-but-unsolved crazy alarm comes back.
    private let reArmDelay: TimeInterval = 1

    init() {
        load()
        observeAlarmUpdates()
    }

    // MARK: - Crazy mode

    /// Shows crazy mode immediately for testing, without waiting for an alarm.
    func startCrazyModePreview() {
        isPreviewingCrazyMode = true
    }

    /// Called when the mission is solved: stops the real alarm (if any) and
    /// clears any preview. Marks the alarm as solved first so it isn't re-armed,
    /// and restores the weekly schedule for repeating alarms.
    func dismissCrazyMode() {
        if let id = alertingCrazyAlarmID {
            solvedAlarmIDs.insert(id)
            try? manager.stop(id: id)
            alertingCrazyAlarmID = nil

            // A repeating alarm may have been overwritten by a re-arm countdown,
            // so re-establish its normal weekly schedule for future days.
            if let alarm = alarms.first(where: { $0.id == id }), !alarm.repeatDays.isEmpty {
                Task { await schedule(alarm) }
            }
        }
        isPreviewingCrazyMode = false
    }

    /// Re-reads the current alarm states. Call when the app becomes active so a
    /// crazy alarm that fired while backgrounded takes over on return.
    func refreshAlertingState() {
        updateAlerting((try? manager.alarms) ?? [])
    }

    private func observeAlarmUpdates() {
        observationTask = Task { [self] in
            for await alarms in manager.alarmUpdates {
                updateAlerting(alarms)
            }
        }
    }

    /// Tracks which crazy alarms are firing, drives the takeover, and re-arms
    /// any crazy alarm that stopped ringing without its mission being solved.
    private func updateAlerting(_ incoming: [Alarm]) {
        let crazyIDs = Set(alarms.filter(\.isCrazyMode).map(\.id))
        let alertingCrazy = Set(
            incoming.filter { crazyIDs.contains($0.id) && isAlerting($0) }.map(\.id)
        )

        // Any crazy alarm that was ringing and now isn't: either it was solved
        // (allowed) or the user silenced it with the system Stop (re-arm it).
        for id in previouslyAlertingCrazy where !alertingCrazy.contains(id) {
            if solvedAlarmIDs.remove(id) != nil { continue }
            if let alarm = alarms.first(where: { $0.id == id }) {
                Task { await reArm(alarm) }
            }
        }

        previouslyAlertingCrazy = alertingCrazy
        alertingCrazyAlarmID = alertingCrazy.first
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
            authorizationDenied = true
            return false
        case .notDetermined:
            do {
                let state = try await manager.requestAuthorization()
                authorizationDenied = (state == .denied)
                return state == .authorized
            } catch {
                print("AlarmKit authorization failed: \(error)")
                return false
            }
        @unknown default:
            return false
        }
    }

    /// Builds an AlarmKit configuration for the given alarm and schedules it.
    private func schedule(_ alarm: WakeAlarm) async {
        guard await ensureAuthorized() else { return }

        let time = Alarm.Schedule.Relative.Time(hour: alarm.hour, minute: alarm.minute)
        let recurrence: Alarm.Schedule.Relative.Recurrence = alarm.repeatDays.isEmpty
            ? .never
            : .weekly(alarm.repeatDays.sorted().map(Self.weekday(from:)))
        let schedule = Alarm.Schedule.relative(.init(time: time, repeats: recurrence))

        let configuration = AlarmManager.AlarmConfiguration.alarm(
            schedule: schedule,
            attributes: attributes(for: alarm),
            sound: alertSound(for: alarm.sound)
        )

        do {
            _ = try await manager.schedule(id: alarm.id, configuration: configuration)
        } catch {
            print("Failed to schedule alarm \(alarm.id): \(error)")
        }
    }

    /// Re-fires a crazy alarm shortly after it was silenced without solving the
    /// mission, using a brief countdown so it "keeps coming back".
    private func reArm(_ alarm: WakeAlarm) async {
        guard alarm.isCrazyMode, await ensureAuthorized() else { return }

        let countdown = Alarm.CountdownDuration(preAlert: reArmDelay, postAlert: nil)
        let configuration = AlarmManager.AlarmConfiguration(
            countdownDuration: countdown,
            schedule: nil,
            attributes: attributes(for: alarm),
            sound: alertSound(for: alarm.sound)
        )

        do {
            _ = try await manager.schedule(id: alarm.id, configuration: configuration)
        } catch {
            print("Failed to re-arm alarm \(alarm.id): \(error)")
        }
    }

    /// Builds the AlarmKit presentation attributes for an alarm.
    private func attributes(for alarm: WakeAlarm) -> AlarmAttributes<RagebaitAlarmMetadata> {
        let title = alarm.label.isEmpty ? "Wake up!" : alarm.label
        let alert = AlarmPresentation.Alert(title: LocalizedStringResource(stringLiteral: title))
        let presentation = AlarmPresentation(alert: alert)
        return AlarmAttributes(
            presentation: presentation,
            metadata: RagebaitAlarmMetadata(isCrazyMode: alarm.isCrazyMode),
            tintColor: Color.accentColor
        )
    }

    /// Cancels a scheduled alarm, ignoring errors for alarms that aren't active.
    private func cancel(_ alarm: WakeAlarm) async {
        try? manager.cancel(id: alarm.id)
    }

    /// Maps our sound choice to an AlarmKit sound. Custom tones need matching
    /// audio files bundled in the app; until those exist we play the system
    /// default so scheduling always succeeds.
    private func alertSound(for sound: AlarmSound) -> AlertConfiguration.AlertSound {
        switch sound {
        case .default:
            return .default
        default:
            // TODO: return .named("\(sound.rawValue).caf") once the audio files ship.
            return .default
        }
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

    private func load() {
        guard
            let data = UserDefaults.standard.data(forKey: defaultsKey),
            let saved = try? JSONDecoder().decode([WakeAlarm].self, from: data)
        else { return }
        alarms = saved
    }
}
