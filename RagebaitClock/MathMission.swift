//
//  MathMission.swift
//  RagebaitClock
//
//  A wake-up mission: solve three addition problems. The keypad digits are
//  scrambled into new positions for every problem (and after a wrong answer),
//  so half-asleep muscle memory can't coast through it.
//

import SwiftUI

struct MathMission: View {
    let onComplete: () -> Void

    private let totalProblems = 3

    @State private var solved = 0
    @State private var first = 0
    @State private var second = 0
    @State private var entry = ""
    @State private var digits = Array(0...9)
    @State private var showWrong = false

    var body: some View {
        VStack(spacing: 18) {
            Text("\(solved) / \(totalProblems)")
                .font(.headline)
                .foregroundStyle(CrazyTheme.secondaryText)

            Text("\(first) + \(second)")
                .font(.system(size: 52, weight: .bold, design: .rounded))
                .foregroundStyle(CrazyTheme.text)
            
            Text(entry.isEmpty ? "?" : entry)
                .font(.system(size: 40, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(showWrong ? CrazyTheme.alarmRed : CrazyTheme.text)

            keypad
        }
        .padding()
        .onAppear(perform: newProblem)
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
        guard Int(entry) == first + second else {
            showWrong = true
            entry = ""
            digits.shuffle()
            return
        }
        solved += 1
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
}
