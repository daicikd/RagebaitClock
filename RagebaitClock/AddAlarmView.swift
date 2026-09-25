//
//  AddAlarmView.swift
//  RagebaitClock
//
//  A form for creating or editing an alarm: time, label, repeat days, and
//  whether it's a "crazy mode" alarm.
//

import SwiftUI

struct AddAlarmView: View {
    /// The alarm being edited, or nil when creating a new one.
    let existing: WakeAlarm?

    /// Called with the finished alarm when the user taps Save.
    let onSave: (WakeAlarm) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var time: Date
    @State private var label: String
    @State private var repeatDays: Set<Int>
    @State private var isCrazyMode: Bool
    @State private var sound: AlarmSound

    init(existing: WakeAlarm? = nil, onSave: @escaping (WakeAlarm) -> Void) {
        self.existing = existing
        self.onSave = onSave

        // Seed the form from the existing alarm, if any.
        let initialTime = existing.map {
            Calendar.current.date(bySettingHour: $0.hour, minute: $0.minute, second: 0, of: Date()) ?? Date()
        } ?? Date()
        _time = State(initialValue: initialTime)
        _label = State(initialValue: existing?.label ?? "")
        _repeatDays = State(initialValue: existing?.repeatDays ?? [])
        _isCrazyMode = State(initialValue: existing?.isCrazyMode ?? false)
        _sound = State(initialValue: existing?.sound ?? .default)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DatePicker(
                        "Time",
                        selection: $time,
                        displayedComponents: .hourAndMinute
                    )
                    .datePickerStyle(.wheel)
                    .labelsHidden()
                    .frame(maxWidth: .infinity)
                }

                Section {
                    TextField("Label", text: $label)
                    RepeatDayPicker(selection: $repeatDays)
                    NavigationLink {
                        SoundPickerView(selection: $sound)
                    } label: {
                        HStack {
                            Text("Sound")
                            Spacer()
                            Text(sound.displayName)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Section {
                    Toggle("Crazy Mode", isOn: $isCrazyMode)
                } footer: {
                    Text("When this alarm rings, you'll have to complete a wake-up mission to stop it — and it keeps coming back until you do.")
                }
            }
            .navigationTitle(existing == nil ? "Add Alarm" : "Edit Alarm")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        save()
                        dismiss()
                    }
                }
            }
        }
    }

    private func save() {
        let components = Calendar.current.dateComponents([.hour, .minute], from: time)
        let alarm = WakeAlarm(
            // Preserve the id (and enabled state) when editing.
            id: existing?.id ?? UUID(),
            hour: components.hour ?? 0,
            minute: components.minute ?? 0,
            label: label.trimmingCharacters(in: .whitespaces),
            repeatDays: repeatDays,
            isEnabled: existing?.isEnabled ?? true,
            isCrazyMode: isCrazyMode,
            sound: sound
        )
        onSave(alarm)
    }
}

/// A row of seven toggleable circles for choosing which days an alarm repeats.
private struct RepeatDayPicker: View {
    @Binding var selection: Set<Int>

    // 1 = Sunday ... 7 = Saturday, matching WakeAlarm's convention.
    private let days = Array(1...7)
    private let symbols = Calendar.current.veryShortWeekdaySymbols // index 0 == Sunday

    var body: some View {
        HStack {
            ForEach(days, id: \.self) { day in
                let isOn = selection.contains(day)
                Button {
                    if isOn {
                        selection.remove(day)
                    } else {
                        selection.insert(day)
                    }
                } label: {
                    Text(symbols[day - 1])
                        .font(.footnote.weight(.semibold))
                        .frame(width: 34, height: 34)
                        .background(isOn ? Color.accentColor : Color(.secondarySystemFill))
                        .foregroundStyle(isOn ? .white : .primary)
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.vertical, 4)
    }
}

#Preview {
    AddAlarmView { _ in }
}
