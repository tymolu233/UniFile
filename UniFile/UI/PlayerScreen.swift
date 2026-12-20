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
            .padding()
        }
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
            }
            if session.startPosition > 0 {
                await avPlayer.seek(to: CMTime(seconds: session.startPosition, preferredTimescale: 600))
            }
            avPlayer.play()
        }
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

    private func timeLabel(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "00:00" }
        let total = Int(seconds)
        return String(format: "%02d:%02d", total / 60, total % 60)
    }
}
