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
    case typeSentence
    case colorTrap
    case memoryGrid
    case tiltMaze

    /// The mission's name, shown on the mission screen and in Practice.
    var title: String {
        switch self {
        case .tapMovingButton: "Spot the STOP"
        case .math: "Math Rush"
        case .tapInOrder: "1 to 9, Three Times"
        case .typeSentence: "Type the Sentence"
        case .colorTrap: "Color Trap"
        case .memoryGrid: "Memory Grid"
        case .tiltMaze: "Tilt Maze"
        }
    }

    /// SF Symbol for the mission.
    var systemImage: String {
        switch self {
        case .tapMovingButton: "hand.tap.fill"
        case .math: "plus.forwardslash.minus"
        case .tapInOrder: "number.square.fill"
        case .typeSentence: "keyboard.fill"
        case .colorTrap: "paintpalette.fill"
        case .memoryGrid: "square.grid.3x3.fill"
        case .tiltMaze: "gyroscope"
        }
    }

    /// A short line shown above the mission.
    var instruction: String {
        switch self {
        case .tapMovingButton: "Catch the Stop button to wake up!"
        case .math: "Solve the problems to wake up!"
        case .tapInOrder: "Tap 1 to 9 in order, three times, to wake up!"
        case .typeSentence: "Type the whole sentence to wake up!"
        case .colorTrap: "Don't read it. See it. Ten in a row!"
        case .memoryGrid: "Remember the pattern to wake up!"
        case .tiltMaze: "Tilt your way out to wake up!"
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
        case .typeSentence:
            TypeSentenceMission(onComplete: onComplete)
        case .colorTrap:
            ColorTrapMission(onComplete: onComplete)
        case .memoryGrid:
            MemoryGridMission(onComplete: onComplete)
        case .tiltMaze:
            TiltMazeMission(onComplete: onComplete)
        }
    }

    /// Picks a fresh mission at random so half-asleep muscle memory can't learn
    /// the same routine every morning.
    static func random() -> WakeMissionKind {
        allCases.randomElement() ?? .tapMovingButton
    }
}

/// Full-screen takeover shown while a crazy alarm is going off. There is NO
/// way out except finishing the mission (practice runs can be quit).
struct CrazyModeView: View {
    /// The alarm's sound, looped inside the app for as long as this screen is
    /// up — so even after the Lock Screen alert is silenced, the app itself
    /// keeps ringing until the mission is solved. nil = silent (practice).
    let sound: AlarmSound?

    /// Only set for practice runs: shows a close button. A real alarm never
    /// gets one.
    let onQuit: (() -> Void)?

    /// Called when the mission is solved (stops the alarm / ends practice).
    let onComplete: () -> Void

    @State private var mission: WakeMissionKind

    init(
        sound: AlarmSound? = nil,
        mission: WakeMissionKind? = nil,
        onQuit: (() -> Void)? = nil,
        onComplete: @escaping () -> Void
    ) {
        self.sound = sound
        self.onQuit = onQuit
        self.onComplete = onComplete
        // A specific mission for practice, otherwise a random one.
        _mission = State(initialValue: mission ?? .random())
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            CrazyTheme.background
                .ignoresSafeArea()

            VStack(spacing: 6) {
                Text(onQuit == nil ? "WAKE UP!" : "PRACTICE")
                    .font(.system(size: 44, weight: .black, design: .rounded))
                    .foregroundStyle(CrazyTheme.alarmRed)
                    .padding(.top, 20)

                Label(mission.title, systemImage: mission.systemImage)
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(CrazyTheme.text)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(CrazyTheme.card, in: Capsule())

                Text(mission.instruction)
                    .font(.subheadline)
                    .foregroundStyle(CrazyTheme.secondaryText)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)

                mission.view(onComplete: finish)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            if let onQuit {
                Button {
                    SoundPlayer.shared.stop()
                    onQuit()
                } label: {
                    Image(systemName: "xmark")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(CrazyTheme.text)
                        .frame(width: 40, height: 40)
                        .background(CrazyTheme.card, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Quit practice")
                .padding(.trailing, 20)
                .padding(.top, 8)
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
    CrazyModeView(mission: .tiltMaze, onQuit: {}) {}
        .preferredColorScheme(.dark)
}
