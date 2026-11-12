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

    /// Plays a preview of a sound, stopping automatically after `duration`.
    /// Picking another sound or leaving the screen stops it sooner.
    func preview(_ sound: AlarmSound, duration: TimeInterval = 30) {
        stop() // always silence the previous preview first, even for Default
        guard let url = sound.fileURL else { return }
        
        try? AVAudioSession.sharedInstance().setCategory(.playback, options: [.duckOthers])
        try? AVAudioSession.sharedInstance().setActive(true)

        player = try? AVAudioPlayer(contentsOf: url)
        player?.numberOfLoops = -1
        player?.play()

        let work = DispatchWorkItem { [weak self] in self?.stop() }
        autoStop = work
        DispatchQueue.main.asyncAfter(deadline: .now() + duration, execute: work)
    }
    
    /// Loops an alarm sound until `stop()` is called — used by the crazy-mode
    /// screen. Plays through the silent switch. Sounds without a file of their
    /// own (Default) fall back to the bundled Siren.
    func startLooping(_ sound: AlarmSound) {
        guard let url = sound.fileURL ?? AlarmSound.loopFallback.fileURL else { return }
        stop()

        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)

        player = try? AVAudioPlayer(contentsOf: url)
        player?.numberOfLoops = -1
        player?.volume = 1
        player?.play()
    }

    func stop() {
        autoStop?.cancel()
        autoStop = nil
        player?.stop()
        player = nil
    }
}
