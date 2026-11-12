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
                        if alarm.isCrazyMode {
                            Label("CRAZY", systemImage: "bolt.fill")
                                .font(.caption2.weight(.heavy))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(Color.orange, in: Capsule())
                        }
                    }
                    .font(.footnote)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Spacer()

            Toggle("Enabled", isOn: enabledBinding)
                .labelsHidden()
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

#Preview {
    AlarmView()
        .environment(AlarmStore())
}
