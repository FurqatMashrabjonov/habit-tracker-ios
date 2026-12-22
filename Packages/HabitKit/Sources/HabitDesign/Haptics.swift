import Foundation
#if os(iOS)
import AVFoundation
import CoreHaptics
import UIKit
#endif

/// The app's taps, matched to Android's: a light tick for a step or an undo, and for marking
/// something done a firm click and two fading ticks, like a box snapping shut.
@MainActor
public enum Haptics {
    #if os(iOS)
    // Made once, by `warmUp` off the main thread or by the first tap: a lazy static waits for the other.
    nonisolated(unsafe) private static let engine: CHHapticEngine? = {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return nil }
        let e = try? CHHapticEngine()
        e?.isAutoShutdownEnabled = true
        e?.resetHandler = { [weak e] in try? e?.start() }
        return e
    }()

    /// Android: PRIMITIVE_CLICK 1.0, TICK 0.6 after 60 ms, TICK 0.3 after another 50 ms.
    nonisolated(unsafe) private static let snap: CHHapticPattern? = try? CHHapticPattern(events: [
        (0.0, 1.0, 0.7), (0.06, 0.6, 0.9), (0.11, 0.3, 0.9),
    ].map { at, intensity, sharpness in
        CHHapticEvent(eventType: .hapticTransient, parameters: [
            CHHapticEventParameter(parameterID: .hapticIntensity, value: Float(intensity)),
            CHHapticEventParameter(parameterID: .hapticSharpness, value: Float(sharpness)),
        ], relativeTime: at)
    }, parameters: [])

    /// A 10 ms click (Kenney "Interface Sounds", CC0) with the done tap, as on Android. The ambient
    /// category keeps it quiet when the ring/silent switch is on and never stops the user's music.
    nonisolated(unsafe) private static let player: AVAudioPlayer? = {
        guard let url = Bundle.main.url(forResource: "done_tick", withExtension: "wav") else { return nil }
        try? AVAudioSession.sharedInstance().setCategory(.ambient)
        let p = try? AVAudioPlayer(contentsOf: url)
        p?.volume = 0.8
        p?.prepareToPlay()
        return p
    }()

    private static func click() {
        guard let player else { return }
        player.currentTime = 0
        player.play()
    }
    #endif

    /// Loads the sound and the haptic engine ahead of the first check, which otherwise froze for a moment.
    nonisolated public static func warmUp() {
        #if os(iOS)
        Task.detached(priority: .utility) {
            _ = (player, snap)
            try? await engine?.start()
        }
        #endif
    }

    public static func done() {
        #if os(iOS)
        click()
        if let engine, let snap, (try? engine.start()) != nil, let player = try? engine.makePlayer(with: snap), (try? player.start(atTime: 0)) != nil { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        #endif
    }

    /// A step toward the day's count: firmer the closer it gets.
    public static func step(_ share: Double) {
        #if os(iOS)
        UIImpactFeedbackGenerator(style: .rigid).impactOccurred(intensity: 0.35 + 0.5 * min(share, 1))
        #endif
    }

    /// Every habit of the day done, or a milestone: six quick taps that grow, then one deep one.
    public static func cheer() {
        #if os(iOS)
        let events = (0..<6).map { i in (Double(i) * 0.07, 0.3 + Double(i) * 0.09, 0.5) } + [(0.5, 1.0, 0.25)]
        let pattern = try? CHHapticPattern(events: events.map { at, intensity, sharpness in
            CHHapticEvent(eventType: .hapticTransient, parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: Float(intensity)),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: Float(sharpness)),
            ], relativeTime: at)
        }, parameters: [])
        if let engine, let pattern, (try? engine.start()) != nil, let player = try? engine.makePlayer(with: pattern), (try? player.start(atTime: 0)) != nil { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        #endif
    }

    /// A switch.
    public static func tick() {
        #if os(iOS)
        UISelectionFeedbackGenerator().selectionChanged()
        #endif
    }

    /// Something dropped into its place.
    public static func land() {
        #if os(iOS)
        UIImpactFeedbackGenerator(style: .medium).impactOccurred(intensity: 0.8)
        #endif
    }

    /// Undoing a done check.
    public static func undo() {
        #if os(iOS)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
    }
}
