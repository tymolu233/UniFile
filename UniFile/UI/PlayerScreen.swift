import AVFoundation
import AVKit
import SwiftUI

struct PlayerScreen: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    let session: PlaybackSession

    @State private var player: AVPlayer?
    @State private var timeObserver: Any?
    @StateObject private var mpvState = MPVPlaybackState()
    @State private var speed: Double = 1
    @State private var playbackError: String?
    @State private var avTracks: [AudioTrack] = []
    @State private var selectedAVTrack: Int?

    private let speeds: [Double] = [0.5, 1, 1.25, 1.5, 2]

    var body: some View {
        ZStack(alignment: .topLeading) {
            Group {
                if session.backend == .avPlayer {
                    VideoPlayer(player: player)
                        .onAppear(perform: startAVPlayer)
                        .onDisappear(perform: stopAVPlayer)
                } else {
                    ZStack(alignment: .bottom) {
                        MPVPlayerView(url: session.url, startPosition: session.startPosition, state: mpvState) { time, duration in
                            model.saveProgress(session: session, position: time, duration: duration)
                        }
                        mpvControls
                    }
                }
            }
            .ignoresSafeArea()

            HStack {
                Button(L10n.t("player.close")) {
                    stopAVPlayer()
                    if session.backend == .mpv {
                        model.saveProgress(session: session, position: mpvState.time, duration: mpvState.duration)
                    }
                    dismiss()
                    model.playback = nil
                }
                .padding()
                .background(.ultraThinMaterial)
                .clipShape(Capsule())

                Spacer()

                Menu {
                    ForEach(speeds, id: \.self) { value in
                        Button(speedLabel(value)) { applySpeed(value) }
                    }
                } label: {
                    Text(speedLabel(speed))
                        .padding()
                        .background(.ultraThinMaterial)
                        .clipShape(Capsule())
                }

                if !audioTracks.isEmpty {
                    Menu {
                        ForEach(audioTracks) { track in
                            Button(track.title) { selectAudioTrack(track.id) }
                        }
                    } label: {
                        Text(L10n.t("player.audioTrack"))
                            .padding()
                            .background(.ultraThinMaterial)
                            .clipShape(Capsule())
                    }
                }
            }
            .padding()

            if let message = playbackError ?? mpvState.errorMessage {
                Text(message)
                    .padding()
                    .background(.ultraThinMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .padding()
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            }
        }
        .onAppear(perform: activateAudioSession)
    }

    private var audioTracks: [AudioTrack] {
        session.backend == .avPlayer ? avTracks : mpvState.tracks
    }

    private var mpvControls: some View {
        VStack(spacing: 8) {
            HStack {
                Button(mpvState.paused ? L10n.t("player.play") : L10n.t("player.pause")) {
                    mpvState.togglePause()
                }
                Text(timeLabel(mpvState.time))
                    .font(.caption.monospacedDigit())
                Slider(
                    value: Binding(
                        get: { mpvState.duration > 0 ? mpvState.time / mpvState.duration : 0 },
                        set: { mpvState.seek(to: $0 * mpvState.duration) }
                    ),
                    in: 0...1
                )
                Text(timeLabel(mpvState.duration))
                    .font(.caption.monospacedDigit())
            }
            .padding(.horizontal)
            .padding(.vertical, 10)
            .background(.ultraThinMaterial)
        }
    }

    private func startAVPlayer() {
        let avPlayer = AVPlayer(url: session.url)
        player = avPlayer
        timeObserver = avPlayer.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 2, preferredTimescale: 600),
            queue: .main
        ) { [weak model] time in
            let duration = avPlayer.currentItem?.duration.seconds ?? 0
            if time.seconds.isFinite {
                Task { @MainActor in
                    model?.saveProgress(session: session, position: time.seconds, duration: duration.isFinite ? duration : 0)
                }
            }
        }
        Task { @MainActor in
            if let item = avPlayer.currentItem {
                while item.status == .unknown {
                    try? await Task.sleep(nanoseconds: 50_000_000)
                }
                if item.status == .failed {
                    playbackError = item.error?.localizedDescription ?? L10n.t("error.avPlayback")
                    return
                }
                loadAVTracks(from: item)
            }
            if session.startPosition > 0 {
                await avPlayer.seek(to: CMTime(seconds: session.startPosition, preferredTimescale: 600))
            }
            avPlayer.play()
            avPlayer.rate = Float(speed)
        }
    }

    private func loadAVTracks(from item: AVPlayerItem) {
        guard let group = item.asset.mediaSelectionGroup(forMediaCharacteristic: .audible) else {
            avTracks = []
            return
        }
        avTracks = group.options.enumerated().map { index, option in
            AudioTrack(id: index, title: option.displayName)
        }
        if let selected = item.currentMediaSelection.selectedMediaOption(in: group),
           let index = group.options.firstIndex(of: selected) {
            selectedAVTrack = index
        }
    }

    private func selectAudioTrack(_ id: Int) {
        if session.backend == .mpv {
            mpvState.selectTrack(id)
            return
        }
        guard let item = player?.currentItem,
              let group = item.asset.mediaSelectionGroup(forMediaCharacteristic: .audible),
              group.options.indices.contains(id) else { return }
        item.select(group.options[id], in: group)
        selectedAVTrack = id
    }

    private func stopAVPlayer() {
        guard let player else { return }
        if let timeObserver {
            player.removeTimeObserver(timeObserver)
            self.timeObserver = nil
        }
        let position = player.currentTime().seconds
        let duration = player.currentItem?.duration.seconds ?? 0
        if position.isFinite {
            model.saveProgress(session: session, position: position, duration: duration.isFinite ? duration : 0)
        }
        player.pause()
    }

    private func applySpeed(_ value: Double) {
        speed = value
        if session.backend == .avPlayer {
            player?.rate = Float(value)
        } else {
            mpvState.setSpeed(value)
        }
    }

    private func activateAudioSession() {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
        try? AVAudioSession.sharedInstance().setActive(true)
    }

    private func speedLabel(_ value: Double) -> String {
        value == 1 ? "1x" : String(format: "%gx", value)
    }

    private func timeLabel(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "00:00" }
        let total = Int(seconds)
        return String(format: "%02d:%02d", total / 60, total % 60)
    }
}
