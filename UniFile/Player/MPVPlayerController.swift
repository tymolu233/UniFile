import Foundation
import Libmpv
import SwiftUI
import UIKit

protocol MPVPlayerControllerDelegate: AnyObject {
    func mpvPlayer(_ player: MPVPlayerController, didUpdateTime time: Double, duration: Double)
    func mpvPlayerDidFinish(_ player: MPVPlayerController)
}

final class MPVPlayerController: UIViewController {
    weak var playbackDelegate: MPVPlayerControllerDelegate?
    var startPosition: Double = 0

    private let metalLayer = MetalLayer()
    private var mpv: OpaquePointer?
    private let queue = DispatchQueue(label: "unifile.mpv", qos: .userInitiated)
    private var pendingURL: URL?
    private var progressTimer: Timer?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        metalLayer.frame = view.bounds
        metalLayer.contentsScale = UIScreen.main.nativeScale
        metalLayer.framebufferOnly = true
        metalLayer.backgroundColor = UIColor.black.cgColor
        view.layer.addSublayer(metalLayer)
        setupMpv()
        if let pendingURL {
            loadFile(pendingURL)
        }
        progressTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            self?.publishProgress()
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        metalLayer.frame = view.bounds
    }

    deinit {
        progressTimer?.invalidate()
        if let mpv {
            mpv_terminate_destroy(mpv)
        }
    }

    func play(url: URL) {
        pendingURL = url
        if mpv != nil {
            loadFile(url)
        }
    }

    func seek(to seconds: Double) {
        setDouble(MPVProperty.timePos, seconds)
    }

    func setSpeed(_ speed: Double) {
        setDouble(MPVProperty.speed, speed)
    }

    func togglePause() {
        setFlag(MPVProperty.pause, !getFlag(MPVProperty.pause))
    }

    var currentTime: Double { getDouble(MPVProperty.timePos) }
    var duration: Double { getDouble(MPVProperty.duration) }
    var isPaused: Bool { getFlag(MPVProperty.pause) }

    func setPaused(_ paused: Bool) {
        setFlag(MPVProperty.pause, paused)
    }

    private func setupMpv() {
        mpv = mpv_create()
        guard mpv != nil else { return }
        checkError(mpv_request_log_messages(mpv, "warn"))
        var wid = Int64(Int(bitPattern: Unmanaged.passUnretained(metalLayer).toOpaque()))
        checkError(mpv_set_option(mpv, "wid", MPV_FORMAT_INT64, &wid))
        checkError(mpv_set_option_string(mpv, "vo", "gpu-next"))
        checkError(mpv_set_option_string(mpv, "gpu-api", "vulkan"))
        checkError(mpv_set_option_string(mpv, "gpu-context", "moltenvk"))
        checkError(mpv_set_option_string(mpv, "hwdec", "videotoolbox"))
        checkError(mpv_set_option_string(mpv, "video-rotate", "no"))
        checkError(mpv_initialize(mpv))
        mpv_set_wakeup_callback(mpv, { ctx in
            guard let ctx else { return }
            let player = Unmanaged<MPVPlayerController>.fromOpaque(ctx).takeUnretainedValue()
            player.readEvents()
        }, Unmanaged.passUnretained(self).toOpaque())
    }

    private func loadFile(_ url: URL) {
        command("loadfile", args: [url.isFileURL ? url.path : url.absoluteString, "replace"])
        if startPosition > 0 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
                self?.seek(to: self?.startPosition ?? 0)
            }
        }
    }

    private func publishProgress() {
        playbackDelegate?.mpvPlayer(self, didUpdateTime: currentTime, duration: duration)
    }

    private func command(_ command: String, args: [String]) {
        guard mpv != nil else { return }
        var cargs = ([command] + args).map { UnsafePointer(strdup($0)) } + [nil]
        defer {
            for ptr in cargs where ptr != nil {
                free(UnsafeMutablePointer(mutating: ptr!))
            }
        }
        checkError(mpv_command(mpv, &cargs))
    }

    private func readEvents() {
        queue.async { [weak self] in
            guard let self, let mpv = self.mpv else { return }
            while true {
                guard let event = mpv_wait_event(mpv, 0) else { break }
                if event.pointee.event_id == MPV_EVENT_NONE { break }
                if event.pointee.event_id == MPV_EVENT_END_FILE {
                    DispatchQueue.main.async {
                        self.playbackDelegate?.mpvPlayerDidFinish(self)
                    }
                }
                if event.pointee.event_id == MPV_EVENT_SHUTDOWN {
                    mpv_terminate_destroy(mpv)
                    self.mpv = nil
                    break
                }
            }
        }
    }

    private func getDouble(_ name: String) -> Double {
        guard mpv != nil else { return 0 }
        var data = Double()
        mpv_get_property(mpv, name, MPV_FORMAT_DOUBLE, &data)
        return data
    }

    private func getFlag(_ name: String) -> Bool {
        var data = Int64()
        mpv_get_property(mpv, name, MPV_FORMAT_FLAG, &data)
        return data > 0
    }

    private func setFlag(_ name: String, _ flag: Bool) {
        guard mpv != nil else { return }
        var data: Int = flag ? 1 : 0
        mpv_set_property(mpv, name, MPV_FORMAT_FLAG, &data)
    }

    private func setDouble(_ name: String, _ value: Double) {
        guard mpv != nil else { return }
        var data = value
        mpv_set_property(mpv, name, MPV_FORMAT_DOUBLE, &data)
    }

    private func checkError(_ status: CInt) {
        if status < 0 {
            print("MPV API error: \(String(cString: mpv_error_string(status)))")
        }
    }
}

final class MPVPlaybackState: ObservableObject {
    @Published var time: Double = 0
    @Published var duration: Double = 0
    @Published var paused = false
    @Published var speed: Double = 1
    weak var controller: MPVPlayerController?

    func togglePause() {
        controller?.togglePause()
        paused = controller?.isPaused ?? paused
    }

    func seek(to seconds: Double) {
        controller?.seek(to: seconds)
        time = seconds
    }

    func setSpeed(_ value: Double) {
        speed = value
        controller?.setSpeed(value)
    }
}

struct MPVPlayerView: UIViewControllerRepresentable {
    let url: URL
    let startPosition: Double
    let state: MPVPlaybackState
    let onProgress: (Double, Double) -> Void

    func makeUIViewController(context: Context) -> MPVPlayerController {
        let controller = MPVPlayerController()
        controller.playbackDelegate = context.coordinator
        controller.startPosition = startPosition
        controller.play(url: url)
        state.controller = controller
        return controller
    }

    func updateUIViewController(_ uiViewController: MPVPlayerController, context: Context) {
        state.controller = uiViewController
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(state: state, onProgress: onProgress)
    }

    final class Coordinator: MPVPlayerControllerDelegate {
        let state: MPVPlaybackState
        let onProgress: (Double, Double) -> Void
        init(state: MPVPlaybackState, onProgress: @escaping (Double, Double) -> Void) {
            self.state = state
            self.onProgress = onProgress
        }
        func mpvPlayer(_ player: MPVPlayerController, didUpdateTime time: Double, duration: Double) {
            DispatchQueue.main.async {
                self.state.time = time
                self.state.duration = duration
                self.state.paused = player.isPaused
            }
            onProgress(time, duration)
        }
        func mpvPlayerDidFinish(_ player: MPVPlayerController) {}
    }
}
