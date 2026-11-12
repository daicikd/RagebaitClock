//
//  ColorTrapMission.swift
//  RagebaitClock
//
//  A wake-up mission based on the Stroop effect: a color name is shown in a
//  DIFFERENT ink color ("RED" written in blue), and you must tap the INK
//  color, not the word. Get 10 in a row. Each card has a short timer, and a
//  wrong tap or a timeout resets the streak. Halfway through, the answer
//  buttons start using misleading colors too.
//

import SwiftUI

struct ColorTrapMission: View {
    let onComplete: () -> Void

    /// Correct answers in a row needed to stop the alarm.
    private let target = 10

    /// Seconds allowed per card before it counts as a miss.
    private let secondsPerCard: Double = 3.5

    /// From this streak on, the answer buttons are printed in misleading inks.
    private let twistAt = 5

    @State private var card = TrapCard.random(twisted: false)
    @State private var deadline = Date()
    @State private var streak = 0
    @State private var bestStreak = 0
    @State private var mistakes = 0
    @State private var correctTaps = 0
    @State private var flashWrong = false
    @State private var finished = false

    var body: some View {
        VStack(spacing: 22) {
            header

            wordCard
                .keyframeAnimator(initialValue: CGFloat.zero, trigger: mistakes) { content, offset in
                    content.offset(x: offset)
                } keyframes: { _ in
                    KeyframeTrack {
                        LinearKeyframe(-14, duration: 0.05)
                        LinearKeyframe(12, duration: 0.08)
                        LinearKeyframe(-8, duration: 0.08)
                        LinearKeyframe(4, duration: 0.07)
                        LinearKeyframe(0, duration: 0.06)
                    }
                }

            answerGrid
        }
        .padding(.horizontal, 20)
        .frame(maxWidth: 440)
        .onAppear { nextCard() }
        .task(id: card.id) { await runTimer(for: card.id) }
        .sensoryFeedback(.error, trigger: mistakes)
        .sensoryFeedback(.impact(weight: .light), trigger: correctTaps)
    }

    // MARK: - Pieces

    private var header: some View {
        VStack(spacing: 10) {
            Text("Streak \(streak) of \(target)")
                .font(.title2.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(CrazyTheme.text)

            HStack(spacing: 6) {
                ForEach(0..<target, id: \.self) { index in
                    Capsule()
                        .fill(index < streak ? CrazyTheme.success : CrazyTheme.card)
                        .overlay(Capsule().stroke(CrazyTheme.secondaryText.opacity(0.35), lineWidth: 1))
                        .frame(width: 20, height: 8)
                }
            }
            .animation(.snappy, value: streak)

            Text(flashWrong ? "Missed! Streak reset." : "Tap the COLOR of the word, not what it says")
                .font(.headline)
                .multilineTextAlignment(.center)
                .foregroundStyle(flashWrong ? CrazyTheme.alarmRed : CrazyTheme.secondaryText)
        }
    }

    private var wordCard: some View {
        VStack(spacing: 18) {
            Text(card.word.name.uppercased())
                .font(.system(size: 66, weight: .black, design: .rounded))
                .foregroundStyle(card.ink.color)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .id(card.id)
                .transition(.scale(scale: 0.85).combined(with: .opacity))

            timerBar
        }
        .padding(.vertical, 30)
        .padding(.horizontal, 22)
        .frame(maxWidth: .infinity)
        .background(CrazyTheme.card, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .animation(.snappy(duration: 0.18), value: card.id)
    }

    /// Shrinks from full to empty over the card's time limit.
    private var timerBar: some View {
        TimelineView(.animation) { context in
            let remaining = max(0, min(1, deadline.timeIntervalSince(context.date) / secondsPerCard))
            Capsule()
                .fill(CrazyTheme.secondaryText.opacity(0.2))
                .frame(height: 8)
                .overlay(alignment: .leading) {
                    GeometryReader { geo in
                        Capsule()
                            .fill(remaining < 0.3 ? CrazyTheme.alarmRed : CrazyTheme.text)
                            .frame(width: geo.size.width * remaining)
                    }
                }
        }
    }

    private var answerGrid: some View {
        LazyVGrid(
            columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)],
            spacing: 14
        ) {
            ForEach(Array(card.options.enumerated()), id: \.offset) { index, option in
                Button {
                    choose(option)
                } label: {
                    Text(option.name)
                        .font(.title3.weight(.bold))
                        .foregroundStyle(card.labelInks[index]?.color ?? CrazyTheme.text)
                        .frame(maxWidth: .infinity, minHeight: 66)
                        .background(CrazyTheme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(CrazyTheme.secondaryText.opacity(0.25), lineWidth: 1)
                        )
                        .contentShape(RoundedRectangle(cornerRadius: 16))
                }
                .buttonStyle(.plain)
                .disabled(finished)
            }
        }
    }

    // MARK: - Game logic

    private func choose(_ option: InkColor) {
        guard !finished else { return }
        if option == card.ink {
            streak += 1
            bestStreak = max(bestStreak, streak)
            correctTaps += 1
            flashWrong = false
            if streak >= target {
                finished = true
                onComplete()
                return
            }
            nextCard()
        } else {
            miss()
        }
    }

    private func miss() {
        mistakes += 1
        streak = 0
        flashWrong = true
        nextCard()
    }

    private func nextCard() {
        card = TrapCard.random(twisted: streak >= twistAt, avoiding: card)
        deadline = Date().addingTimeInterval(secondsPerCard)
    }

    /// Counts the current card as a miss if it isn't answered in time.
    private func runTimer(for id: UUID) async {
        try? await Task.sleep(for: .seconds(max(0, deadline.timeIntervalSinceNow)))
        guard !Task.isCancelled, card.id == id, !finished else { return }
        miss()
    }
}

// MARK: - Model

/// The ink colors used in the game. Each one is tuned to stay readable on the
/// mission card in both light and dark mode.
enum InkColor: CaseIterable, Equatable {
    case red, blue, green, purple, orange

    var name: String {
        switch self {
        case .red: "Red"
        case .blue: "Blue"
        case .green: "Green"
        case .purple: "Purple"
        case .orange: "Orange"
        }
    }

    var color: Color {
        switch self {
        case .red: CrazyTheme.dynamic(light: 0xD7261E, dark: 0xFF5A4F)
        case .blue: CrazyTheme.dynamic(light: 0x1D5FD6, dark: 0x5AA2FF)
        case .green: CrazyTheme.dynamic(light: 0x1C8A3C, dark: 0x3DDC6E)
        case .purple: CrazyTheme.dynamic(light: 0x7B3FD1, dark: 0xB58CFF)
        case .orange: CrazyTheme.dynamic(light: 0xC25700, dark: 0xFF9F43)
        }
    }
}

private struct TrapCard {
    let id = UUID()
    /// The word that's written ("RED").
    let word: InkColor
    /// The color it's written in — the correct answer.
    let ink: InkColor
    /// Four answer buttons, always including both the trap (word) and the answer (ink).
    let options: [InkColor]
    /// Misleading ink for each button's label, or nil for plain text.
    let labelInks: [InkColor?]

    static func random(twisted: Bool, avoiding previous: TrapCard? = nil) -> TrapCard {
        let all = InkColor.allCases
        var word = all.randomElement() ?? .red
        // Don't show the same word twice in a row.
        if let previous, word == previous.word {
            word = all.filter { $0 != previous.word }.randomElement() ?? word
        }
        let ink = all.filter { $0 != word }.randomElement() ?? .blue

        var options = [word, ink]
        options += all.filter { !options.contains($0) }.shuffled().prefix(2)
        options.shuffle()

        let labelInks: [InkColor?] = options.map { option in
            twisted ? all.filter { $0 != option }.randomElement() : nil
        }
        return TrapCard(word: word, ink: ink, options: options, labelInks: labelInks)
    }
}

#Preview {
    ZStack {
        CrazyTheme.background.ignoresSafeArea()
        ColorTrapMission {}
    }
    .preferredColorScheme(.dark)
}
