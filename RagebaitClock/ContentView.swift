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
            // Practice is silent and can be quit; a real ring keeps blaring
            // in-app and has no way out but the mission.
            let isPractice = store.isPreviewingCrazyMode && store.pendingMissionAlarmID == nil
            CrazyModeView(
                sound: isPractice ? nil : store.pendingMissionAlarm?.sound,
                mission: isPractice ? store.previewMission : nil,
                onQuit: isPractice ? { store.endPreview() } : nil
            ) {
                store.dismissCrazyMode()
            }
            // A real alarm arriving mid-practice swaps in a fresh mission.
            .id(store.pendingMissionAlarmID)
            .interactiveDismissDisabled()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                store.refreshAlertingState()
                // iOS pauses our audio in the background — resume the noise.
                if let alarm = store.pendingMissionAlarm, !store.isPreviewingCrazyMode {
                    SoundPlayer.shared.startLooping(alarm.sound)
                }
            }
        }
    }

    private var crazyModeBinding: Binding<Bool> {
        Binding(
            get: { store.shouldShowCrazyMode },
            // Never treat the screen closing as "solved" — only finishing the
            // mission (CrazyModeView's onComplete) can end it.
            set: { _ in }
        )
    }
}

#Preview {
    ContentView()
        .environment(AlarmStore())
}
