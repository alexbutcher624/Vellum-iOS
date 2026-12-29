import Foundation
import AVFoundation
import Speech
import Combine

/// Manages lecture/meeting audio recording synced with ink strokes, live waveform metering,
/// variable speed playback, and optional on-device Speech transcription.
@MainActor
final class AudioSyncService: NSObject, ObservableObject {
    @Published var isRecording = false
    @Published var isPlaying = false
    @Published var currentTime: TimeInterval = 0
    @Published var duration: TimeInterval = 0
    @Published var playbackRate: Float = 1.0
    @Published var activeRecordingID: UUID?
    @Published var currentMeterLevel: Float = 0
    @Published var liveSamples: [Float] = []
    @Published var statusMessage: String?
    @Published var isTranscribing = false

    private var recorder: AVAudioRecorder?
    private var player: AVAudioPlayer?
    private var meterTimer: Timer?
    private var recordingStartURL: URL?
    private var recordingIDInFlight: UUID?
    private var recordingSamplesBuffer: [Float] = []

    var recordingsDirectory: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let dir = docs.appendingPathComponent("VellumLibrary/Audio", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    func url(for recording: AudioRecording) -> URL {
        recordingsDirectory.appendingPathComponent(recording.filename)
    }

    // MARK: - Recording

    func startRecording(title: String = "Lecture Recording") async -> AudioRecording? {
        let granted = await requestMicrophonePermission()
        guard granted else {
            statusMessage = "Microphone permission is required to record audio."
            return nil
        }

        stopPlayback()
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetooth])
            try session.setActive(true)
        } catch {
            statusMessage = "Could not start audio session."
            return nil
        }

        let recID = UUID()
        let filename = "\(recID.uuidString).m4a"
        let fileURL = recordingsDirectory.appendingPathComponent(filename)

        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: 44100,
            AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
        ]

        do {
            let rec = try AVAudioRecorder(url: fileURL, settings: settings)
            rec.isMeteringEnabled = true
            rec.record()
            recorder = rec
            recordingStartURL = fileURL
            recordingIDInFlight = recID
            activeRecordingID = recID
            recordingSamplesBuffer = []
            liveSamples = []
            currentTime = 0
            duration = 0
            isRecording = true
            statusMessage = nil

            startTimers()
            return AudioRecording(id: recID, title: title, filename: filename, duration: 0)
        } catch {
            statusMessage = "Failed to initialize audio recorder."
            return nil
        }
    }

    func stopRecording(existingTitle: String? = nil) -> AudioRecording? {
        guard isRecording, let rec = recorder, let recID = recordingIDInFlight else { return nil }
        let finalDuration = rec.currentTime
        rec.stop()
        recorder = nil
        isRecording = false
        stopTimers()

        let filename = recordingStartURL?.lastPathComponent ?? "\(recID.uuidString).m4a"
        let downsampled = downsample(recordingSamplesBuffer, targetCount: 64)
        recordingIDInFlight = nil
        activeRecordingID = nil

        return AudioRecording(
            id: recID,
            title: existingTitle ?? formattedDefaultTitle(),
            filename: filename,
            duration: finalDuration,
            createdAt: Date(),
            transcript: [],
            waveformSamples: downsampled
        )
    }

    // MARK: - Playback

    func play(recording: AudioRecording, from timestamp: TimeInterval = 0) {
        if isRecording { _ = stopRecording() }

        let fileURL = url(for: recording)
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            statusMessage = "Audio file not found on device."
            return
        }

        do {
            if activeRecordingID != recording.id || player == nil {
                let session = AVAudioSession.sharedInstance()
                try session.setCategory(.playback, mode: .default)
                try session.setActive(true)
                let p = try AVAudioPlayer(contentsOf: fileURL)
                p.delegate = self
                p.enableRate = true
                p.prepareToPlay()
                player = p
                activeRecordingID = recording.id
                duration = p.duration
            }
            if let p = player {
                p.currentTime = max(0, min(timestamp, p.duration))
                p.rate = playbackRate
                p.play()
                isPlaying = true
                currentTime = p.currentTime
                startTimers()
            }
        } catch {
            statusMessage = "Unable to play recording."
        }
    }

    func togglePlayPause(recording: AudioRecording) {
        if isPlaying && activeRecordingID == recording.id {
            player?.pause()
            isPlaying = false
            stopTimers()
        } else {
            play(recording: recording, from: activeRecordingID == recording.id ? currentTime : 0)
        }
    }

    func seek(to time: TimeInterval) {
        guard let p = player else { return }
        let clamped = max(0, min(time, p.duration))
        p.currentTime = clamped
        currentTime = clamped
    }

    func skip(by seconds: TimeInterval) {
        seek(to: currentTime + seconds)
    }

    func setPlaybackRate(_ rate: Float) {
        playbackRate = rate
        if let p = player, isPlaying {
            p.rate = rate
        }
    }

    func stopPlayback() {
        player?.stop()
        player = nil
        isPlaying = false
        stopTimers()
    }

    func deleteFile(for recording: AudioRecording) {
        if activeRecordingID == recording.id {
            stopPlayback()
            activeRecordingID = nil
        }
        try? FileManager.default.removeItem(at: url(for: recording))
    }

    // MARK: - Transcription (Apple Speech)

    func transcribe(recording: AudioRecording) async -> [TranscriptSegment] {
        let authStatus = await requestSpeechPermission()
        guard authStatus == .authorized else {
            statusMessage = "Speech recognition permission is required for transcription."
            return []
        }

        let fileURL = url(for: recording)
        guard FileManager.default.fileExists(atPath: fileURL.path),
              let recognizer = SFSpeechRecognizer(), recognizer.isAvailable else {
            statusMessage = "On-device speech recognizer is currently unavailable."
            return []
        }

        isTranscribing = true
        defer { isTranscribing = false }

        let request = SFSpeechURLRecognitionRequest(url: fileURL)
        request.shouldReportPartialResults = false
        if recognizer.supportsOnDeviceRecognition {
            request.requiresOnDeviceRecognition = true
        }

        return await withCheckedContinuation { continuation in
            var didResume = false
            recognizer.recognitionTask(with: request) { result, error in
                guard !didResume else { return }
                if let result, result.isFinal {
                    didResume = true
                    let segments = self.groupSegments(result.bestTranscription.segments)
                    continuation.resume(returning: segments)
                } else if error != nil {
                    didResume = true
                    continuation.resume(returning: [])
                }
            }
        }
    }

    private func groupSegments(_ raw: [SFTranscriptionSegment]) -> [TranscriptSegment] {
        var result: [TranscriptSegment] = []
        var buffer: [String] = []
        var segStart: TimeInterval = 0
        var segEnd: TimeInterval = 0

        for s in raw {
            if buffer.isEmpty {
                segStart = s.timestamp
            }
            buffer.append(s.substring)
            segEnd = s.timestamp + s.duration
            if buffer.count >= 10 || s.substring.hasSuffix(".") {
                result.append(TranscriptSegment(
                    text: buffer.joined(separator: " "),
                    timestamp: segStart,
                    duration: max(0.5, segEnd - segStart)
                ))
                buffer.removeAll()
            }
        }
        if !buffer.isEmpty {
            result.append(TranscriptSegment(
                text: buffer.joined(separator: " "),
                timestamp: segStart,
                duration: max(0.5, segEnd - segStart)
            ))
        }
        return result
    }

    // MARK: - Helpers

    private func startTimers() {
        stopTimers()
        meterTimer = Timer.scheduledTimer(withTimeInterval: 0.08, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.tick()
            }
        }
    }

    private func stopTimers() {
        meterTimer?.invalidate()
        meterTimer = nil
    }

    private func tick() {
        if isRecording, let rec = recorder {
            rec.updateMeters()
            let power = rec.averagePower(forChannel: 0)
            let normalized = max(0.05, min(1.0, (power + 55.0) / 55.0))
            currentMeterLevel = normalized
            currentTime = rec.currentTime
            recordingSamplesBuffer.append(normalized)
            liveSamples.append(normalized)
            if liveSamples.count > 48 {
                liveSamples.removeFirst()
            }
        } else if isPlaying, let p = player {
            currentTime = p.currentTime
            duration = p.duration
        }
    }

    private func downsample(_ samples: [Float], targetCount: Int) -> [Float] {
        guard !samples.isEmpty else { return Array(repeating: 0.2, count: targetCount) }
        if samples.count <= targetCount { return samples }
        let bucket = Double(samples.count) / Double(targetCount)
        return (0..<targetCount).map { i in
            let start = Int(Double(i) * bucket)
            let end = min(samples.count, Int(Double(i + 1) * bucket))
            let slice = samples[start..<max(start + 1, end)]
            return slice.reduce(0, +) / Float(slice.count)
        }
    }

    private func formattedDefaultTitle() -> String {
        let df = DateFormatter()
        df.dateFormat = "MMM d, h:mm a"
        return "Recording \(df.string(from: Date()))"
    }

    private func requestMicrophonePermission() async -> Bool {
        await withCheckedContinuation { continuation in
            AVAudioSession.sharedInstance().requestRecordPermission { granted in
                continuation.resume(returning: granted)
            }
        }
    }

    private func requestSpeechPermission() async -> SFSpeechRecognizerAuthorizationStatus {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status)
            }
        }
    }
}

extension AudioSyncService: AVAudioPlayerDelegate {
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor [weak self] in
            self?.isPlaying = false
            self?.currentTime = 0
            self?.stopTimers()
        }
    }
}
