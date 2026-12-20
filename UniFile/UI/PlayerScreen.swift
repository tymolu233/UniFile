import AVKit
import SwiftUI

struct PlayerScreen: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    let session: PlaybackSession

    @State private var player: AVPlayer?

    var body: some View {
        ZStack(alignment: .topLeading) {
            Group {
                if session.backend == .avPlayer {
                    VideoPlayer(player: player)
                        .onAppear(perform: startAVPlayer)
                        .onDisappear(perform: stopAVPlayer)
                } else {
                    MPVPlayerView(url: session.url, startPosition: session.startPosition) { time, duration in
                        model.saveProgress(session: session, position: time, duration: duration)
                    }
                }
            }
            .ignoresSafeArea()

            Button("关闭") {
                stopAVPlayer()
                dismiss()
                model.playback = nil
            }
            .padding()
            .background(.ultraThinMaterial)
            .clipShape(Capsule())
            .padding()
        }
    }

    private func startAVPlayer() {
        let avPlayer = AVPlayer(url: session.url)
        player = avPlayer
        if session.startPosition > 1 {
            avPlayer.seek(to: CMTime(seconds: session.startPosition, preferredTimescale: 600))
        }
        avPlayer.play()
    }

    private func stopAVPlayer() {
        guard let player else { return }
        let position = player.currentTime().seconds
        let duration = player.currentItem?.duration.seconds ?? 0
        if position.isFinite {
            model.saveProgress(session: session, position: position, duration: duration.isFinite ? duration : 0)
        }
        player.pause()
    }
}
