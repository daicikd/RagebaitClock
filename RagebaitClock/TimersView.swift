//
//  TimersView.swift
//  RagebaitClock
//
//  Countdown timers. Multiple timers can run at once, and previously used
//  durations are kept as reusable "Recents". New timers are created from the
//  "+" sheet. Remaining time is derived from an end date so it stays accurate
//  across redraws. Timers currently count down while the app is in the
//  foreground; background alerting will hook into AlarmKit alongside the
//  alarm work.
//

import SwiftUI

struct CountdownTimer: Identifiable {
    let id = UUID()

    /// The full duration the timer was created with.
    let duration: TimeInterval

    /// When running, the instant the countdown reaches zero.
    var endDate: Date?

    /// Remaining time captured when paused.
    var remainingWhenPaused: TimeInterval

    /// Optional user-facing label.
    var label: String = ""

    /// The sound to play when the timer ends.
    var sound: AlarmSound = .default

    var isRunning: Bool { endDate != nil }

    func remaining(at now: Date) -> TimeInterval {
        if let endDate {
            return max(0, endDate.timeIntervalSince(now))
        }
        return remainingWhenPaused
    }

    func isFinished(at now: Date) -> Bool {
        remaining(at: now) <= 0
    }
}

@Observable
final class TimersModel {
    private(set) var timers: [CountdownTimer] = []

    /// Previously used durations (seconds), most recent first. Persisted.
    private(set) var recents: [TimeInterval] = []

    private let recentsKey = "timer_recents"

    init() {
        recents = UserDefaults.standard.array(forKey: recentsKey) as? [TimeInterval] ?? []
    }

    func start(duration: TimeInterval, label: String = "", sound: AlarmSound = .default) {
        guard duration > 0 else { return }
        let timer = CountdownTimer(
            duration: duration,
            endDate: Date().addingTimeInterval(duration),
            remainingWhenPaused: duration,
            label: label,
            sound: sound
        )
        timers.append(timer)
        rememberRecent(duration)
    }

    func pause(_ timer: CountdownTimer) {
        guard let index = timers.firstIndex(where: { $0.id == timer.id }) else { return }
        timers[index].remainingWhenPaused = timers[index].remaining(at: Date())
        timers[index].endDate = nil
    }

    func resume(_ timer: CountdownTimer) {
        guard let index = timers.firstIndex(where: { $0.id == timer.id }) else { return }
        timers[index].endDate = Date().addingTimeInterval(timers[index].remainingWhenPaused)
    }

    func cancel(_ timer: CountdownTimer) {
        timers.removeAll { $0.id == timer.id }
    }

    func removeTimers(at offsets: IndexSet) {
        timers.remove(atOffsets: offsets)
    }

    func deleteRecents(at offsets: IndexSet) {
        recents.remove(atOffsets: offsets)
        persistRecents()
    }

    /// Adds a duration to the recents list, moving duplicates to the top.
    private func rememberRecent(_ duration: TimeInterval) {
        recents.removeAll { $0 == duration }
        recents.insert(duration, at: 0)
        persistRecents()
    }

    private func persistRecents() {
        UserDefaults.standard.set(recents, forKey: recentsKey)
    }
}

struct TimersView: View {
    @State private var model = TimersModel()
    @State private var isAddingTimer = false

    private var hasContent: Bool {
        !model.timers.isEmpty || !model.recents.isEmpty
    }

    var body: some View {
        NavigationStack {
            Group {
                if hasContent {
                    timerList
                } else {
                    ContentUnavailableView(
                        "No Timers",
                        systemImage: "timer",
                        description: Text("Tap + to start a timer.")
                    )
                }
            }
            .navigationTitle("Timers")
            .toolbar {
                if hasContent {
                    ToolbarItem(placement: .topBarLeading) {
                        EditButton()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isAddingTimer = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $isAddingTimer) {
                NewTimerSheet(model: model)
            }
        }
    }

    private var timerList: some View {
        // Refresh once a second so countdowns tick.
        TimelineView(.periodic(from: .now, by: 1)) { context in
            List {
                if !model.timers.isEmpty {
                    Section {
                        ForEach(model.timers) { timer in
                            TimerRow(
                                timer: timer,
                                now: context.date,
                                onPause: { model.pause(timer) },
                                onResume: { model.resume(timer) },
                                onCancel: { model.cancel(timer) }
                            )
                        }
                        .onDelete { model.removeTimers(at: $0) }
                    }
                }

                if !model.recents.isEmpty {
                    Section("Recents") {
                        ForEach(model.recents, id: \.self) { duration in
                            RecentRow(duration: duration) {
                                model.start(duration: duration)
                            }
                        }
                        .onDelete { model.deleteRecents(at: $0) }
                    }
                }
            }
        }
    }
}

/// One running (or paused / finished) timer: big remaining time on the left,
/// a round play/pause button ringed by the remaining-time "wheel" on the right.
private struct TimerRow: View {
    let timer: CountdownTimer
    let now: Date
    let onPause: () -> Void
    let onResume: () -> Void
    let onCancel: () -> Void

    private var remaining: TimeInterval { timer.remaining(at: now) }
    private var finished: Bool { timer.isFinished(at: now) }
    private var subtitle: String {
        timer.label.isEmpty ? TimeFormatting.countdown(timer.duration) : timer.label
    }

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(TimeFormatting.countdown(remaining))
                    .font(.system(size: 52, weight: .light, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(finished ? Color.red : Color.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(subtitle)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            RingButton(
                progress: finished ? 1 : progress,
                tint: finished ? .red : .orange,
                systemImage: buttonIcon
            ) {
                if finished {
                    onCancel()
                } else if timer.isRunning {
                    onPause()
                } else {
                    onResume()
                }
            }
        }
        .padding(.vertical, 8)
    }

    private var buttonIcon: String {
        if finished { return "stop.fill" }
        return timer.isRunning ? "pause.fill" : "play.fill"
    }

    private var progress: CGFloat {
        guard timer.duration > 0 else { return 0 }
        return CGFloat(remaining / timer.duration)
    }
}

/// A saved duration the user can re-launch with one tap.
private struct RecentRow: View {
    let duration: TimeInterval
    let onStart: () -> Void

    var body: some View {
        HStack {
            Text(TimeFormatting.countdown(duration))
                .font(.system(size: 40, weight: .light, design: .rounded))
                .monospacedDigit()
            Spacer()
            Button(action: onStart) {
                Image(systemName: "play.fill")
                    .font(.title3)
                    .foregroundStyle(.green)
                    .frame(width: 60, height: 60)
                    .background(Color.green.opacity(0.2), in: Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 4)
    }
}

/// A round button encircled by a progress ring (the countdown "wheel").
private struct RingButton: View {
    let progress: CGFloat
    let tint: Color
    let systemImage: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .stroke(tint.opacity(0.25), lineWidth: 3)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(tint, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Image(systemName: systemImage)
                    .font(.title2)
                    .foregroundStyle(tint)
            }
            .frame(width: 64, height: 64)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - New timer sheet

private struct NewTimerSheet: View {
    let model: TimersModel

    @Environment(\.dismiss) private var dismiss

    @State private var hours = 0
    @State private var minutes = 5
    @State private var seconds = 0
    @State private var label = ""
    @State private var sound: AlarmSound = .default

    // Preset durations, in seconds.
    private let presets: [TimeInterval] = [
        60, 120, 180, 240, 300, 600, 900, 1200, 1800, 2700, 3600, 7200
    ]

    private var selectedDuration: TimeInterval {
        TimeInterval(hours * 3600 + minutes * 60 + seconds)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DurationPicker(hours: $hours, minutes: $minutes, seconds: $seconds)
                        .frame(height: 170)
                        .frame(maxWidth: .infinity)
                }

                Section {
                    TextField("Label", text: $label)
                    NavigationLink {
                        SoundPickerView(selection: $sound)
                    } label: {
                        HStack {
                            Text("When Timer Ends")
                            Spacer()
                            Text(sound.displayName)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Section("Presets") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(presets, id: \.self) { preset in
                                Button {
                                    start(duration: preset)
                                } label: {
                                    Text(presetLabel(preset))
                                        .font(.subheadline.weight(.medium))
                                        .padding(.horizontal, 16)
                                        .padding(.vertical, 8)
                                        .background(Color(.secondarySystemFill), in: Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12))
                }

                if !model.recents.isEmpty {
                    Section("Recents") {
                        ForEach(model.recents, id: \.self) { duration in
                            Button {
                                start(duration: duration)
                            } label: {
                                HStack {
                                    Text(TimeFormatting.countdown(duration))
                                        .foregroundStyle(.primary)
                                    Spacer()
                                    Image(systemName: "play.fill")
                                        .foregroundStyle(.green)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("New Timer")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Start") { start(duration: selectedDuration) }
                        .disabled(selectedDuration == 0)
                }
            }
        }
    }

    private func start(duration: TimeInterval) {
        model.start(duration: duration, label: label, sound: sound)
        dismiss()
    }

    private func presetLabel(_ duration: TimeInterval) -> String {
        let total = Int(duration)
        if total % 3600 == 0 {
            return "\(total / 3600) hr"
        }
        return "\(total / 60) min"
    }
}

/// Three compact wheel pickers for hours, minutes, and seconds, kept centred.
private struct DurationPicker: View {
    @Binding var hours: Int
    @Binding var minutes: Int
    @Binding var seconds: Int

    var body: some View {
        HStack(spacing: 4) {
            wheel(value: $hours, range: 0..<24, unit: "hour")
            wheel(value: $minutes, range: 0..<60, unit: "min")
            wheel(value: $seconds, range: 0..<60, unit: "sec")
        }
        .frame(maxWidth: 320)
    }

    private func wheel(value: Binding<Int>, range: Range<Int>, unit: String) -> some View {
        HStack(spacing: 2) {
            Picker("", selection: value) {
                ForEach(range, id: \.self) { number in
                    Text("\(number)").tag(number)
                }
            }
            .pickerStyle(.wheel)
            .labelsHidden()
            .frame(width: 56)

            Text(unit)
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }
}

#Preview {
    TimersView()
}
