import AVFoundation
import SwiftUI
import UIKit

/// 系统语音合成，离线可用，不依赖网络和音频文件
final class Speech: ObservableObject {
    private let synth = AVSpeechSynthesizer()
    private var configured = false

    private func configure() {
        guard !configured else { return }
        configured = true
        let s = AVAudioSession.sharedInstance()
        // .playback 让静音键拨下时也能出声
        try? s.setCategory(.playback, mode: .spokenAudio,
                           options: [.duckOthers, .mixWithOthers])
        try? s.setActive(true)
    }

    func say(_ text: String, accent: String, slow: Bool = false) {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        configure()
        let lang = accent == "uk" ? "en-GB" : "en-US"
        let u = AVSpeechUtterance(string: t)
        u.voice = AVSpeechSynthesisVoice(language: lang)
        u.rate = slow ? 0.34 : 0.45
        u.pitchMultiplier = 1.0
        if synth.isSpeaking {
            synth.stopSpeaking(at: .immediate)
        }
        synth.speak(u)
    }

    func stop() {
        if synth.isSpeaking {
            synth.stopSpeaking(at: .immediate)
        }
    }

    var isSpeaking: Bool { synth.isSpeaking }
}

/// 触感反馈
enum Haptics {
    static func tap() {
        let g = UIImpactFeedbackGenerator(style: .light)
        g.impactOccurred()
    }

    static func success() {
        let g = UINotificationFeedbackGenerator()
        g.notificationOccurred(.success)
    }

    static func warn() {
        let g = UINotificationFeedbackGenerator()
        g.notificationOccurred(.warning)
    }
}
