//
//  AlarmSound.swift
//  RagebaitClock
//
//  The set of sounds a user can choose for an alarm or timer, plus a small
//  reusable picker screen.
//
//  NOTE: AlarmKit only actually plays `.default` or a `.named(...)` sound that
//  points to an audio file bundled in the app. Until we add those audio files,
//  every choice maps to the system default sound when scheduling — the user's
//  selection is still remembered so it "just works" once the files are added.
//

import SwiftUI

enum AlarmSound: String, CaseIterable, Codable, Identifiable {
    case `default` = "Default"
    case radar = "Radar"
    case chimes = "Chimes"
    case beacon = "Beacon"
    case waves = "Waves"
    case cosmic = "Cosmic"

    var id: String { rawValue }
    var displayName: String { rawValue }
}

/// A checklist for picking a sound. Push it with a `NavigationLink`.
struct SoundPickerView: View {
    @Binding var selection: AlarmSound

    var body: some View {
        List(AlarmSound.allCases) { sound in
            Button {
                selection = sound
            } label: {
                HStack {
                    Text(sound.displayName)
                        .foregroundStyle(.primary)
                    Spacer()
                    if sound == selection {
                        Image(systemName: "checkmark")
                            .foregroundStyle(.tint)
                    }
                }
            }
        }
        .navigationTitle("Sound")
        .navigationBarTitleDisplayMode(.inline)
    }
}
