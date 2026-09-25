//
//  AlarmSound.swift
//  RagebaitClock
//
//  The set of sounds a user can choose for an alarm or timer, plus a small
//  reusable picker screen.
//
//  Each non-default case is backed by an audio file bundled under Sounds/
//  (e.g. "Radar.wav"). To add more, drop a "<Name>.wav" (or .caf/.aiff, ≤30s)
//  into the app target and add a matching case — scheduling and preview pick it
//  up automatically.
//

import ActivityKit
import SwiftUI

enum AlarmSound: String, CaseIterable, Codable, Identifiable {
    case `default` = "Default"
    case radar = "Radar"
    case beep = "Beep"
    case pulse = "Pulse"
    case chime = "Chime"
    case siren = "Siren"
    case bells = "Bells"
    case waves = "Waves"
    case cosmic = "Cosmic"

    var id: String { rawValue }
    var displayName: String { rawValue }

    /// The supported extensions to look for, in priority order.
    private static let extensions = ["caf", "wav", "aiff", "m4a"]

    /// The bundled file name for this sound, e.g. "Radar.wav", if one exists.
    var fileName: String? {
        guard self != .default else { return nil }
        for ext in Self.extensions where Bundle.main.url(forResource: rawValue, withExtension: ext) != nil {
            return "\(rawValue).\(ext)"
        }
        return nil
    }

    /// The bundled file URL, used for in-app preview.
    var fileURL: URL? {
        guard self != .default else { return nil }
        for ext in Self.extensions {
            if let url = Bundle.main.url(forResource: rawValue, withExtension: ext) {
                return url
            }
        }
        return nil
    }

    /// The AlarmKit sound to play — the bundled tone if present, else the
    /// system default so scheduling always succeeds.
    var alertSound: AlertConfiguration.AlertSound {
        if let fileName {
            return .named(fileName)
        }
        return .default
    }
}

/// A checklist for picking a sound. Push it with a `NavigationLink`.
struct SoundPickerView: View {
    @Binding var selection: AlarmSound

    var body: some View {
        List(AlarmSound.allCases) { sound in
            Button {
                selection = sound
                SoundPlayer.shared.preview(sound)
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
        .onDisappear { SoundPlayer.shared.stop() }
    }
}
