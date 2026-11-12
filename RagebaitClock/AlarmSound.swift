//
//  AlarmSound.swift
//  RagebaitClock
//
//  The sounds a user can choose for an alarm or timer, plus the picker screen.
//
//  Built-in sounds are audio files bundled under Sounds/ (e.g. "Radar.wav").
//  To add one, drop a "<Name>.wav" (or .caf/.aiff, ≤30s) into Sounds/ and add
//  its name to `bold` or `classic` below.
//
//  Users can also import their OWN ringtone (any audio file). It's converted
//  to a ≤30s .caf in the app's Library/Sounds folder — the place AlarmKit
//  looks for custom sounds besides the app bundle.
//
//  Saved as a plain string ("Radar", "Default", "custom:Custom-1A2B.caf"), so
//  alarms and timers saved by earlier versions keep loading unchanged.
//

import ActivityKit
import AVFoundation
import SwiftUI
import UniformTypeIdentifiers

struct AlarmSound: Hashable, Identifiable, Codable {
    /// "Default", a bundled sound's file name without extension, or
    /// "custom:<file name in Library/Sounds>".
    let id: String

    nonisolated init(id: String) { self.id = id }

    static let `default` = AlarmSound(id: "Default")

    /// Loud, hard-to-ignore tones — shown first in the picker.
    static let bold: [AlarmSound] = [
        "SOS", "Ambulance", "Police", "AirRaid", "FireAlarm",
        "Klaxon", "RedAlert", "Buzzer", "RapidBeeper", "Siren",
    ].map(AlarmSound.init(id:))

    /// The original, gentler set.
    static let classic: [AlarmSound] = [
        "Radar", "Beep", "Pulse", "Chime", "Bells", "Waves", "Cosmic",
    ].map(AlarmSound.init(id:))

    /// Used when looping a sound in-app that has no file of its own (Default).
    static let loopFallback = AlarmSound(id: "Siren")

    // MARK: Custom sounds

    private static let customPrefix = "custom:"

    var isCustom: Bool { id.hasPrefix(Self.customPrefix) }

    /// The file name in Library/Sounds for a custom sound.
    var customFileName: String? {
        isCustom ? String(id.dropFirst(Self.customPrefix.count)) : nil
    }

    static func custom(fileName: String) -> AlarmSound {
        AlarmSound(id: customPrefix + fileName)
    }

    // MARK: Display

    var displayName: String {
        if let customFileName {
            return CustomSoundLibrary.shared.name(for: customFileName) ?? "My Sound"
        }
        switch id {
        case "SOS": return "SOS"
        case "AirRaid": return "Air Raid"
        case "FireAlarm": return "Fire Alarm"
        case "RedAlert": return "Red Alert"
        case "RapidBeeper": return "Rapid Beeper"
        default: return id
        }
    }

    // MARK: Files

    /// The supported extensions to look for, in priority order.
    private static let extensions = ["caf", "wav", "aiff", "m4a"]

    /// The file name AlarmKit should play, e.g. "Radar.wav", if the file exists.
    var fileName: String? {
        if let customFileName {
            return CustomSoundLibrary.shared.exists(customFileName) ? customFileName : nil
        }
        guard self != .default else { return nil }
        for ext in Self.extensions where Bundle.main.url(forResource: id, withExtension: ext) != nil {
            return "\(id).\(ext)"
        }
        return nil
    }

    /// The file URL, used for in-app preview and in-app looping.
    var fileURL: URL? {
        if let customFileName {
            let url = CustomSoundLibrary.shared.url(for: customFileName)
            return FileManager.default.fileExists(atPath: url.path) ? url : nil
        }
        guard self != .default else { return nil }
        for ext in Self.extensions {
            if let url = Bundle.main.url(forResource: id, withExtension: ext) {
                return url
            }
        }
        return nil
    }

    /// The AlarmKit sound to play — the chosen file if present, else the system
    /// default so scheduling always succeeds (e.g. a deleted custom sound).
    var alertSound: AlertConfiguration.AlertSound {
        if let fileName {
            return .named(fileName)
        }
        return .default
    }

    // MARK: Codable as a single string (backwards compatible)

    init(from decoder: Decoder) throws {
        id = try decoder.singleValueContainer().decode(String.self)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(id)
    }
}

// MARK: - Custom sound library

/// Ringtones the user imported. Files live in Library/Sounds; their display
/// names are kept in UserDefaults.
@Observable
final class CustomSoundLibrary {
    static let shared = CustomSoundLibrary()

    struct Entry: Codable, Hashable {
        let fileName: String
        var name: String
    }

    private(set) var entries: [Entry] = []

    private let defaultsKey = "custom_sounds"

    /// AlarmKit (like notifications) can only play custom files up to 30s.
    static let maxDuration: Double = 30

    enum ImportError: LocalizedError {
        case unreadable, empty
        var errorDescription: String? {
            switch self {
            case .unreadable: "That file couldn't be read as audio."
            case .empty: "That audio file is empty."
            }
        }
    }

    private init() {
        if let data = UserDefaults.standard.data(forKey: defaultsKey),
           let saved = try? JSONDecoder().decode([Entry].self, from: data) {
            entries = saved.filter { exists($0.fileName) }
        }
    }

    var sounds: [AlarmSound] { entries.map { .custom(fileName: $0.fileName) } }

    var directory: URL {
        let library = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0]
        let dir = library.appendingPathComponent("Sounds", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    func url(for fileName: String) -> URL { directory.appendingPathComponent(fileName) }
    func exists(_ fileName: String) -> Bool { FileManager.default.fileExists(atPath: url(for: fileName).path) }
    func name(for fileName: String) -> String? { entries.first { $0.fileName == fileName }?.name }

    /// Copies any audio file the user picked (mp3, m4a, wav, …) into
    /// Library/Sounds as an uncompressed .caf, trimmed to 30 seconds.
    func importSound(from source: URL) throws -> AlarmSound {
        let didAccess = source.startAccessingSecurityScopedResource()
        defer { if didAccess { source.stopAccessingSecurityScopedResource() } }

        let input: AVAudioFile
        do { input = try AVAudioFile(forReading: source) } catch { throw ImportError.unreadable }

        let format = input.processingFormat
        let maxFrames = AVAudioFramePosition(format.sampleRate * Self.maxDuration)
        let totalFrames = min(input.length, maxFrames)
        guard totalFrames > 0 else { throw ImportError.empty }

        let fileName = "Custom-\(UUID().uuidString.prefix(8)).caf"
        let destination = url(for: fileName)
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: format.sampleRate,
            AVNumberOfChannelsKey: format.channelCount,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsNonInterleaved: false,
        ]

        do {
            let output = try AVAudioFile(
                forWriting: destination,
                settings: settings,
                commonFormat: format.commonFormat,
                interleaved: format.isInterleaved
            )
            let chunk: AVAudioFrameCount = 32_768
            guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: chunk) else {
                throw ImportError.unreadable
            }
            var written: AVAudioFramePosition = 0
            while written < totalFrames {
                let toRead = AVAudioFrameCount(min(AVAudioFramePosition(chunk), totalFrames - written))
                try input.read(into: buffer, frameCount: toRead)
                if buffer.frameLength == 0 { break }
                try output.write(from: buffer)
                written += AVAudioFramePosition(buffer.frameLength)
            }
        } catch {
            try? FileManager.default.removeItem(at: destination)
            throw (error as? ImportError) ?? ImportError.unreadable
        }

        let name = source.deletingPathExtension().lastPathComponent
        entries.append(Entry(fileName: fileName, name: name))
        save()
        return .custom(fileName: fileName)
    }

    /// Removes an imported sound. Alarms still pointing at it fall back to the
    /// system default sound automatically.
    func delete(_ sound: AlarmSound) {
        guard let fileName = sound.customFileName else { return }
        try? FileManager.default.removeItem(at: url(for: fileName))
        entries.removeAll { $0.fileName == fileName }
        save()
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(entries) else { return }
        UserDefaults.standard.set(data, forKey: defaultsKey)
    }
}

// MARK: - Picker

/// A checklist for picking a sound. Push it with a `NavigationLink`.
struct SoundPickerView: View {
    @Binding var selection: AlarmSound

    @State private var library = CustomSoundLibrary.shared
    @State private var isImporting = false
    @State private var importError: String?

    var body: some View {
        List {
            Section("Bold & Loud") {
                ForEach(AlarmSound.bold) { row($0) }
            }

            Section {
                ForEach(library.sounds) { row($0) }
                    .onDelete { offsets in
                        for sound in offsets.map({ library.sounds[$0] }) {
                            if selection == sound { selection = .default }
                            library.delete(sound)
                        }
                    }

                Button {
                    SoundPlayer.shared.stop()
                    isImporting = true
                } label: {
                    Label("Add Your Own Ringtone…", systemImage: "plus.circle.fill")
                }
            } header: {
                Text("My Ringtones")
            } footer: {
                Text("Pick any audio file from Files (mp3, m4a, wav…). Only the first 30 seconds are used — that's the iOS limit for alarm sounds.")
            }

            Section("Classic") {
                row(.default)
                ForEach(AlarmSound.classic) { row($0) }
            }
        }
        .navigationTitle("Sound")
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear { SoundPlayer.shared.stop() }
        .fileImporter(isPresented: $isImporting, allowedContentTypes: [.audio]) { result in
            switch result {
            case .success(let url):
                do {
                    let sound = try library.importSound(from: url)
                    selection = sound
                    SoundPlayer.shared.preview(sound)
                } catch {
                    importError = error.localizedDescription
                }
            case .failure(let error):
                importError = error.localizedDescription
            }
        }
        .alert("Couldn't Add Ringtone", isPresented: Binding(
            get: { importError != nil },
            set: { if !$0 { importError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(importError ?? "")
        }
    }

    private func row(_ sound: AlarmSound) -> some View {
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
}
