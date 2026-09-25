//
//  OpenRagebaitAppIntent.swift
//  RagebaitClock
//
//  A Live Activity intent attached to crazy-mode alarms. When the user taps a
//  button on the alarm's Lock Screen / Dynamic Island presentation, this
//  launches the app so it can take over with the wake-up mission. The alarm's
//  actual silencing is handled by the system + our re-arm logic.
//

import AppIntents

struct OpenRagebaitAppIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Open RagebaitClock"

    /// Bring the app to the foreground when the button is tapped.
    static let openAppWhenRun = true

    init() {}

    func perform() async throws -> some IntentResult {
        .result()
    }
}
