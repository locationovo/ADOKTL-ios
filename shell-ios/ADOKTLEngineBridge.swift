import Foundation
import AVFoundation
import ADOKTL

final class ADOKTLEngineBridge {
    static let shared = ADOKTLEngineBridge()

    private(set) var audioConfig: AudioConfig
    private(set) var hitsoundManager: HitsoundManager

    private let audioEngine = AVAudioEngine()
    private let playerNode = AVAudioPlayerNode()
    private var engineAttached = false
    private var isSynthesizing = false

    private init() {
        let config = AudioConfig(
            useOGGCompression: false,
            bufferSize: 4096,
            sampleRate: 44100
        )
        self.audioConfig = config
        self.hitsoundManager = HitsoundManager(
            defaultType: .kick,
            defaultVolume: 100,
            audioConfig: config
        )
    }

    private func ensureAudioEngine(sampleRate: Double, channels: AVAudioChannelCount) {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try? session.setActive(true)

        if !engineAttached {
            audioEngine.attach(playerNode)
            engineAttached = true
        }

        let format = AVAudioFormat(
            standardFormatWithSampleRate: sampleRate,
            channels: channels
        )
        if let format {
            audioEngine.disconnectNodeOutput(playerNode)
            audioEngine.connect(playerNode, to: audioEngine.mainMixerNode, format: format)
        }

        if !audioEngine.isRunning {
            try? audioEngine.start()
        }
    }

    func startCoreModules(completion: @escaping (String) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }
            DebugLog.log("Bridge startCoreModules begin")

            let bundleURL = Bundle.main.bundleURL
            let fm = FileManager.default
            let dirs = ["assets", "sounds", "i18n"]
            let foundDirs = dirs.filter { name in
                var isDir: ObjCBool = false
                let url = bundleURL.appendingPathComponent(name)
                return fm.fileExists(atPath: url.path, isDirectory: &isDir) && isDir.boolValue
            }
            DebugLog.log("Bundle dirs found: \(foundDirs)")

            let bundledKeys = PcmMixer.shared.BUNDLED_HITSOUNDS
            let soundsURL = bundleURL.appendingPathComponent("sounds")
            let wavFiles = (try? fm.contentsOfDirectory(at: soundsURL, includingPropertiesForKeys: nil))?
                .filter { $0.pathExtension.lowercased() == "wav" } ?? []
            DebugLog.log("PcmMixer keys=\(bundledKeys.count), bundle wav files=\(wavFiles.count)")

            self.hitsoundManager.setEnabled(enabled: true)
            let enabled = self.hitsoundManager.isEnabled
            let defaultType = self.hitsoundManager.getDefaultType()
            let defaultVolume = self.hitsoundManager.getDefaultVolume()
            let kickLen = HitsoundManager.companion.getHitSampleLength(
                type: defaultType,
                sampleRate: self.audioConfig.sampleRate
            )

            let parser = ParserX(json: #"{"engine":"adoktl","status":"ready"}"#, endSection: nil)
            let parsed = parser.parseObject()

            let summary = "ADOKTL Core Ready | enabled=\(enabled) vol=\(defaultVolume) kickSamples=\(kickLen) wavs=\(wavFiles.count) dirs=\(foundDirs.count)/\(dirs.count) json=\(parsed ?? [:])"
            DebugLog.log(summary)

            DispatchQueue.main.async {
                completion(summary)
            }
        }
    }

    func synthesizeAndPlayDemo(completion: @escaping (String) -> Void) {
        guard !isSynthesizing else {
            DebugLog.log("Synthesis already in progress")
            return
        }
        isSynthesizing = true

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }
            defer { self.isSynthesizing = false }

            // 若 sounds 目录存在 wav 文件，顺便验证 PcmMixer.decodeWavPcmOrNull
            let soundsURL = Bundle.main.bundleURL.appendingPathComponent("sounds")
            if let firstWav = (try? FileManager.default.contentsOfDirectory(at: soundsURL, includingPropertiesForKeys: nil))?
                .first(where: { $0.pathExtension.lowercased() == "wav" }),
               let rawData = try? Data(contentsOf: firstWav) {
                let bytes = [UInt8](rawData)
                let ktBytes = KotlinByteArray(size: Int32(bytes.count))
                for i in 0..<bytes.count {
                    ktBytes.set(index: Int32(i), value: Int8(bitPattern: bytes[i]))
                }
                if let decoded = PcmMixer.shared.decodeWavPcmOrNull(bytes: ktBytes, speed: 1.0) {
                    DebugLog.log("Decoded wav \(firstWav.lastPathComponent) -> pcm bytes=\(decoded.size)")
                }
            }

            self.hitsoundManager.setEnabled(enabled: true)
            let kickGroup = TimestampGroup(
                type: .kick,
                volume: 100,
                timestamps: [0.0, 0.25, 0.50, 0.75]
            )
            let snareGroup = TimestampGroup(
                type: .snare,
                volume: 90,
                timestamps: [0.125, 0.375, 0.625, 0.875]
            )
            let groups: [TimestampGroup] = [kickGroup, snareGroup]

            DebugLog.log("Pre-synthesizing 8 demo hits over 1.0s...")
            final class ResultBox {
                var message: String?
            }
            let box = ResultBox()
            let sem = DispatchSemaphore(value: 0)
            Task { [weak self] in
                guard let self else {
                    sem.signal()
                    return
                }
                do {
                    try await self.hitsoundManager.preSynthesize(
                        groups: groups,
                        totalDuration: 1.0,
                        onProgress: nil
                    )
                } catch {
                    let msg = "preSynthesize error: \(error.localizedDescription)"
                    DebugLog.log(msg)
                    box.message = msg
                }
                sem.signal()
            }
            sem.wait()
            if let msg = box.message {
                DispatchQueue.main.async { completion(msg) }
                return
            }

            guard let mixBuffer = self.hitsoundManager.getSynthesizedData() else {
                let msg = "Synthesize returned nil buffer"
                DebugLog.log(msg)
                DispatchQueue.main.async { completion(msg) }
                return
            }

            let channels = Int(mixBuffer.channels)
            let frameCount = Int(mixBuffer.length)
            let sampleRate = Double(mixBuffer.sampleRate)
            let duration = mixBuffer.getDuration()

            DebugLog.log("MixBuffer ready: ch=\(channels) sr=\(Int(sampleRate)) frames=\(frameCount) dur=\(String(format: "%.2fs", duration))")

            if frameCount > 0, channels > 0,
               let pcmBuffer = AVAudioPCMBuffer(
                   pcmFormat: AVAudioFormat(
                       standardFormatWithSampleRate: sampleRate,
                       channels: AVAudioChannelCount(channels)
                   )!,
                   frameCapacity: AVAudioFrameCount(frameCount)
               ) {
                pcmBuffer.frameLength = AVAudioFrameCount(frameCount)
                if let floatData = pcmBuffer.floatChannelData {
                    for ch in 0..<channels {
                        let dst = floatData[ch]
                        for i in 0..<frameCount {
                            dst[i] = 0
                        }
                    }
                    let rawArray = mixBuffer.data
                    for ch in 0..<min(channels, Int(rawArray.size)) {
                        if let kotlinFloatArray = rawArray.get(index: Int32(ch)) {
                            let dst = floatData[ch]
                            let copyCount = min(frameCount, Int(kotlinFloatArray.size))
                            for i in 0..<copyCount {
                                dst[i] = kotlinFloatArray.get(index: Int32(i))
                            }
                        }
                    }
                }

                DispatchQueue.main.async {
                    self.ensureAudioEngine(sampleRate: sampleRate, channels: AVAudioChannelCount(channels))
                    self.playerNode.stop()
                    self.playerNode.scheduleBuffer(pcmBuffer, at: nil, options: [], completionHandler: nil)
                    self.playerNode.play()
                    DebugLog.log("Playing synthesized demo pattern via AVAudioEngine")
                }
            }

            let status = "Synthesized \(frameCount) frames (\(String(format: "%.2fs", duration))) & played"
            DispatchQueue.main.async {
                completion(status)
            }
        }
    }

    func toggleHitsoundEnabled() -> Bool {
        let next = !hitsoundManager.isEnabled
        hitsoundManager.setEnabled(enabled: next)
        DebugLog.log("HitsoundManager enabled -> \(next)")
        return next
    }
}
