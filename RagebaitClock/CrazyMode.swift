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
    // Future: readSentence, solveMath, shakePhone, ...

    /// A short line shown above the mission.
    var instruction: String {
        switch self {
        case .tapMovingButton: "Catch the Stop button to wake up!"
        }
    }

    /// The mission's interactive view. It calls `onComplete` when solved.
    @ViewBuilder
    func view(onComplete: @escaping () -> Void) -> some View {
        switch self {
        case .tapMovingButton:
            TapMovingButtonMission(onComplete: onComplete)
        }
    }

    static func random() -> WakeMissionKind {
        allCases.randomElement() ?? .tapMovingButton
    }
}

/// Full-screen takeover shown while a crazy alarm is going off. There's no way
/// out except finishing the mission.
struct CrazyModeView: View {
    /// Called when the mission is solved (stops the alarm / dismisses preview).
    let onComplete: () -> Void

    // Pick a random mission once, when the view first appears.
    @State private var mission = WakeMissionKind.random()

    var body: some View {
        ZStack {
            Color.white
                .ignoresSafeArea()

            VStack(spacing: 4) {
                Text("WAKE UP!")
                    .font(.system(size: 44, weight: .black, design: .rounded))
                    .foregroundStyle(.red)
                    .padding(.top, 20)

                Text(mission.instruction)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                mission.view(onComplete: onComplete)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
}

#Preview {
    CrazyModeView {}
}
