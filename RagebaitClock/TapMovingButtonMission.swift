//
//  TapMovingButtonMission.swift
//  RagebaitClock
//
//  A "crazy mode" wake-up mission: the screen is littered with look-alike
//  buttons — ten misspellings of STOP and exactly one correct "STOP". The user
//  must read carefully and tap the real one 10 times IN A ROW — tapping a
//  look-alike resets the count to zero. Every tap reshuffles all the buttons,
//  so they can't just mash the same spot.
//

import SwiftUI

struct TapMovingButtonMission: View {
    /// Called once the user taps the correct button enough times.
    let onComplete: () -> Void

    private let target = 10
    private let buttonSize = CGSize(width: 104, height: 54)

    /// Fourteen wrong spellings shown alongside the single correct "STOP".
    private let decoys = ["STPO", "SOTP", "STOOP", "TOPS", "STOB",
                          "SLOP", "STOPP", "5TOP", "STAP", "SOP",
                          "STOO", "TSOP", "STIP", "STOR"]

    @State private var buttons: [StopButton] = []
    @State private var count = 0
    @State private var mistakes = 0
    @State private var flashWrong = false

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .top) {
                VStack(spacing: 6) {
                    Text(flashWrong ? "Wrong one! Count reset." : "Tap the correctly spelled \u{201C}STOP\u{201D}")
                        .font(.headline)
                        .foregroundStyle(flashWrong ? CrazyTheme.alarmRed : CrazyTheme.text)
                    Text("\(count) / \(target) in a row")
                        .font(.title.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(CrazyTheme.text)
                }
                .padding(.top, 12)

                ForEach(buttons) { button in
                    Button {
                        tap(button, in: geo.size)
                    } label: {
                        Text(button.text)
                            .font(.headline.weight(.bold))
                            .foregroundStyle(CrazyTheme.pillText)
                            .frame(width: buttonSize.width, height: buttonSize.height)
                            .background(CrazyTheme.pill, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .position(button.position)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onAppear { setup(in: geo.size) }
        }
        .sensoryFeedback(.error, trigger: mistakes)
        .sensoryFeedback(.impact(weight: .light), trigger: count) { old, new in new > old }
    }

    private func setup(in size: CGSize) {
        guard buttons.isEmpty else { return }
        buttons = ([StopButton(text: "STOP", isCorrect: true)]
                   + decoys.map { StopButton(text: $0, isCorrect: false) })
        layout(in: size)
    }

    private func tap(_ button: StopButton, in size: CGSize) {
        if button.isCorrect {
            flashWrong = false
            count += 1
            if count >= target {
                onComplete()
                return
            }
        } else {
            // Tapped a look-alike: the streak starts over.
            count = 0
            mistakes += 1
            flashWrong = true
        }
        withAnimation(.snappy(duration: 0.18)) {
            layout(in: size)
        }
    }

    /// Assigns each button to a distinct slot in a neatly-spaced grid, so the
    /// layout reshuffles cleanly with even gaps and nothing near the edges.
    private func layout(in size: CGSize) {
        let columns = 3
        let rows = 5
        let horizontalInset: CGFloat = 28
        let topInset: CGFloat = 120
        let bottomInset: CGFloat = 44

        let usableWidth = max(1, size.width - horizontalInset * 2)
        let usableHeight = max(1, size.height - topInset - bottomInset)
        let cellWidth = usableWidth / CGFloat(columns)
        let cellHeight = usableHeight / CGFloat(rows)

        // Randomly pick which grid slots are used this round (12 slots, 11 buttons).
        let slots = Array(0..<(columns * rows)).shuffled()
        for index in buttons.indices {
            let slot = slots[index % slots.count]
            let column = slot % columns
            let row = slot / columns

            buttons[index].position = CGPoint(
                x: horizontalInset + (CGFloat(column) + 0.5) * cellWidth,
                y: topInset + (CGFloat(row) + 0.5) * cellHeight
            )
        }
    }
}

private struct StopButton: Identifiable {
    let id = UUID()
    let text: String
    let isCorrect: Bool
    var position: CGPoint = .zero
}

#Preview {
    ZStack {
        CrazyTheme.background.ignoresSafeArea()
        TapMovingButtonMission {}
    }
    .preferredColorScheme(.dark)
}
