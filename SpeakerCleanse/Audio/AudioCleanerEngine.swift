import AVFoundation
import Combine
import Foundation
import os
import UIKit

/// Snapshot of live audio engine telemetry polled by the UI.
struct EngineTelemetry: Sendable {
    var activeFrequency: Double = 165.0
    var outputLevel: Float = 0.0
    var isFadingOut: Bool = false
}

/// Lock-protected state shared between the UI main actor and the real-time audio render thread.
private final class AudioRenderState: @unchecked Sendable {
    struct MutableState {
        var isPlaying: Bool = false
        var config: SynthesisConfig = CleaningPreset.waterEject.synthesisConfig
        var stereoChannel: StereoChannel = .both
        var synthesizer: ToneSynthesizer = ToneSynthesizer()
        var currentLevel: Float = 0.0
        var activeFrequency: Double = 165.0
    }

    private let lock = OSAllocatedUnfairLock(initialState: MutableState())

    func configure(config: SynthesisConfig, channel: StereoChannel) {
        lock.withLock { state in
            state.config = config
            state.stereoChannel = channel
        }
    }

    func setPlaying(_ playing: Bool, resetPhase: Bool) {
        lock.withLock { state in
            state.isPlaying = playing
            if resetPhase {
                state.synthesizer.reset()
                state.currentLevel = 0.0
            }
        }
    }

    func render(frameCount: AVAudioFrameCount, sampleRate: Double, bufferList: UnsafeMutableAudioBufferListPointer) {
        lock.withLock { state in
            let gains = state.stereoChannel.gains
            var peak: Float = 0.0

            for frame in 0..<Int(frameCount) {
                let mono = state.synthesizer.nextSample(
                    config: state.config,
                    sampleRate: sampleRate,
                    isActive: state.isPlaying
                )
                let absSample = abs(mono)
                if absSample > peak { peak = absSample }

                if bufferList.count >= 2 {
                    if let leftPtr = bufferList[0].mData?.assumingMemoryBound(to: Float.self) {
                        leftPtr[frame] = mono * gains.left
                    }
                    if let rightPtr = bufferList[1].mData?.assumingMemoryBound(to: Float.self) {
                        rightPtr[frame] = mono * gains.right
                    }
                } else if let monoPtr = bufferList[0].mData?.assumingMemoryBound(to: Float.self) {
                    monoPtr[frame] = mono
                }
            }

            state.currentLevel = state.currentLevel * 0.65 + peak * 0.35
            state.activeFrequency = state.synthesizer.currentFrequency
        }
    }

    func readTelemetry() -> EngineTelemetry {
        lock.withLock { state in
            EngineTelemetry(
                activeFrequency: state.activeFrequency,
                outputLevel: state.currentLevel,
                isFadingOut: !state.isPlaying && state.synthesizer.masterEnvelope > 0.001
            )
        }
    }
}

@MainActor
final class AudioCleanerEngine: ObservableObject {
    @Published var selectedPreset: CleaningPreset = .waterEject {
        didSet {
            if selectedPreset != .custom {
                activeConfig = selectedPreset.synthesisConfig
                cycleDuration = selectedPreset.defaultDuration
                speakerTarget = selectedPreset.defaultSpeakerTarget
                stereoChannel = .both
                if !isRunning {
                    remainingTime = cycleDuration
                }
            }
            pushConfigToRenderThread()
        }
    }

    @Published var customConfig: SynthesisConfig = CleaningPreset.custom.synthesisConfig {
        didSet {
            if selectedPreset == .custom {
                activeConfig = customConfig
                pushConfigToRenderThread()
            }
        }
    }

    @Published private(set) var activeConfig: SynthesisConfig = CleaningPreset.waterEject.synthesisConfig
    @Published var speakerTarget: SpeakerTarget = .mainSpeaker {
        didSet {
            guard oldValue != speakerTarget else { return }
            let wasRunning = isRunning
            if wasRunning {
                stop()
            }
            teardownAudioGraph()
            if wasRunning {
                start()
            }
        }
    }
    @Published var stereoChannel: StereoChannel = .both {
        didSet {
            pushConfigToRenderThread()
        }
    }
    @Published var cycleDuration: TimeInterval = 45 {
        didSet {
            if !isRunning {
                remainingTime = cycleDuration
            }
        }
    }
    @Published var hapticsEnabled: Bool = true

    @Published private(set) var isRunning: Bool = false
    @Published private(set) var remainingTime: TimeInterval = 45
    @Published private(set) var liveFrequency: Double = 165
    @Published private(set) var outputLevel: Float = 0.0
    @Published private(set) var systemVolume: Float = 1.0
    @Published private(set) var connectedExternalRouteName: String?
    @Published private(set) var lastErrorMessage: String?

    var progress: Double {
        guard cycleDuration > 0 else { return 0 }
        return max(0.0, min(1.0, (cycleDuration - remainingTime) / cycleDuration))
    }

    private let audioEngine = AVAudioEngine()
    private let renderState = AudioRenderState()
    private var sourceNode: AVAudioSourceNode?
    private var telemetryTimer: Timer?
    private var volumeObservation: NSKeyValueObservation?
    private var routeChangeObserver: NSObjectProtocol?
    private var interruptionObserver: NSObjectProtocol?
    private var lastTickDate: Date?
    private let hapticsManager: HapticsManager

    init(hapticsManager: HapticsManager? = nil) {
        self.hapticsManager = hapticsManager ?? HapticsManager()
        setupAudioSessionObservers()
        refreshAudioRouteStatus()
        pushConfigToRenderThread()
    }

    deinit {
        telemetryTimer?.invalidate()
        volumeObservation?.invalidate()
        if let routeChangeObserver {
            NotificationCenter.default.removeObserver(routeChangeObserver)
        }
        if let interruptionObserver {
            NotificationCenter.default.removeObserver(interruptionObserver)
        }
    }

    func toggleCleaning() {
        if isRunning {
            stop()
        } else {
            start()
        }
    }

    func start() {
        lastErrorMessage = nil
        do {
            try configureAudioSession()
            try startAudioEngineIfNeeded()
        } catch {
            lastErrorMessage = "Audio setup failed: \(error.localizedDescription)"
            return
        }

        if remainingTime <= 0.2 {
            remainingTime = cycleDuration
        }

        pushConfigToRenderThread()
        renderState.setPlaying(true, resetPhase: false)
        isRunning = true
        lastTickDate = Date()
        UIApplication.shared.isIdleTimerDisabled = true

        if hapticsEnabled {
            hapticsManager.startPulsePattern(pulseRateHz: activeConfig.pulseRateHz)
        }

        startTelemetryTimer()
    }

    func stop() {
        isRunning = false
        renderState.setPlaying(false, resetPhase: false)
        hapticsManager.stop()
        UIApplication.shared.isIdleTimerDisabled = false

        // Keep telemetry draining briefly for the 30ms fade-out, then halt engine cleanly.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak self] in
            guard let self, !self.isRunning else { return }
            self.telemetryTimer?.invalidate()
            self.telemetryTimer = nil
            self.outputLevel = 0.0
            self.audioEngine.pause()
        }
    }

    func resetCycle() {
        stop()
        remainingTime = cycleDuration
        renderState.setPlaying(false, resetPhase: true)
    }

    /// Plays a brief 1.5-second diagnostic test chime/tone on the selected stereo channel.
    func playTestTone(frequency: Double, channel: StereoChannel) {
        selectedPreset = .custom
        stereoChannel = channel
        customConfig = SynthesisConfig(
            waveform: .sine,
            baseFrequency: frequency,
            sweepEndFrequency: frequency,
            sweepPeriodSeconds: 2.0,
            pulseRateHz: 0.0,
            pulseDutyCycle: 1.0,
            amplitude: 0.72,
            harmonicBlend: 0.0
        )
        cycleDuration = 2.0
        remainingTime = 2.0
        start()
    }

    private func pushConfigToRenderThread() {
        renderState.configure(config: activeConfig, channel: stereoChannel)
        if isRunning {
            if hapticsEnabled {
                hapticsManager.startPulsePattern(pulseRateHz: activeConfig.pulseRateHz)
            } else {
                hapticsManager.stop()
            }
        }
    }

    private func configureAudioSession() throws {
        let session = AVAudioSession.sharedInstance()
        switch speakerTarget {
        case .mainSpeaker:
            try session.setCategory(.playback, mode: .default, options: [])
            try session.setActive(true)
        case .earpiece:
            try session.setCategory(.playAndRecord, mode: .default, options: [])
            try? session.setAllowHapticsAndSystemSoundsDuringRecording(true)
            try session.setActive(true)
            try session.overrideOutputAudioPort(.none)
        }
        systemVolume = session.outputVolume
        refreshAudioRouteStatus()
    }

    private func teardownAudioGraph() {
        audioEngine.stop()
        if let node = sourceNode {
            audioEngine.detach(node)
            sourceNode = nil
        }
        audioEngine.reset()
    }

    private func startAudioEngineIfNeeded() throws {
        if sourceNode == nil {
            let mainMixer = audioEngine.mainMixerNode
            let outputFormat = audioEngine.outputNode.outputFormat(forBus: 0)
            let sessionRate = AVAudioSession.sharedInstance().sampleRate
            let sampleRate = outputFormat.sampleRate > 0
                ? outputFormat.sampleRate
                : (sessionRate > 0 ? sessionRate : 48_000.0)
            guard let format = AVAudioFormat(
                commonFormat: .pcmFormatFloat32,
                sampleRate: sampleRate,
                channels: 2,
                interleaved: false
            ) else {
                throw NSError(
                    domain: "SpeakerCleanse.Audio",
                    code: -1,
                    userInfo: [NSLocalizedDescriptionKey: "Unable to create stereo PCM audio format."]
                )
            }

            let stateRef = renderState
            let node = AVAudioSourceNode(format: format) { _, _, frameCount, audioBufferList -> OSStatus in
                let ablPointer = UnsafeMutableAudioBufferListPointer(audioBufferList)
                stateRef.render(frameCount: frameCount, sampleRate: sampleRate, bufferList: ablPointer)
                return noErr
            }

            audioEngine.attach(node)
            audioEngine.connect(node, to: mainMixer, format: format)
            mainMixer.outputVolume = 1.0
            sourceNode = node
        }

        if !audioEngine.isRunning {
            audioEngine.prepare()
            try audioEngine.start()
        }
    }

    private func startTelemetryTimer() {
        telemetryTimer?.invalidate()
        let timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.tickTelemetry()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        telemetryTimer = timer
    }

    private func tickTelemetry() {
        let telemetry = renderState.readTelemetry()
        liveFrequency = telemetry.activeFrequency
        outputLevel = telemetry.outputLevel

        guard isRunning else { return }
        let now = Date()
        let elapsed = now.timeIntervalSince(lastTickDate ?? now)
        lastTickDate = now

        remainingTime = max(0, remainingTime - elapsed)
        if remainingTime <= 0 {
            hapticsManager.notifyCompletion()
            resetCycle()
        }
    }

    private func setupAudioSessionObservers() {
        let session = AVAudioSession.sharedInstance()
        systemVolume = session.outputVolume

        volumeObservation = session.observe(\.outputVolume, options: [.new]) { [weak self] session, _ in
            let newVol = session.outputVolume
            Task { @MainActor [weak self] in
                self?.systemVolume = newVol
            }
        }

        routeChangeObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: session,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshAudioRouteStatus()
            }
        }

        interruptionObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: session,
            queue: .main
        ) { [weak self] notification in
            guard let info = notification.userInfo,
                  let rawType = info[AVAudioSessionInterruptionTypeKey] as? UInt,
                  let type = AVAudioSession.InterruptionType(rawValue: rawType) else { return }
            Task { @MainActor [weak self] in
                if type == .began {
                    self?.stop()
                }
            }
        }
    }

    func refreshAudioRouteStatus() {
        let outputs = AVAudioSession.sharedInstance().currentRoute.outputs
        let externalPortTypes: Set<AVAudioSession.Port> = [
            .bluetoothA2DP, .bluetoothHFP, .bluetoothLE,
            .headphones, .headsetMic, .airPlay, .carAudio, .usbAudio
        ]
        if let external = outputs.first(where: { externalPortTypes.contains($0.portType) }) {
            connectedExternalRouteName = external.portName
        } else {
            connectedExternalRouteName = nil
        }
    }
}
