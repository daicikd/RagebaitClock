//
//  ContentView.swift
//  RagebaitClock
//
//  Created by Daivik Domadiya on 9/19/26.
//

import SwiftUI

/// The root view of the app. Hosts the four main features as tabs,
/// mirroring the layout of Apple's Clock app with Alarm as the flagship.
struct ContentView: View {
    @Environment(AlarmStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView {
            Tab("World Clock", systemImage: "globe") {
                WorldClockView()
            }

            Tab("Alarms", systemImage: "alarm.fill") {
                AlarmView()
            }

            Tab("Stopwatch", systemImage: "stopwatch.fill") {
                StopwatchView()
            }

            Tab("Timers", systemImage: "timer") {
                TimersView()
            }
        }
        // Crazy mode takes over the whole app; the only way out is finishing
        // the mission. fullScreenCover has no interactive dismissal.
        .fullScreenCover(isPresented: crazyModeBinding) {
            CrazyModeView {
                store.dismissCrazyMode()
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                store.refreshAlertingState()
            }
        }
    }

    private var crazyModeBinding: Binding<Bool> {
        Binding(
            get: { store.shouldShowCrazyMode },
            set: { if !$0 { store.dismissCrazyMode() } }
        )
    }
}

#Preview {
    ContentView()
}
