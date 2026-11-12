//
//  MathMission.swift
//  RagebaitClock
//
//  A wake-up mission: solve three addition problems IN A ROW. A wrong answer
//  resets the streak to zero. The keypad digits are scrambled into new
//  positions for every problem (and after a wrong answer), so half-asleep
//  muscle memory can't coast through it.
//

import SwiftUI

struct MathMission: View {
    let onComplete: () -> Void

    /// Correct answers in a row needed to stop the alarm.
    private let totalProblems = 3

    @State private var solved = 0
    @State private var first = 0
    @State private var second = 0
    @State private var entry = ""
    @State private var digits = Array(0...9)
    @State private var showWrong = false
    @State private var mistakes = 0
    @State private var correct = 0

    var body: some View {
        VStack(spacing: 18) {
            VStack(spacing: 8) {
                Text("\(solved) of \(totalProblems) in a row")
                    .font(.headline)
                    .monospacedDigit()
                    .foregroundStyle(showWrong ? CrazyTheme.alarmRed : CrazyTheme.secondaryText)

                HStack(spacing: 8) {
                    ForEach(0..<totalProblems, id: \.self) { index in
                        Circle()
                            .fill(index < solved ? CrazyTheme.success : CrazyTheme.card)
                            .overlay(Circle().stroke(CrazyTheme.secondaryText.opacity(0.4), lineWidth: 1))
                            .frame(width: 12, height: 12)
                    }
                }
                .animation(.snappy, value: solved)
            }

            Text("\(first) + \(second)")
                .font(.system(size: 52, weight: .bold, design: .rounded))
                .foregroundStyle(CrazyTheme.text)

            Text(showWrong && entry.isEmpty ? "Wrong! Streak reset." : (entry.isEmpty ? "?" : entry))
                .font(.system(size: showWrong && entry.isEmpty ? 24 : 40, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(showWrong ? CrazyTheme.alarmRed : CrazyTheme.text)
                .frame(height: 48)

            keypad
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
        }
        .padding()
        .onAppear(perform: newProblem)
        .sensoryFeedback(.error, trigger: mistakes)
        .sensoryFeedback(.impact(weight: .light), trigger: correct)
    }

    private var keypad: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
            ForEach(digits, id: \.self) { digit in
                key("\(digit)") { type(digit) }
            }
            key("⌫") { if !entry.isEmpty { entry.removeLast() } }
            key("=") { check() }
        }
        .frame(maxWidth: 320)
    }

    private func key(_ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.title2.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(CrazyTheme.card, in: RoundedRectangle(cornerRadius: 12))
                .foregroundStyle(CrazyTheme.text)
        }
        .buttonStyle(.plain)
    }

    private func type(_ digit: Int) {
        showWrong = false
        if entry.count < 3 {
            entry += "\(digit)"
        }
    }

    private func check() {
        guard !entry.isEmpty else { return }
        guard Int(entry) == first + second else {
            // Wrong answer: the streak starts over with a brand new problem.
            mistakes += 1
            solved = 0
            newProblem()
            showWrong = true
            return
        }
        solved += 1
        correct += 1
        if solved >= totalProblems {
            onComplete()
        } else {
            newProblem()
        }
    }

    private func newProblem() {
        first = Int.random(in: 10...49)
        second = Int.random(in: 10...49)
        entry = ""
        showWrong = false
        digits.shuffle()
    }
}

#Preview {
    ZStack {
        CrazyTheme.background.ignoresSafeArea()
        MathMission {}
    }
    .preferredColorScheme(.dark)
}
