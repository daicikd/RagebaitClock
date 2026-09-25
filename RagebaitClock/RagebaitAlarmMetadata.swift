//
//  RagebaitAlarmMetadata.swift
//  RagebaitClock
//
//  Custom metadata attached to every alarm we schedule with AlarmKit.
//  AlarmKit hands this back to our widget extension so it can render the
//  Lock Screen / Dynamic Island presentation. For now it carries whether
//  the alarm is a "crazy mode" alarm.
//

import AlarmKit

struct RagebaitAlarmMetadata: AlarmMetadata {
    /// Whether dismissing this alarm requires a wake-up mission.
    var isCrazyMode: Bool = false

    /// True when this is a countdown timer rather than a wake-up alarm, so the
    /// widget can show a timer icon and live countdown.
    var isTimer: Bool = false
}
