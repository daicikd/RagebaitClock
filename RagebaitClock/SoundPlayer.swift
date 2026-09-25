//
//  SoundPlayer.swift
//  RagebaitClock
//
//  Previews an alarm / timer sound in the picker. Only one preview plays at a
//  time — starting a new one stops the previous.
//
//  Previews use the sound's bundled audio file (e.g. "Radar.caf"). Sounds with
//  no bundled file — like Default, which uses the system alarm tone — can't be
//  previewed in-app, so preview simply does nothing for them.
//

import AVFoundation

@MainActor
final class SoundPlayer {
    static let shared = SoundPlayer()

    private var player: AVAudioPlayer?
    private var autoStop: DispatchWorkItem?

    /// Plays a short preview of a sound, stopping automatically after `duration`.
    func preview(_ sound: AlarmSound, duration: TimeInterval = 3) {
        guard let url = sound.fileURL else { return }
        stop()

        try? AVAudioSession.sharedInstance().setCategory(.playback, options: [.duckOthers])
        try? AVAudioSession.sharedInstance().setActive(true)

        player = try? AVAudioPlayer(contentsOf: url)
        player?.numberOfLoops = -1
        player?.play()

        let work = DispatchWorkItem { [weak self] in self?.stop() }
        autoStop = work
        DispatchQueue.main.asyncAfter(deadline: .now() + duration, execute: work)
    }

    func stop() {
        autoStop?.cancel()
        autoStop = nil
        player?.stop()
        player = nil
    }
}
