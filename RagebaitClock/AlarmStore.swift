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

    /// The WakeAlarm whose wake-up mission is still owed. This is SAVED TO DISK
    /// the moment a crazy alarm rings, and only cleared when the mission is
    /// solved — so force-quitting, swiping the app away from the app switcher or
    /// rebooting can't get anyone out of it. While it's set the full-screen
    /// mission covers the whole app, and the alarm can't be switched off,
    /// edited or deleted.
    private(set) var pendingMissionAlarmID: UUID?

    /// True while the user is previewing / practicing crazy mode.
    private(set) var isPreviewingCrazyMode = false

    /// The mission chosen for practice, or nil for a random one.
    private(set) var previewMission: WakeMissionKind?

    /// Whether the full-screen crazy-mode takeover should be shown.
    var shouldShowCrazyMode: Bool {
        pendingMissionAlarmID != nil || isPreviewingCrazyMode
    }

    /// The alarm the user currently owes a mission for, if any.
    var pendingMissionAlarm: WakeAlarm? {
        guard let pendingMissionAlarmID else { return nil }
        return alarms.first { $0.id == pendingMissionAlarmID }
    }

    /// True if this alarm is locked because its mission hasn't been solved.
    func isLocked(_ alarm: WakeAlarm) -> Bool {
        alarm.id == pendingMissionAlarmID
    }

    private let manager = AlarmManager.shared
    private let defaultsKey = "wake_alarms"
    private let scheduledIDsKey = "scheduled_ids"
    private let pendingMissionKey = "pending_mission_alarm_id"
    private let scheduleVersionKey = "schedule_version"
    /// Bump when the way alarms are laid out in AlarmKit changes, so existing
    /// installs get rebuilt once on update.
    private let currentScheduleVersion = 2
    private var observationTask: Task<Void, Never>?
    private var isToppingUp = false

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
        // Before the first frame: if a crazy alarm rang while the app was
        // closed / force-quit and wasn't solved, lock the app straight away.
        checkForOwedMission()
        observeAlarmUpdates()
        Task { await rebuildSchedulesIfNeeded() }
    }

    // MARK: - Crazy mode

    /// Shows crazy mode immediately for testing, without waiting for an alarm.
    func startCrazyModePreview(_ mission: WakeMissionKind? = nil) {
        previewMission = mission
        isPreviewingCrazyMode = true
    }

    /// Leaves practice without counting as solving anything. A real alarm's
    /// mission (if one is owed) stays on screen.
    func endPreview() {
        isPreviewingCrazyMode = false
        previewMission = nil
    }

    /// Called ONLY when the mission is solved. Cancels the whole nag burst,
    /// records the solve, and switches one-time alarms OFF (they stay in the
    /// list as history, toggle off). Repeating alarms stay on and are lined up
    /// for their next day.
    func dismissCrazyMode() {
        if let id = pendingMissionAlarmID {
            setPendingMission(nil)
            if let index = alarms.firstIndex(where: { $0.id == id }) {
                alarms[index].lastMissionCompletedAt = Date()
                if alarms[index].repeatDays.isEmpty {
                    alarms[index].isEnabled = false
                }
                persist()
                let alarm = alarms[index]
                Task {
                    await cancel(alarm)
                    if alarm.isEnabled {
                        // Nags are laid out for the NEXT occurrence only, so
                        // nothing re-fires later this morning.
                        await schedule(alarm)
                    }
                }
            }
        }
        endPreview()
    }

    /// Re-reads the current alarm states. Call when the app becomes active so a
    /// crazy alarm that fired while backgrounded takes over on return.
    func refreshAlertingState() {
        updateAlerting((try? manager.alarms) ?? [])
        checkForOwedMission()
        Task { await topUpNags() }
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

    /// Locks the app into the mission when any alarm from a crazy alarm's
    /// burst is ringing right now.
    private func updateAlerting(_ incoming: [Alarm]) {
        guard pendingMissionAlarmID == nil else { return }
        for alarm in incoming where isAlerting(alarm) {
            if let parent = parentAlarm(forScheduledID: alarm.id), parent.isCrazyMode {
                setPendingMission(parent.id)
                return
            }
        }
    }

    /// The force-quit loophole fix. Even if the app wasn't running when the
    /// alarm rang (and the user hit Stop on the Lock Screen), we know from the
    /// clock that a crazy alarm went off and wasn't solved — so lock the app.
    private func checkForOwedMission() {
        guard pendingMissionAlarmID == nil else { return }
        if let owed = alarms.first(where: { $0.owesMission() }) {
            setPendingMission(owed.id)
        }
    }

    private func setPendingMission(_ id: UUID?) {
        pendingMissionAlarmID = id
        if id != nil {
            // A real alarm always beats practice.
            endPreview()
        }
        if let id {
            UserDefaults.standard.set(id.uuidString, forKey: pendingMissionKey)
        } else {
            UserDefaults.standard.removeObject(forKey: pendingMissionKey)
        }
    }

    private func isAlerting(_ alarm: Alarm) -> Bool {
        if case .alerting = alarm.state { return true }
        return false
    }

    // MARK: - Mutating the alarm list

    /// Adds a new alarm and, if it's enabled, schedules it with AlarmKit.
    func add(_ alarm: WakeAlarm) async {
        var alarm = alarm
        alarm.armedAt = Date()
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
        guard !isLocked(alarms[index]) else { return } // can't edit your way out
        var alarm = alarm
        alarm.armedAt = Date()
        alarm.lastMissionCompletedAt = alarms[index].lastMissionCompletedAt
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
        guard !isLocked(alarm) else { return } // can't delete your way out
        await cancel(alarm)
        alarms.removeAll { $0.id == alarm.id }
        persist()
    }

    /// Turns an alarm on or off, scheduling or cancelling it accordingly.
    func setEnabled(_ isEnabled: Bool, for alarm: WakeAlarm) async {
        guard let index = alarms.firstIndex(where: { $0.id == alarm.id }) else { return }
        guard !isLocked(alarms[index]) else { return } // can't toggle your way out
        alarms[index].isEnabled = isEnabled
        if isEnabled {
            alarms[index].armedAt = Date()
        }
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

    /// Schedules an alarm with AlarmKit: the primary alarm (repeating if the
    /// user picked days) plus, for crazy alarms, a burst of 1-minute nag alarms
    /// for the next occurrence so the OS keeps re-firing until the puzzle is
    /// solved, even if our app never runs.
    private func schedule(_ alarm: WakeAlarm) async {
        guard await ensureAuthorized() else { return }

        let recurrence: Alarm.Schedule.Relative.Recurrence = alarm.repeatDays.isEmpty
            ? .never
            : .weekly(alarm.repeatDays.sorted().map(Self.weekday(from:)))
        let time = Alarm.Schedule.Relative.Time(hour: alarm.hour, minute: alarm.minute)
        let primary = Alarm.Schedule.relative(.init(time: time, repeats: recurrence))

        var scheduled: [String] = []
        if await scheduleOne(id: alarm.id, schedule: primary, for: alarm) {
            scheduled.append(alarm.id.uuidString)
        }
        scheduledIDs[alarm.id.uuidString] = scheduled
        persistScheduledIDs()

        if alarm.isCrazyMode, let next = alarm.nextFireDate() {
            await scheduleNags(for: alarm, after: next)
        }
    }

    /// Adds one-off nag alarms at +1, +2 … +60 minutes after `occurrence`.
    /// They're fixed dates (not repeating), so solving the puzzle and
    /// rescheduling can never make a leftover nag ring again the same morning.
    private func scheduleNags(for alarm: WakeAlarm, after occurrence: Date) async {
        var ids = scheduledIDs[alarm.id.uuidString] ?? []
        let now = Date()
        for offset in 1...crazyNagCount {
            let date = occurrence.addingTimeInterval(TimeInterval(offset * 60))
            guard date > now else { continue }
            let id = UUID()
            guard await scheduleOne(id: id, schedule: .fixed(date), for: alarm) else {
                break // e.g. hit the system alarm limit — keep whatever scheduled.
            }
            ids.append(id.uuidString)
        }
        scheduledIDs[alarm.id.uuidString] = ids
        persistScheduledIDs()
    }

    private func scheduleOne(id: UUID, schedule: Alarm.Schedule, for alarm: WakeAlarm) async -> Bool {
        let openIntent: OpenRagebaitAppIntent? = alarm.isCrazyMode ? OpenRagebaitAppIntent() : nil
        let configuration = AlarmManager.AlarmConfiguration.alarm(
            schedule: schedule,
            attributes: attributes(for: alarm),
            stopIntent: openIntent,
            secondaryIntent: openIntent,
            sound: alarm.sound.alertSound
        )
        do {
            _ = try await manager.schedule(id: id, configuration: configuration)
            return true
        } catch {
            print("Failed to schedule alarm \(id): \(error)")
            return false
        }
    }

    /// Makes sure every armed crazy alarm still has its nag burst queued.
    /// Repeating alarms only get nags for one occurrence at a time, so this
    /// refills them (on launch / return to the app). If a mission is owed
    /// right now, it also refills the rest of THIS morning's nags.
    private func topUpNags() async {
        // Launch and "app became active" can both call this; don't double-book.
        guard !isToppingUp else { return }
        isToppingUp = true
        defer { isToppingUp = false }

        let live = Set(((try? manager.alarms) ?? []).map(\.id.uuidString))
        for alarm in alarms where alarm.isEnabled && alarm.isCrazyMode {
            let ids = scheduledIDs[alarm.id.uuidString] ?? []
            let liveNags = ids.filter { $0 != alarm.id.uuidString && live.contains($0) }
            guard liveNags.isEmpty else { continue }

            // Forget nags that already fired, keep the primary.
            scheduledIDs[alarm.id.uuidString] = ids.filter { $0 == alarm.id.uuidString }
            if isLocked(alarm), let fired = alarm.mostRecentFireDate() {
                await scheduleNags(for: alarm, after: fired)
            } else if let next = alarm.nextFireDate() {
                await scheduleNags(for: alarm, after: next)
            }
        }
    }

    /// One-time migration: older versions scheduled nags as repeating alarms,
    /// which could re-ring after the puzzle was solved. Rebuild everything once.
    private func rebuildSchedulesIfNeeded() async {
        let defaults = UserDefaults.standard
        guard defaults.integer(forKey: scheduleVersionKey) < currentScheduleVersion else {
            await topUpNags()
            return
        }
        // Leave an alarm that's mid-mission alone — solving it rebuilds it.
        for alarm in alarms where !isLocked(alarm) {
            await cancel(alarm)
            if alarm.isEnabled {
                await schedule(alarm)
            }
        }
        defaults.set(currentScheduleVersion, forKey: scheduleVersionKey)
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
        if let saved = UserDefaults.standard.string(forKey: pendingMissionKey),
           let id = UUID(uuidString: saved),
           alarms.contains(where: { $0.id == id }) {
            pendingMissionAlarmID = id
        }
        // Store the new armedAt / solve fields for alarms saved by older versions.
        persist()
    }
}
