//
//  AlarmView.swift
//  RagebaitClock
//
//  The flagship feature. Lists the user's alarms and lets them add, edit,
//  and delete them — including alarms with "crazy mode" wake-up missions.
//

import SwiftUI

struct AlarmView: View {
    @Environment(AlarmStore.self) private var store

    @State private var isAddingAlarm = false
    @State private var editingAlarm: WakeAlarm?

    var body: some View {
        NavigationStack {
            Group {
                if store.alarms.isEmpty {
                    ContentUnavailableView(
                        "No Alarms Yet",
                        systemImage: "alarm",
                        description: Text("Tap + to schedule your first alarm.")
                    )
                } else {
                    alarmList
                }
            }
            .navigationTitle("Alarms")
            .toolbar {
                if !store.alarms.isEmpty {
                    ToolbarItem(placement: .topBarLeading) {
                        EditButton()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isAddingAlarm = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $isAddingAlarm) {
                AddAlarmView { newAlarm in
                    Task { await store.add(newAlarm) }
                }
            }
            .sheet(item: $editingAlarm) { alarm in
                AddAlarmView(existing: alarm) { updated in
                    Task { await store.update(updated) }
                }
            }
            // Get sheets out of the way so the crazy takeover can present.
            .onChange(of: store.shouldShowCrazyMode) { _, showing in
                if showing {
                    isAddingAlarm = false
                    editingAlarm = nil
                }
            }
        }
    }

    /// Alarms ordered by which fires soonest; disabled ones fall to the bottom
    /// (ordered by time of day among themselves).
    private var sortedAlarms: [WakeAlarm] {
        store.alarms.sorted { first, second in
            switch (first.nextFireDate(), second.nextFireDate()) {
            case let (lhs?, rhs?): return lhs < rhs
            case (_?, nil): return true
            case (nil, _?): return false
            case (nil, nil): return (first.hour, first.minute) < (second.hour, second.minute)
            }
        }
    }

    private var alarmList: some View {
        List {
            ForEach(sortedAlarms) { alarm in
                AlarmRow(alarm: alarm) {
                    editingAlarm = alarm
                }
            }
            .onDelete { offsets in
                let toDelete = offsets.map { sortedAlarms[$0] }
                Task {
                    for alarm in toDelete {
                        await store.delete(alarm)
                    }
                }
            }
        }
    }
}

/// A single row in the alarm list: time, details, and an enable toggle.
/// Tapping the time / details opens the editor.
private struct AlarmRow: View {
    @Environment(AlarmStore.self) private var store
    let alarm: WakeAlarm
    let onEdit: () -> Void

    var body: some View {
        HStack {
            Button(action: onEdit) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(alarm.displayDate, format: .dateTime.hour().minute())
                        .font(.system(size: 40, weight: .light, design: .rounded))

                    HStack(spacing: 6) {
                        if !alarm.label.isEmpty {
                            Text(alarm.label)
                        }
                        Text(alarm.repeatDescription)
                            .foregroundStyle(.secondary)
                    }
                    .font(.footnote)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Spacer()

            // Crazy alarms get an orange switch with a lightning bolt on the knob;
            // normal alarms keep Apple's standard green switch.
            if alarm.isCrazyMode {
                Toggle("Crazy alarm enabled", isOn: enabledBinding)
                    .labelsHidden()
                    .toggleStyle(CrazyToggleStyle())
            } else {
                Toggle("Alarm enabled", isOn: enabledBinding)
                    .labelsHidden()
                    .tint(.green)
            }
        }
        .padding(.vertical, 4)
        .contextMenu {
            if alarm.isCrazyMode {
                Button {
                    store.startCrazyModePreview()
                } label: {
                    Label("Preview Crazy Mode", systemImage: "bolt.fill")
                }
            }
        }
    }

    /// Toggling routes through the store so AlarmKit stays in sync.
    private var enabledBinding: Binding<Bool> {
        Binding(
            get: { alarm.isEnabled },
            set: { newValue in
                Task { await store.setEnabled(newValue, for: alarm) }
            }
        )
    }
}

/// An iOS-style switch for crazy alarms: orange when on, the standard gray
/// when off, with a small glossy 3D lightning bolt on the knob. Sized and
/// animated like the iOS 26 system switch so it sits naturally in the list.
struct CrazyToggleStyle: ToggleStyle {
    private let trackSize = CGSize(width: 63, height: 28)
    private let knobSize = CGSize(width: 37, height: 24)

    func makeBody(configuration: Configuration) -> some View {
        let isOn = configuration.isOn
        let travel = trackSize.width - knobSize.width - 4

        ZStack(alignment: .leading) {
            Capsule()
                .fill(isOn ? Color.orange : CrazyToggleStyle.offTrack)

            Capsule()
                .fill(.white)
                .frame(width: knobSize.width, height: knobSize.height)
                .shadow(color: .black.opacity(0.18), radius: 2.5, x: 0, y: 1.5)
                .overlay { LightningBolt(isOn: isOn) }
                .offset(x: 2 + (isOn ? travel : 0))
        }
        .frame(width: trackSize.width, height: trackSize.height)
        .contentShape(Capsule())
        .onTapGesture {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.72)) {
                configuration.isOn.toggle()
            }
        }
        .sensoryFeedback(.selection, trigger: isOn)
        .animation(.spring(response: 0.3, dampingFraction: 0.72), value: isOn)
        // VoiceOver still treats it as a normal on/off switch.
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }
        }
    }

    /// Matches the system switch's gray track in light and dark mode.
    private static let offTrack = CrazyTheme.dynamic(light: 0xC7C7CC, dark: 0x39393D)
}

/// A small layered lightning bolt that reads as 3D: a dark "depth" copy
/// underneath, a warm gradient face, a glossy highlight on top and a soft
/// glow when switched on. Gray and flat-ish when off.
private struct LightningBolt: View {
    let isOn: Bool

    var body: some View {
        ZStack {
            // Depth: a darker copy nudged down.
            bolt.foregroundStyle(isOn ? Color(red: 0.72, green: 0.29, blue: 0.0) : Color(white: 0.55))
                .offset(x: 0.4, y: 0.9)

            // Face.
            bolt.foregroundStyle(
                LinearGradient(
                    colors: isOn
                        ? [Color(red: 1.0, green: 0.90, blue: 0.36), Color(red: 1.0, green: 0.66, blue: 0.0), Color(red: 1.0, green: 0.45, blue: 0.0)]
                        : [Color(white: 0.86), Color(white: 0.70)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )

            // Gloss on the upper-left edge.
            bolt.foregroundStyle(
                LinearGradient(
                    colors: [.white.opacity(isOn ? 0.75 : 0.55), .clear],
                    startPoint: .topLeading,
                    endPoint: UnitPoint(x: 0.55, y: 0.5)
                )
            )
        }
        // Flatten the layers first so the shadow is drawn once, sharp, not smeared.
        .compositingGroup()
        .shadow(
            color: isOn ? Color(red: 0.45, green: 0.16, blue: 0.0).opacity(0.45) : .black.opacity(0.18),
            radius: 0.5, x: 0, y: 1
        )
        .scaleEffect(isOn ? 1 : 0.92)
        .accessibilityHidden(true)
    }

    private var bolt: some View {
        Image(systemName: "bolt.fill")
            .font(.system(size: 13, weight: .black))
    }
}

#Preview {
    AlarmView()
        .environment(AlarmStore())
}

#Preview("Crazy switch") {
    @Previewable @State var on = true
    VStack(spacing: 20) {
        Toggle("On", isOn: $on).labelsHidden().toggleStyle(CrazyToggleStyle())
        Toggle("Off", isOn: .constant(false)).labelsHidden().toggleStyle(CrazyToggleStyle())
    }
    .padding()
}
