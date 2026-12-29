import SwiftUI

/// Lecture & meeting audio recording drawer with live waveform bars, variable speed playback,
/// stroke-sync indicator, and on-device Apple Speech transcription.
struct AudioDrawerView: View {
    @Binding var notebook: Notebook
    @ObservedObject var audioService: AudioSyncService
    var onCommit: () -> Void
    var onClose: () -> Void

    @State private var selectedRecordingID: UUID?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                HStack(spacing: 8) {
                    Circle()
                        .fill(audioService.isRecording ? VellumTheme.vermilion : VellumTheme.sage)
                        .frame(width: 9, height: 9)
                    Text(audioService.isRecording ? "Recording Synced with Ink" : "Audio Studio")
                        .font(.subheadline.weight(.semibold))
                }
                Spacer()

                if audioService.isRecording {
                    Text(formatTime(audioService.currentTime))
                        .font(VellumTheme.mono(13, weight: .semibold))
                        .foregroundStyle(VellumTheme.vermilion)
                    Button {
                        if let saved = audioService.stopRecording() {
                            notebook.recordings.insert(saved, at: 0)
                            selectedRecordingID = saved.id
                            onCommit()
                            VellumTheme.successHaptic()
                        }
                    } label: {
                        Label("Stop", systemImage: "stop.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(VellumTheme.vermilion, in: Capsule())
                    }
                } else {
                    Button {
                        Task {
                            if let _ = await audioService.startRecording() {
                                VellumTheme.lightImpact()
                            }
                        }
                    } label: {
                        Label("Record", systemImage: "mic.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(VellumTheme.vermilion, in: Capsule())
                    }
                }

                Button(action: onClose) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
            }

            if let msg = audioService.statusMessage {
                Text(msg)
                    .font(.caption)
                    .foregroundStyle(VellumTheme.vermilion)
            }

            // Live Waveform while recording
            if audioService.isRecording {
                HStack(alignment: .center, spacing: 3) {
                    ForEach(Array(audioService.liveSamples.enumerated()), id: \.offset) { _, sample in
                        Capsule()
                            .fill(VellumTheme.vermilion.opacity(0.85))
                            .frame(width: 4, height: max(6, CGFloat(sample) * 38))
                    }
                    Spacer()
                }
                .frame(height: 42)
                .animation(.linear(duration: 0.08), value: audioService.liveSamples.count)
            }

            // Saved recordings list
            if notebook.recordings.isEmpty && !audioService.isRecording {
                Text("Record while writing to link every pen stroke to the exact lecture timestamp. Tap Audio Seek tool later to jump back instantly.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 4)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(notebook.recordings) { rec in
                            recordingCard(rec)
                        }
                    }
                }
            }

            // Active Recording Transcript View
            if let recID = selectedRecordingID ?? audioService.activeRecordingID,
               let recIdx = notebook.recordings.firstIndex(where: { $0.id == recID }) {
                let rec = notebook.recordings[recIdx]
                HStack {
                    Text("Transcript · \(rec.title)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button {
                        Task {
                            let segments = await audioService.transcribe(recording: rec)
                            notebook.recordings[recIdx].transcript = segments
                            onCommit()
                        }
                    } label: {
                        if audioService.isTranscribing {
                            ProgressView().controlSize(.small)
                        } else {
                            Label(rec.transcript.isEmpty ? "Transcribe" : "Re-transcribe", systemImage: "waveform.and.magnifyingglass")
                                .font(.caption2.weight(.semibold))
                        }
                    }
                }

                if !rec.transcript.isEmpty {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(rec.transcript) { seg in
                                Button {
                                    audioService.play(recording: rec, from: seg.timestamp)
                                } label: {
                                    HStack(alignment: .top, spacing: 8) {
                                        Text(formatTime(seg.timestamp))
                                            .font(VellumTheme.mono(10))
                                            .foregroundStyle(VellumTheme.sapphire)
                                            .frame(width: 42, alignment: .leading)
                                        Text(seg.text)
                                            .font(.caption)
                                            .foregroundStyle(VellumTheme.inkPrimary)
                                            .multilineTextAlignment(.leading)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .frame(maxHeight: 100)
                }
            }
        }
        .padding(14)
        .vellumGlassPill(cornerRadius: 20)
    }

    private func recordingCard(_ rec: AudioRecording) -> some View {
        let isActive = audioService.activeRecordingID == rec.id
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Button {
                    selectedRecordingID = rec.id
                    audioService.togglePlayPause(recording: rec)
                } label: {
                    Image(systemName: (isActive && audioService.isPlaying) ? "pause.circle.fill" : "play.circle.fill")
                        .font(.system(size: 24))
                        .foregroundStyle(VellumTheme.sapphire)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(rec.title)
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                    Text(formatTime(isActive ? audioService.currentTime : rec.duration))
                        .font(VellumTheme.mono(10))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Menu {
                    ForEach([Float(0.75), 1.0, 1.25, 1.5, 2.0], id: \.self) { rate in
                        Button("\(String(format: "%.2g", rate))× Speed") {
                            audioService.setPlaybackRate(rate)
                        }
                    }
                    Divider()
                    Button(role: .destructive) {
                        audioService.deleteFile(for: rec)
                        notebook.recordings.removeAll { $0.id == rec.id }
                        onCommit()
                    } label: {
                        Label("Delete Recording", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .foregroundStyle(.secondary)
                }
            }
            if isActive {
                HStack(spacing: 8) {
                    Button { audioService.skip(by: -15) } label: {
                        Image(systemName: "gobackward.15").font(.caption)
                    }
                    Slider(
                        value: Binding(get: { audioService.currentTime }, set: { audioService.seek(to: $0) }),
                        in: 0...max(0.1, audioService.duration)
                    )
                    Button { audioService.skip(by: 15) } label: {
                        Image(systemName: "goforward.15").font(.caption)
                    }
                }
            }
        }
        .padding(10)
        .frame(width: 240)
        .background(VellumTheme.surfacePrimary, in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(isActive ? VellumTheme.sapphire : VellumTheme.hairline, lineWidth: 1)
        )
    }

    private func formatTime(_ t: TimeInterval) -> String {
        let total = max(0, Int(t))
        return String(format: "%02d:%02d", total / 60, total % 60)
    }
}
