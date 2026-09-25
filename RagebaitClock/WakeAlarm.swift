//
//  WakeAlarm.swift
//  RagebaitClock
//
//  The app's own model for an alarm the user has created. This is what we
//  persist and show in the UI. When an alarm is enabled we mirror it into
//  AlarmKit using the same `id`, so we can schedule and cancel it there.
//

import Foundation

struct WakeAlarm: Identifiable, Codable, Equatable {
    /// Shared identifier between our model and the AlarmKit alarm.
    let id: UUID

    /// Hour in 24-hour form (0...23).
    var hour: Int

    /// Minute (0...59).
    var minute: Int

    /// Optional user-facing name, e.g. "Work".
    var label: String

    /// Days of the week the alarm repeats, expressed as 1 = Sunday ... 7 = Saturday.
    /// An empty set means the alarm fires once and does not repeat.
    var repeatDays: Set<Int>

    /// Whether the alarm is currently armed.
    var isEnabled: Bool

    /// When true, dismissing the alarm requires completing a wake-up mission.
    var isCrazyMode: Bool

    /// The sound played when the alarm fires.
    var sound: AlarmSound

    init(
        id: UUID = UUID(),
        hour: Int,
        minute: Int,
        label: String = "",
        repeatDays: Set<Int> = [],
        isEnabled: Bool = true,
        isCrazyMode: Bool = false,
        sound: AlarmSound = .default
    ) {
        self.id = id
        self.hour = hour
        self.minute = minute
        self.label = label
        self.repeatDays = repeatDays
        self.isEnabled = isEnabled
        self.isCrazyMode = isCrazyMode
        self.sound = sound
    }

    // Custom decoding so alarms saved before `sound` existed still load.
    private enum CodingKeys: String, CodingKey {
        case id, hour, minute, label, repeatDays, isEnabled, isCrazyMode, sound
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        hour = try container.decode(Int.self, forKey: .hour)
        minute = try container.decode(Int.self, forKey: .minute)
        label = try container.decode(String.self, forKey: .label)
        repeatDays = try container.decode(Set<Int>.self, forKey: .repeatDays)
        isEnabled = try container.decode(Bool.self, forKey: .isEnabled)
        isCrazyMode = try container.decode(Bool.self, forKey: .isCrazyMode)
        sound = try container.decodeIfPresent(AlarmSound.self, forKey: .sound) ?? .default
    }
}

extension WakeAlarm {
    /// The alarm time rendered as a `Date` today, used for formatting.
    var displayDate: Date {
        Calendar.current.date(
            bySettingHour: hour,
            minute: minute,
            second: 0,
            of: Date()
        ) ?? Date()
    }

    /// The next date this alarm will fire, or nil if it's disabled. Used to
    /// order the list by which alarm rings soonest.
    func nextFireDate(after now: Date = Date(), calendar: Calendar = .current) -> Date? {
        guard isEnabled else { return nil }

        let base = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: now) ?? now

        if repeatDays.isEmpty {
            // One-shot: today if the time is still ahead, otherwise tomorrow.
            return base > now ? base : calendar.date(byAdding: .day, value: 1, to: base)
        }

        // Repeating: the nearest upcoming day whose weekday is selected.
        // Calendar weekdays are 1 = Sunday ... 7 = Saturday, matching repeatDays.
        for offset in 0...7 {
            guard
                let day = calendar.date(byAdding: .day, value: offset, to: base),
                day > now,
                repeatDays.contains(calendar.component(.weekday, from: day))
            else { continue }
            return day
        }
        return nil
    }

    /// A short human-readable summary of the repeat schedule.
    var repeatDescription: String {
        if repeatDays.isEmpty {
            return "Never"
        }
        if repeatDays == Set(1...7) {
            return "Every day"
        }
        // Weekdays are Monday(2) ... Friday(6).
        if repeatDays == Set(2...6) {
            return "Weekdays"
        }
        if repeatDays == [1, 7] {
            return "Weekends"
        }

        let symbols = Calendar.current.shortWeekdaySymbols // index 0 == Sunday
        return repeatDays
            .sorted()
            .map { symbols[$0 - 1] }
            .joined(separator: " ")
    }
}
