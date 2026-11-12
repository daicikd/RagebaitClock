//
//  MemoryGridMission.swift
//  RagebaitClock
//
//  A wake-up mission: tiles on a 4×4 grid flash for about a second, then go
//  dark, and you tap the ones that were lit. Three rounds — 4, then 5, then 6
//  tiles — and the flash gets shorter every round. One wrong tap shows you
//  what you missed and deals a brand new pattern for that round.
//

import SwiftUI

struct MemoryGridMission: View {
    let onComplete: () -> Void

    private let gridSize = 4
    /// How many tiles light up in each round.
    private let tilesPerRound = [4, 5, 6]
    /// How long the pattern stays visible in each round (seconds).
    private let memorizeTimes: [Double] = [1.2, 1.0, 0.8]

    private enum Phase { case getReady, memorize, recall, roundWon, mistake }

    @State private var round = 0
    @State private var phase: Phase = .getReady
    @State private var pattern: Set<Int> = []
    @State private var found: Set<Int> = []
    @State private var wrongTile: Int?
    @State private var runID = UUID()
    @State private var mistakes = 0
    @State private var hits = 0

    var body: some View {
        VStack(spacing: 22) {
            header

            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: gridSize),
                spacing: 12
            ) {
                ForEach(0..<(gridSize * gridSize), id: \.self) { index in
                    Button {
                        tap(index)
                    } label: {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(fill(for: index))
                            .aspectRatio(1, contentMode: .fit)
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(stroke(for: index), lineWidth: 2)
                            )
                            .scaleEffect(phase == .memorize && pattern.contains(index) ? 1.04 : 1)
                    }
                    .buttonStyle(.plain)
                    .disabled(phase != .recall || found.contains(index))
                }
            }
            .frame(maxWidth: 340)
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
        .animation(.easeInOut(duration: 0.22), value: phase)
        .animation(.easeOut(duration: 0.15), value: found)
        .task(id: runID) { await playRound() }
        .sensoryFeedback(.error, trigger: mistakes)
        .sensoryFeedback(.impact(weight: .light), trigger: hits)
    }

    // MARK: - Pieces

    private var header: some View {
        VStack(spacing: 8) {
            Text("Round \(round + 1) of \(tilesPerRound.count)")
                .font(.title2.weight(.bold))
                .foregroundStyle(CrazyTheme.text)

            HStack(spacing: 8) {
                ForEach(0..<tilesPerRound.count, id: \.self) { index in
                    Circle()
                        .fill(index < round || (index == round && phase == .roundWon) ? CrazyTheme.success : CrazyTheme.card)
                        .overlay(Circle().stroke(CrazyTheme.secondaryText.opacity(0.4), lineWidth: 1))
                        .frame(width: 12, height: 12)
                }
            }

            Text(status)
                .font(.headline)
                .monospacedDigit()
                .foregroundStyle(statusColor)
                .contentTransition(.opacity)
        }
    }

    private var status: String {
        switch phase {
        case .getReady: "Get ready…"
        case .memorize: "Memorize the lit tiles!"
        case .recall: "Tap the \(pattern.count) tiles  (\(found.count) of \(pattern.count))"
        case .roundWon: "Nice!"
        case .mistake: "Wrong tile. New pattern coming…"
        }
    }

    private var statusColor: Color {
        switch phase {
        case .memorize: CrazyTheme.text
        case .roundWon: CrazyTheme.success
        case .mistake: CrazyTheme.alarmRed
        default: CrazyTheme.secondaryText
        }
    }

    private func fill(for index: Int) -> Color {
        if index == wrongTile { return CrazyTheme.alarmRed }
        if found.contains(index) || (phase == .roundWon && pattern.contains(index)) { return CrazyTheme.success }
        if phase == .memorize && pattern.contains(index) { return CrazyTheme.pill }
        // After a mistake, briefly show the tiles that were missed.
        if phase == .mistake && pattern.contains(index) { return CrazyTheme.pill.opacity(0.35) }
        return CrazyTheme.card
    }

    private func stroke(for index: Int) -> Color {
        fill(for: index) == CrazyTheme.card ? CrazyTheme.secondaryText.opacity(0.25) : .clear
    }

    // MARK: - Game logic

    /// Runs one round's timed phases: get ready → show pattern → recall.
    private func playRound() async {
        let count = tilesPerRound[min(round, tilesPerRound.count - 1)]
        pattern = Set(Array(0..<(gridSize * gridSize)).shuffled().prefix(count))
        found = []
        wrongTile = nil
        phase = .getReady

        try? await Task.sleep(for: .milliseconds(700))
        guard !Task.isCancelled else { return }
        phase = .memorize

        try? await Task.sleep(for: .seconds(memorizeTimes[min(round, memorizeTimes.count - 1)]))
        guard !Task.isCancelled else { return }
        phase = .recall
    }

    private func tap(_ index: Int) {
        guard phase == .recall else { return }

        if pattern.contains(index) {
            found.insert(index)
            hits += 1
            if found == pattern { winRound() }
        } else {
            wrongTile = index
            mistakes += 1
            phase = .mistake
            Task {
                try? await Task.sleep(for: .milliseconds(1300))
                runID = UUID() // same round, brand new pattern
            }
        }
    }

    private func winRound() {
        phase = .roundWon
        Task {
            try? await Task.sleep(for: .milliseconds(700))
            if round + 1 >= tilesPerRound.count {
                onComplete()
            } else {
                round += 1
                runID = UUID()
            }
        }
    }
}

#Preview {
    ZStack {
        CrazyTheme.background.ignoresSafeArea()
        MemoryGridMission {}
    }
    .preferredColorScheme(.dark)
}
