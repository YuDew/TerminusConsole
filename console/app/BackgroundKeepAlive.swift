import Foundation
import AVFoundation
import Combine
import UIKit

/// Keeps the app alive in the background by playing a bundled silent audio
/// loop under the `audio` background mode.  This is the classic sideloaded
/// keep-alive technique; it is not an App Store friendly behaviour.
final class BackgroundKeepAlive: ObservableObject {
    @Published private(set) var isActive = false
    @Published private(set) var errorMessage = ""

    private var player: AVAudioPlayer?
    private var interruptionObserver: NSObjectProtocol?
    private let defaultsKey = "TerminusConsoleBackgroundKeepAlive"

    init() {
        interruptionObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            self?.handleInterruption(notification)
        }
    }

    deinit {
        if let interruptionObserver {
            NotificationCenter.default.removeObserver(interruptionObserver)
        }
    }

    /// Called once when the UI appears.  Only resumes if the user previously
    /// left keep-alive enabled.
    func startIfNeeded() {
        guard !isActive,
              UserDefaults.standard.bool(forKey: defaultsKey) else { return }
        _ = setActive(true)
    }

    @discardableResult
    func setActive(_ active: Bool) -> Bool {
        if active {
            return start()
        }
        stop()
        return true
    }

    private func start() -> Bool {
        guard !isActive else { return true }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default,
                                    options: [.mixWithOthers])
            try session.setActive(true)

            guard let url = Bundle.main.url(forResource: "silence",
                                            withExtension: "wav") else {
                throw NSError(domain: "TerminusConsole", code: 1,
                              userInfo: [NSLocalizedDescriptionKey:
                                "缺少 silence.wav 音频资源。"])
            }
            let player = try AVAudioPlayer(contentsOf: url)
            player.numberOfLoops = -1
            player.volume = 0.01
            player.prepareToPlay()
            guard player.play() else {
                throw NSError(domain: "TerminusConsole", code: 2,
                              userInfo: [NSLocalizedDescriptionKey:
                                "静音音频无法播放。"])
            }
            self.player = player
            isActive = true
            errorMessage = ""
            UserDefaults.standard.set(true, forKey: defaultsKey)
            return true
        } catch {
            player?.stop()
            player = nil
            isActive = false
            errorMessage = error.localizedDescription
            UserDefaults.standard.set(false, forKey: defaultsKey)
            return false
        }
    }

    private func stop() {
        player?.stop()
        player = nil
        isActive = false
        errorMessage = ""
        UserDefaults.standard.set(false, forKey: defaultsKey)
        try? AVAudioSession.sharedInstance().setActive(
            false, options: .notifyOthersOnDeactivation)
    }

    private func handleInterruption(_ notification: Notification) {
        guard let raw = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: raw) else {
            return
        }
        switch type {
        case .ended:
            let optionsRaw = notification.userInfo?[
                AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
            let options = AVAudioSession.InterruptionOptions(rawValue: optionsRaw)
            if isActive, options.contains(.shouldResume) {
                try? AVAudioSession.sharedInstance().setActive(true)
                player?.play()
            }
        case .began:
            break
        @unknown default:
            break
        }
    }
}
