import AVFoundation
import AppIntents

/// Đọc bằng giọng en-US có sẵn của máy.
final class GlanceSpeaker: NSObject, AVSpeechSynthesizerDelegate {
  static let shared = GlanceSpeaker()
  private let synth = AVSpeechSynthesizer()
  private var done: [ObjectIdentifier: () -> Void] = [:]

  private override init() {
    super.init()
    synth.delegate = self
  }

  /// Trả về false nếu máy không có giọng en-US. Gọi trên main thread.
  @discardableResult
  func speak(_ text: String, rate: Double, completion: @escaping () -> Void = {}) -> Bool {
    guard let voice = AVSpeechSynthesisVoice(language: "en-US") else {
      completion()
      return false
    }
    if synth.isSpeaking { synth.stopSpeaking(at: .immediate) }
    let session = AVAudioSession.sharedInstance()
    try? session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
    try? session.setActive(true)
    let u = AVSpeechUtterance(string: text)
    u.voice = voice
    u.rate = AVSpeechUtteranceDefaultSpeechRate * Float(rate)
    done[ObjectIdentifier(u)] = completion
    synth.speak(u)
    return true
  }

  private func finish(_ u: AVSpeechUtterance) {
    DispatchQueue.main.async {
      self.done.removeValue(forKey: ObjectIdentifier(u))?()
      if !self.synth.isSpeaking {
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
      }
    }
  }

  func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) { finish(u) }
  func speechSynthesizer(_ s: AVSpeechSynthesizer, didCancel u: AVSpeechUtterance) { finish(u) }
}

/// Nút loa trên widget. Vì là AudioPlaybackIntent nên iOS chạy perform() trong
/// tiến trình của APP -> file này phải thuộc cả hai target Runner và GlanceWidget.
/// Khi máy còn khóa (chưa Face ID), iOS không chạy nút trên widget.
@available(iOS 17.0, *)
struct SpeakWordIntent: AudioPlaybackIntent {
  static var title: LocalizedStringResource = "Speak English word"
  static var isDiscoverable: Bool = false

  @Parameter(title: "Word")
  var text: String

  init() {}
  init(text: String) { self.text = text }

  func perform() async throws -> some IntentResult {
    let word = text
    let rate = GlanceDeck.load()?.rate ?? 0.9
    await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
      DispatchQueue.main.async {
        GlanceSpeaker.shared.speak(word, rate: rate) { c.resume() }
      }
    }
    return .result()
  }
}
