//
//  TapInOrderMission.swift
//  RagebaitClock
//
//  A wake-up mission: the numbers 1–9 are scattered across a grid in random
//  order and must be tapped in sequence (1, 2, 3 …). It has to be done three
//  rounds IN A ROW, with a fresh shuffle each round. A wrong tap reshuffles
//  everything and sends you all the way back to round 1.
//

import SwiftUI

struct TapInOrderMission: View {
    let onComplete: () -> Void

    private let count = 9

    /// How many full 1→9 runs are needed to stop the alarm.
    private let totalRounds = 3

    @State private var numbers = Array(1...9).shuffled()
    @State private var next = 1
    @State private var round = 1
    @State private var flashWrong = false
    @State private var wrongTaps = 0

    var body: some View {
        VStack(spacing: 20) {
            VStack(spacing: 6) {
                Text("Round \(round) of \(totalRounds)")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(CrazyTheme.text)

                roundDots

                Text(flashWrong ? "Wrong number! Back to round 1." : "Tap them 1 → \(count) in order")
                    .font(.headline)
                    .foregroundStyle(flashWrong ? CrazyTheme.alarmRed : CrazyTheme.secondaryText)
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: 3), spacing: 14) {
                ForEach(numbers, id: \.self) { number in
                    Button {
                        tap(number)
                    } label: {
                        Text("\(number)")
                            .font(.system(size: 34, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .frame(maxWidth: .infinity, minHeight: 84)
                            .background(background(for: number), in: RoundedRectangle(cornerRadius: 16))
                            .foregroundStyle(number < next ? Color.white : CrazyTheme.text)
                    }
                    .buttonStyle(.plain)
                    .disabled(number < next)
                }
            }
            .frame(maxWidth: 340)
        }
        .padding()
        .sensoryFeedback(.error, trigger: wrongTaps)
    }

    /// Three dots that fill in as rounds are completed.
    private var roundDots: some View {
        HStack(spacing: 8) {
            ForEach(1...totalRounds, id: \.self) { index in
                Circle()
                    .fill(index < round ? CrazyTheme.success : CrazyTheme.card)
                    .overlay(Circle().stroke(CrazyTheme.secondaryText.opacity(0.4), lineWidth: 1))
                    .frame(width: 12, height: 12)
            }
        }
    }

    private func background(for number: Int) -> Color {
        number < next ? CrazyTheme.success : CrazyTheme.card
    }

    private func tap(_ number: Int) {
        if number == next {
            flashWrong = false
            next += 1
            if next > count {
                finishRound()
            }
        } else {
            // Wrong number: scramble and start over from round 1.
            withAnimation(.snappy(duration: 0.2)) {
                numbers.shuffle()
                next = 1
                round = 1
                flashWrong = true
                wrongTaps += 1
            }
        }
    }

    private func finishRound() {
        if round >= totalRounds {
            onComplete()
            return
        }
        // Next round: new layout, back to 1.
        withAnimation(.snappy(duration: 0.25)) {
            flashWrong = false
            round += 1
            numbers.shuffle()
            next = 1
        }
    }
}

#Preview {
    ZStack {
        CrazyTheme.background.ignoresSafeArea()
        TapInOrderMission {}
    }
    .preferredColorScheme(.dark)
}
