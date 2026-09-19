//
//  TimeFormatting.swift
//  RagebaitClock
//
//  Small helpers for rendering elapsed / remaining durations as strings.
//

import Foundation

enum TimeFormatting {
    /// Formats elapsed time as MM:SS.CC (or H:MM:SS.CC past an hour).
    static func stopwatch(_ interval: TimeInterval) -> String {
        let clamped = max(0, interval)
        let hours = Int(clamped) / 3600
        let minutes = (Int(clamped) % 3600) / 60
        let seconds = Int(clamped) % 60
        let centiseconds = Int((clamped - floor(clamped)) * 100)

        if hours > 0 {
            return String(format: "%d:%02d:%02d.%02d", hours, minutes, seconds, centiseconds)
        }
        return String(format: "%02d:%02d.%02d", minutes, seconds, centiseconds)
    }

    /// Formats remaining countdown time as MM:SS (or H:MM:SS past an hour).
    static func countdown(_ interval: TimeInterval) -> String {
        let total = Int(ceil(max(0, interval)))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60

        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        }
        return String(format: "%02d:%02d", minutes, seconds)
    }
}
