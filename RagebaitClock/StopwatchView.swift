//
//  StopwatchView.swift
//  RagebaitClock
//
//  A stopwatch with lap tracking. Elapsed time is derived from stored dates
//  rather than a ticking counter, so it stays accurate even if the view
//  redraws or the user switches tabs. The user can swipe between a digital
//  readout and an analog clock face.
//

import SwiftUI

@Observable
final class StopwatchModel {
    /// Time accumulated across previous start/stop runs.
    private(set) var accumulated: TimeInterval = 0

    /// When non-nil, the stopwatch is running and started at this instant.
    private(set) var startDate: Date?

    /// Cumulative elapsed time captured at each lap.
    private(set) var lapTotals: [TimeInterval] = []

    var isRunning: Bool { startDate != nil }

    /// Total elapsed time as of `now`.
    func elapsed(at now: Date = Date()) -> TimeInterval {
        accumulated + (startDate.map { now.timeIntervalSince($0) } ?? 0)
    }

    func startStop() {
        if let startDate {
            accumulated += Date().timeIntervalSince(startDate)
            self.startDate = nil
        } else {
            startDate = Date()
        }
    }

    func reset() {
        accumulated = 0
        startDate = nil
        lapTotals = []
    }

    func lap() {
        lapTotals.append(elapsed())
    }

    /// Per-lap durations (difference between consecutive lap totals), plus the
    /// in-progress lap when running. Returned newest-first for display.
    func lapSegments(at now: Date) -> [(number: Int, duration: TimeInterval)] {
        var segments: [(Int, TimeInterval)] = []
        var previous: TimeInterval = 0
        for (index, total) in lapTotals.enumerated() {
            segments.append((index + 1, total - previous))
            previous = total
        }
        // The current, still-running lap.
        if isRunning || !lapTotals.isEmpty {
            let current = elapsed(at: now) - previous
            if current > 0 || isRunning {
                segments.append((lapTotals.count + 1, current))
            }
        }
        return segments.reversed()
    }
}

struct StopwatchView: View {
    @State private var model = StopwatchModel()

    var body: some View {
        NavigationStack {
            TimelineView(.animation) { context in
                let elapsed = model.elapsed(at: context.date)
                VStack(spacing: 24) {
                    // Swipe between the digital readout and the analog face.
                    // Both display the numbers.
                    TabView {
                        DigitalReadout(elapsed: elapsed)
                            .padding(.bottom, 34)
                        AnalogStopwatchFace(elapsed: elapsed)
                            .padding(.bottom, 34)
                    }
                    .tabViewStyle(.page(indexDisplayMode: .always))
                    .frame(height: 320)

                    controls

                    lapList(at: context.date)
                }
                .padding(.top)
                .frame(maxHeight: .infinity, alignment: .top)
            }
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private var controls: some View {
        HStack {
            // Left button: Lap while running (or shown disabled before start),
            // Reset once stopped with time on the clock.
            let showReset = !model.isRunning && model.elapsed() > 0
            CircleButton(
                title: showReset ? "Reset" : "Lap",
                tint: .gray
            ) {
                if showReset {
                    model.reset()
                } else {
                    model.lap()
                }
            }
            .disabled(!model.isRunning && !showReset)

            Spacer()

            // Right button: Start / Stop.
            CircleButton(
                title: model.isRunning ? "Stop" : "Start",
                tint: model.isRunning ? .red : .green
            ) {
                model.startStop()
            }
        }
        .padding(.horizontal, 24)
    }

    @ViewBuilder
    private func lapList(at now: Date) -> some View {
        let segments = model.lapSegments(at: now)
        if !segments.isEmpty {
            List(segments, id: \.number) { segment in
                HStack {
                    Text("Lap \(segment.number)")
                    Spacer()
                    Text(TimeFormatting.stopwatch(segment.duration))
                        .monospacedDigit()
                }
                .foregroundStyle(.secondary)
            }
            .listStyle(.plain)
        }
    }
}

/// Large digital elapsed-time readout.
private struct DigitalReadout: View {
    let elapsed: TimeInterval

    var body: some View {
        Text(TimeFormatting.stopwatch(elapsed))
            .font(.system(size: 72, weight: .thin, design: .rounded))
            .monospacedDigit()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// An analog stopwatch dial with a sweeping hand and the digital time in the
/// centre, so both representations are visible at once.
private struct AnalogStopwatchFace: View {
    let elapsed: TimeInterval

    var body: some View {
        GeometryReader { geometry in
            let size = min(geometry.size.width, geometry.size.height)
            let radius = size / 2

            ZStack {
                Circle()
                    .stroke(Color(.secondarySystemFill), lineWidth: 4)

                // Tick marks, longer + labelled every five seconds.
                ForEach(0..<60) { tick in
                    let isMajor = tick % 5 == 0
                    Rectangle()
                        .fill(isMajor ? Color.primary : Color.secondary)
                        .frame(width: isMajor ? 2 : 1, height: isMajor ? 12 : 6)
                        .offset(y: -radius + (isMajor ? 8 : 5))
                        .rotationEffect(.degrees(Double(tick) / 60 * 360))
                }

                // Numbers around the dial (5, 10, ... 60).
                ForEach(1...12, id: \.self) { mark in
                    let value = mark * 5
                    let angle = Angle.degrees(Double(mark) / 12 * 360)
                    Text("\(value)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .offset(y: -radius + 26)
                        .rotationEffect(angle)
                }

                // The sweeping second hand.
                Capsule()
                    .fill(Color.red)
                    .frame(width: 3, height: radius * 0.85)
                    .offset(y: -radius * 0.425)
                    .rotationEffect(.degrees(elapsed.truncatingRemainder(dividingBy: 60) / 60 * 360))

                Circle()
                    .fill(Color.red)
                    .frame(width: 8, height: 8)

                // Digital time inside the dial.
                Text(TimeFormatting.stopwatch(elapsed))
                    .font(.system(size: 20, weight: .medium, design: .rounded))
                    .monospacedDigit()
                    .offset(y: radius * 0.4)
            }
            .frame(width: size, height: size)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(24)
    }
}

/// A round tappable button styled like the Clock app's stopwatch controls.
private struct CircleButton: View {
    let title: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .frame(width: 84, height: 84)
                .background(tint.opacity(0.25))
                .foregroundStyle(tint)
                .clipShape(Circle())
                .overlay(Circle().stroke(tint.opacity(0.4), lineWidth: 2))
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    StopwatchView()
}
