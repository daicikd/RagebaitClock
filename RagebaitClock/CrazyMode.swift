//
//  CrazyMode.swift
//  RagebaitClock
//
//  The "crazy mode" wake-up experience. When a crazy alarm fires, the app
//  presents CrazyModeView full-screen with a randomly chosen mission the user
//  must complete to stop the alarm. Add new games by adding a case to
//  WakeMissionKind and returning its view — the random picker handles the rest.
//

import SwiftUI

enum WakeMissionKind: CaseIterable {
    case tapMovingButton
    case math
    case tapInOrder
    // Future: readSentence, shakePhone, ...

    /// A short line shown above the mission.
    var instruction: String {
        switch self {
        case .tapMovingButton: "Catch the Stop button to wake up!"
        case .math: "Solve the problems to wake up!"
        case .tapInOrder: "Tap 1 to 9 in order — three times — to wake up!"
        }
    }

    /// The mission's interactive view. It calls `onComplete` when solved.
    @ViewBuilder
    func view(onComplete: @escaping () -> Void) -> some View {
        switch self {
        case .tapMovingButton:
            TapMovingButtonMission(onComplete: onComplete)
        case .math:
            MathMission(onComplete: onComplete)
        case .tapInOrder:
            TapInOrderMission(onComplete: onComplete)
        }
    }

    /// Picks a fresh mission at random so half-asleep muscle memory can't learn
    /// the same routine every morning.
    static func random() -> WakeMissionKind {
        allCases.randomElement() ?? .tapMovingButton
    }
}

/// Full-screen takeover shown while a crazy alarm is going off. There is NO
/// way out except finishing the mission.
struct CrazyModeView: View {
    /// The alarm's sound, looped inside the app for as long as this screen is
    /// up — so even after the Lock Screen alert is silenced, the app itself
    /// keeps ringing until the mission is solved. nil = silent (previews).
    var sound: AlarmSound? = nil

    /// Called when the mission is solved (stops the alarm / dismisses preview).
    let onComplete: () -> Void

    // Pick a random mission once, when the view first appears.
    @State private var mission = WakeMissionKind.random()

    var body: some View {
        ZStack {
            CrazyTheme.background
                .ignoresSafeArea()

            VStack(spacing: 4) {
                Text("WAKE UP!")
                    .font(.system(size: 44, weight: .black, design: .rounded))
                    .foregroundStyle(CrazyTheme.alarmRed)
                    .padding(.top, 20)

                Text(mission.instruction)
                    .font(.subheadline)
                    .foregroundStyle(CrazyTheme.secondaryText)

                mission.view(onComplete: finish)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .onAppear {
            if let sound { SoundPlayer.shared.startLooping(sound) }
        }
        .onDisappear {
            SoundPlayer.shared.stop()
        }
    }

    private func finish() {
        SoundPlayer.shared.stop()
        onComplete()
    }
}

#Preview("Light") {
    CrazyModeView {}
}

#Preview("Dark") {
    CrazyModeView {}
        .preferredColorScheme(.dark)
}
