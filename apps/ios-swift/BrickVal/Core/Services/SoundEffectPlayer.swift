@preconcurrency import AVFoundation
import Foundation
import OSLog

@MainActor
final class SoundEffectPlayer {
    enum Effect: Sendable {
        case cashRegister
        case bulkModePowerUp
        case bulkResultCashRegister

        var resourceName: String {
            switch self {
            case .cashRegister: "cash-register-kaching"
            case .bulkModePowerUp: "bulk-mode-power-up"
            case .bulkResultCashRegister: "bulk-result-cash-register"
            }
        }

        var fileExtension: String {
            switch self {
            case .cashRegister: "aac"
            case .bulkModePowerUp, .bulkResultCashRegister: "mp3"
            }
        }
    }

    var isEnabled = true
    private let playback = SoundEffectPlayback()

    /// Starting audio can take a third of a second, so it never runs on the main thread.
    func play(_ effect: Effect) {
        guard isEnabled else { return }
        Task { await playback.play(effect) }
    }
}

private actor SoundEffectPlayback {
    private var players: [SoundEffectPlayer.Effect: [AVAudioPlayer]] = [:]
    private let logger = Logger(subsystem: "com.brickval.app", category: "SoundEffects")

    func play(_ effect: SoundEffectPlayer.Effect) {
        guard let url = Bundle.main.url(
            forResource: effect.resourceName,
            withExtension: effect.fileExtension
        ) else {
            logger.error(
                "Missing bundled sound effect: \(effect.resourceName, privacy: .public).\(effect.fileExtension, privacy: .public)"
            )
            return
        }

        do {
            let session = AVAudioSession.sharedInstance()
            // Playback keeps scan feedback audible when the iPhone silent
            // switch is on, while mixWithOthers avoids stopping the user's
            // music or podcast.
            if session.category != .playback || !session.categoryOptions.contains(.mixWithOthers) {
                try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            }
            let player: AVAudioPlayer
            if let ready = players[effect]?.first(where: { !$0.isPlaying }) {
                player = ready
                player.currentTime = 0
            } else {
                guard (players[effect]?.count ?? 0) < 4 else { return }
                try session.setActive(true)
                player = try AVAudioPlayer(contentsOf: url)
                player.prepareToPlay()
                players[effect, default: []].append(player)
            }
            if !player.play() {
                logger.error("Audio player rejected sound effect: \(effect.resourceName, privacy: .public)")
            }
        } catch {
            // Audio feedback must never interrupt a successful scan, but keep
            // the failure visible in the device console for release checks.
            logger.error(
                "Unable to play sound effect \(effect.resourceName, privacy: .public): \(error.localizedDescription, privacy: .public)"
            )
        }
    }
}
