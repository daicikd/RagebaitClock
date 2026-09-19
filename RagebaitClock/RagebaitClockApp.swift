//
//  RagebaitClockApp.swift
//  RagebaitClock
//
//  Created by Daivik Domadiya on 9/19/26.
//

import SwiftUI

@main
struct RagebaitClockApp: App {
    /// The shared alarm store, injected into the view hierarchy so any screen
    /// can read or modify the user's alarms.
    @State private var alarmStore = AlarmStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(alarmStore)
        }
    }
}
