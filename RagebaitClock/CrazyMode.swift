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
        case .tapInOrder: "Tap 1 to 9 in order to wake up!"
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

/// Full-screen takeover shown while a crazy alarm is going off. There's no way
/// out except finishing the mission.
struct CrazyModeView: View {
    /// Called when the mission is solved (stops the alarm / dismisses preview).
    let onComplete: () -> Void

    /// The emergency exit appears after this long, so someone sick or stuck is
    /// never truly locked out of their own alarm.
    private let emergencyExitDelay: TimeInterval = 5 * 60

    // Pick a random mission once, when the view first appears.
    @State private var mission = WakeMissionKind.random()
    @State private var showEmergencyExit = false

    var body: some View {
        ZStack(alignment: .bottom) {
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

            if showEmergencyExit {
                emergencyExit
                    .transition(.opacity)
            }
        }
        .task {
            try? await Task.sleep(for: .seconds(emergencyExitDelay))
            withAnimation { showEmergencyExit = true }
        }
    }

    /// A deliberately awkward long-press escape hatch (not a quick tap) shown
    /// only after the delay, so it can't be fumbled through while half-asleep.
    private var emergencyExit: some View {
        Text("Hold to exit")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .background(Color(.secondarySystemBackground), in: Capsule())
            .padding(.bottom, 24)
            .onLongPressGesture(minimumDuration: 3) {
                onComplete()
            }
    }
}

#Preview {
    CrazyModeView {}
}
