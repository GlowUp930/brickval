import Testing
@testable import BrickVal

struct SoundEffectPlayerTests {
    /// The first sound plays as the price appears. Starting audio took a third of a second there.
    @Test @MainActor func theFirstSoundDoesNotHoldUpTheScreen() {
        let player = SoundEffectPlayer()

        let took = ContinuousClock().measure { player.play(.cashRegister) }

        #expect(took < .milliseconds(16))
    }
}
