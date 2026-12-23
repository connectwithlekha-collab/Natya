import AVFoundation
import Observation

// MARK: - Tala (rhythm)

/// Plays the tattu kazhi (wooden stick on block) beat and publishes beat times.
@Observable
final class TalaPlayer {
    private(set) var isPlaying = false
    /// Index of the most recent beat, counting from 0.
    private(set) var beat = -1
    private(set) var lastBeatTime: TimeInterval = 0
    var bpm: Double = 56
    var beatsPerCycle = 8
    var volume: Double = 0.7 { didSet { player.volume = Float(volume) } }
    /// Called on the main thread on every beat.
    @ObservationIgnored var onBeat: ((Int) -> Void)?

    @ObservationIgnored private let engine = AVAudioEngine()
    @ObservationIgnored private let player = AVAudioPlayerNode()
    @ObservationIgnored private var accent: AVAudioPCMBuffer?
    @ObservationIgnored private var normal: AVAudioPCMBuffer?
    @ObservationIgnored private var timer: DispatchSourceTimer?
    @ObservationIgnored private let queue = DispatchQueue(label: "natya.tala", qos: .userInteractive)
    @ObservationIgnored private var count = 0

    init() {
        let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)!
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        accent = Self.stick(format: format, pitch: 1350, gain: 0.95)
        normal = Self.stick(format: format, pitch: 1050, gain: 0.7)
    }

    func start() {
        guard !isPlaying else { return }
        do { if !engine.isRunning { try engine.start() } } catch { return }
        player.volume = Float(volume)
        player.play()
        isPlaying = true
        count = 0
        let t = DispatchSource.makeTimerSource(flags: .strict, queue: queue)
        t.schedule(deadline: .now() + 0.35, repeating: 60.0 / bpm, leeway: .milliseconds(1))
        t.setEventHandler { [weak self] in self?.tick() }
        t.resume()
        timer = t
    }

    func stop() {
        timer?.cancel()
        timer = nil
        player.stop()
        runCount = 0
        isPlaying = false
        beat = -1
    }

    /// Wakes the sound engine ahead of time, so the first ting isn't late.
    func prepare() {
        if !engine.isRunning { try? engine.start() }
    }

    /// One stick strike, right now.
    func ting() {
        prepare()
        guard engine.isRunning, let buf = accent else { return }
        player.volume = Float(volume)
        player.scheduleBuffer(buf, at: nil, options: .interrupts, completionHandler: nil)
        player.play()
    }

    // MARK: A steady run of tings

    @ObservationIgnored private var runFrames = 0
    @ObservationIgnored private var runCount = 0
    @ObservationIgnored private var runLead = 0

    /// Plays `count` evenly spaced tings, after `lead` softer ones to count the dancer in. Each one fills its whole slot in the audio
    /// stream, so the spacing is exact and never depends on a timer.
    func run(perSecond: Double, count: Int, lead: Int = 0) {
        endRun()
        prepare()
        guard engine.isRunning, let strike = accent, let slot = Self.slot(strike, perSecond: perSecond),
              let soft = Self.slot(strike, perSecond: perSecond, gain: 0.3) else { return }
        player.volume = Float(volume)
        for _ in 0..<lead { player.scheduleBuffer(soft, at: nil, options: [], completionHandler: nil) }
        for _ in 0..<count { player.scheduleBuffer(slot, at: nil, options: [], completionHandler: nil) }
        runFrames = Int(slot.frameLength)
        runCount = count
        runLead = lead
        player.play()
    }

    func endRun() {
        guard runCount > 0 else { return }
        runCount = 0
        player.stop()
    }

    func holdRun(_ hold: Bool) {
        guard runCount > 0 else { return }
        if hold { player.pause() } else { prepare(); if engine.isRunning { player.play() } }
    }

    /// Seconds since the run began, by the audio clock.
    var runElapsed: Double? {
        guard runCount > 0, player.isPlaying, let node = player.lastRenderTime,
              let t = player.playerTime(forNodeTime: node) else { return nil }
        return max(0, Double(t.sampleTime) / t.sampleRate)
    }

    /// The ting sounding now, counting from 0. Nil in the gap before the next one,
    /// and during the soft tings at the start.
    var runTing: Int? {
        guard runFrames > 0, let e = runElapsed else { return nil }
        let frame = Int(e * 44100)
        let i = frame / runFrames - runLead
        guard i >= 0, i < runCount, frame % runFrames < runFrames * 6 / 10 else { return nil }
        return i
    }

    /// Softens a run while the coach speaks. The tings never stop.
    func soften(_ soft: Bool) {
        guard runCount > 0 else { return }
        let v = Float(volume) * (soft ? 0.45 : 1)
        if player.volume != v { player.volume = v }
    }

    private static func slot(_ strike: AVAudioPCMBuffer, perSecond: Double, gain: Float = 1) -> AVAudioPCMBuffer? {
        let frames = Int(strike.format.sampleRate / max(perSecond, 1))
        guard let buf = AVAudioPCMBuffer(pcmFormat: strike.format, frameCapacity: AVAudioFrameCount(frames)),
              let from = strike.floatChannelData?[0], let to = buf.floatChannelData?[0] else { return nil }
        buf.frameLength = AVAudioFrameCount(frames)
        let n = Int(strike.frameLength)
        for i in 0..<frames { to[i] = i < n ? from[i] * gain : 0 }
        return buf
    }

    func restart() {
        if isPlaying { stop(); start() }
    }

    private func tick() {
        let i = count
        count += 1
        if let buf = (i % 4 == 0 ? accent : normal) {
            player.scheduleBuffer(buf, at: nil, options: [], completionHandler: nil)
        }
        let now = Date().timeIntervalSinceReferenceDate
        DispatchQueue.main.async {
            self.beat = i
            self.lastBeatTime = now
            self.onBeat?(i)
        }
    }

    /// A short, woody click: a decaying sine with a little noise at the attack.
    private static func stick(format: AVAudioFormat, pitch: Double, gain: Double) -> AVAudioPCMBuffer? {
        let frames = AVAudioFrameCount(format.sampleRate * 0.09)
        guard let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames),
              let data = buf.floatChannelData?[0] else { return nil }
        buf.frameLength = frames
        let sr = format.sampleRate
        for n in 0..<Int(frames) {
            let t = Double(n) / sr
            let env = exp(-t * 55)
            let body = sin(2 * .pi * pitch * t) * 0.7 + sin(2 * .pi * pitch * 2.7 * t) * 0.2
            let noise = (Double.random(in: -1...1)) * exp(-t * 400) * 0.5
            data[n] = Float((body * env + noise) * gain)
        }
        return buf
    }
}

// MARK: - Coach voice

/// Plays the coach's recorded lines from Resources/Voice, one file per sentence.
/// The files are made by tools/coach-voice. A line without a file is spoken by the Mac instead.
final class CoachVoice: NSObject, AVAudioPlayerDelegate {
    private let synth = AVSpeechSynthesizer()
    private var last = ""
    private var lastTime = Date.distantPast
    private var queue: [URL] = []
    private var player: AVAudioPlayer?
    var enabled = false

    private lazy var voice: AVSpeechSynthesisVoice? = {
        AVSpeechSynthesisVoice(language: "en-IN") ?? AVSpeechSynthesisVoice(language: "en-GB")
    }()

    var isSpeaking: Bool { player != nil || synth.isSpeaking }

    /// Speaks, but never repeats the same line within a few seconds.
    func say(_ text: String, force: Bool = false) {
        guard enabled else { return }
        if !force, text == last, Date().timeIntervalSince(lastTime) < 8 { return }
        stop()
        last = text
        lastTime = Date()
        let files = Self.sentences(text).map { Res.url(Self.fileName($0), "m4a", in: "Voice") }
        if !files.isEmpty, files.allSatisfy({ $0 != nil }) {
            queue = files.compactMap { $0 }
            playNext()
        } else {
            speak(text)
        }
    }

    func stop() {
        queue = []
        player?.delegate = nil
        player?.stop()
        player = nil
        synth.stopSpeaking(at: .immediate)
    }

    private func playNext() {
        guard !queue.isEmpty else { player = nil; return }
        guard let p = try? AVAudioPlayer(contentsOf: queue.removeFirst()) else { playNext(); return }
        p.delegate = self
        player = p
        if !p.play() { playNext() }
    }

    func audioPlayerDidFinishPlaying(_ finished: AVAudioPlayer, successfully flag: Bool) {
        DispatchQueue.main.async { [weak self] in
            guard let self, finished === self.player else { return }
            self.playNext()
        }
    }

    private func speak(_ text: String) {
        let u = AVSpeechUtterance(string: text)
        u.voice = voice
        u.rate = 0.47
        u.pitchMultiplier = 1.05
        synth.speak(u)
    }

    /// "Lovely work. That's Pataka." becomes two sentences, so parts can be shared.
    static func sentences(_ text: String) -> [String] {
        var out: [String] = [], current = ""
        let chars = Array(text)
        for (i, c) in chars.enumerated() {
            current.append(c)
            if ".!?".contains(c), i + 1 == chars.count || chars[i + 1] == " " {
                out.append(current); current = ""
            }
        }
        out.append(current)
        return out.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    /// "That's Pataka." is kept as "thats-pataka".
    static func fileName(_ sentence: String) -> String {
        sentence.lowercased()
            .replacingOccurrences(of: "\u{2019}", with: "").replacingOccurrences(of: "'", with: "")
            .components(separatedBy: CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyz0123456789").inverted)
            .filter { !$0.isEmpty }.joined(separator: "-")
    }
}

// MARK: - Practice commands

/// What keys, buttons and the thumbs up ask a practice screen to do.
enum PracticeCommand {
    case next, back, again, pause, resume, showMe
}
