import AVFoundation
import Observation

/// Chế độ lặp lại.
nonisolated enum RepeatMode: CaseIterable, Sendable {
    case off, all, one

    var systemImage: String {
        switch self {
        case .off, .all: "repeat"
        case .one: "repeat.1"
        }
    }
}

/// Bộ não của app: giữ hàng đợi, điều khiển AVPlayer, phát ra state cho UI.
///
/// `@Observable` (macro của Swift) = phiên bản hiện đại của `ObservableObject`.
/// Nó khiến MỌI property đọc-được tự động theo dõi được: SwiftUI chỉ vẽ lại
/// những view thực sự ĐỌC property vừa đổi. So với RN: giống Zustand/MobX,
/// tinh vi hơn `useState` ở chỗ không cần khai báo selector thủ công.
///
/// `@MainActor` = mọi thứ trong class này chạy trên main thread. Bắt buộc, vì
/// đây là state của UI. Khác JS (single-thread), Swift đa luồng thật → cập nhật
/// UI từ background thread sẽ crash hoặc lỗi kỳ quái.
@MainActor
@Observable
final class AudioPlayer {

    // MARK: - State mà UI đọc

    private(set) var queue: [Track] = []
    private(set) var isPlaying = false
    private(set) var currentTime: Double = 0
    private(set) var duration: Double = 0
    /// Đang tải metadata của bài (buffering).
    private(set) var isLoading = false

    var repeatMode: RepeatMode = .off
    var isShuffleOn = false {
        didSet { rebuildOrder(keepingCurrent: true) }   // `didSet` = property observer, JS không có
    }

    /// Bài đang phát. Computed → luôn đồng bộ với `order`/`orderPosition`.
    var currentTrack: Track? {
        guard order.indices.contains(orderPosition) else { return nil }
        let index = order[orderPosition]
        return queue.indices.contains(index) ? queue[index] : nil
    }

    var progress: Double {
        duration > 0 ? currentTime / duration : 0
    }

    var canGoNext: Bool { repeatMode != .off || orderPosition + 1 < order.count }
    var canGoPrevious: Bool { orderPosition > 0 || currentTime > 3 }

    // MARK: - Nội bộ

    /// `nonisolated` = "hai biến này KHÔNG bị ràng buộc vào MainActor".
    ///
    /// Cần vì `deinit` luôn chạy NGOÀI MainActor (không ai biết object bị giải phóng
    /// ở thread nào), nên nó không được phép đọc property main-actor-isolated.
    /// Đây là kiểu lỗi Swift 6 bạn sẽ gặp rất nhiều — nhớ mặt nó.
    private nonisolated let player = AVPlayer()
    /// `@ObservationIgnored`: UI không quan tâm biến này, đừng theo dõi nó.
    /// `nonisolated(unsafe)`: biến `var` không thể `nonisolated` thuần, nên ta
    /// khai báo "tôi tự chịu trách nhiệm" — an toàn vì chỉ ghi lúc `init`.
    @ObservationIgnored private nonisolated(unsafe) var timeObserver: Any?

    /// `order` là thứ tự phát: mảng các CHỈ SỐ trỏ vào `queue`.
    /// Tách riêng khỏi `queue` để bật/tắt shuffle không làm xáo trộn danh sách hiển thị.
    private var order: [Int] = []
    private var orderPosition = 0
    /// Khi user đang kéo thanh seek, ngừng nhận cập nhật thời gian để slider không giật.
    var isScrubbing = false

    init() {
        configureAudioSession()
        observePlaybackTime()
        observeTrackEnd()
        configureRemoteCommands()   // định nghĩa ở AudioPlayer+NowPlaying.swift
    }

    deinit {
        // ARC gọi `deinit` khi object bị giải phóng. Phải tự gỡ observer, nếu không
        // sẽ leak. Đây là thứ RN/JS làm hộ bạn qua garbage collector.
        if let timeObserver {
            player.removeTimeObserver(timeObserver)
        }
    }

    // MARK: - Điều khiển phát

    /// Phát `track` trong ngữ cảnh danh sách `tracks` (để next/prev hoạt động).
    func play(_ track: Track, in tracks: [Track]) {
        queue = tracks
        guard let index = tracks.firstIndex(of: track) else { return }

        order = Array(tracks.indices)
        if isShuffleOn {
            order.shuffle()
            // Đưa bài user bấm lên đầu thứ tự shuffle.
            if let position = order.firstIndex(of: index) {
                order.swapAt(0, position)
            }
            orderPosition = 0
        } else {
            orderPosition = index
        }

        loadCurrentItem(autoPlay: true)
    }

    func togglePlayPause() {
        isPlaying ? pause() : resume()
    }

    func resume() {
        guard currentTrack != nil else { return }
        player.play()
        isPlaying = true
        updateNowPlayingPlaybackState()
    }

    func pause() {
        player.pause()
        isPlaying = false
        updateNowPlayingPlaybackState()
    }

    func next() {
        advance(userInitiated: true)
    }

    func previous() {
        // Hành vi quen thuộc của mọi app nhạc: đang phát quá 3 giây thì "prev"
        // nghĩa là tua về đầu bài, chứ không phải nhảy về bài trước.
        if currentTime > 3 || orderPosition == 0 {
            seek(to: 0)
            return
        }
        orderPosition -= 1
        loadCurrentItem(autoPlay: true)
    }

    func seek(to seconds: Double) {
        // CMTime là kiểu thời gian chính xác của AVFoundation (tử số / mẫu số),
        // tránh sai số dấu phẩy động khi tua.
        let time = CMTime(seconds: seconds, preferredTimescale: 600)
        player.seek(to: time, toleranceBefore: .zero, toleranceAfter: .zero)
        currentTime = seconds
        updateNowPlayingPlaybackState()
    }

    func cycleRepeatMode() {
        repeatMode = switch repeatMode {
        case .off: .all
        case .all: .one
        case .one: .off
        }
    }

    // MARK: - Riêng tư

    private func loadCurrentItem(autoPlay: Bool) {
        guard let track = currentTrack, let url = track.previewURL else { return }

        isLoading = true
        currentTime = 0
        duration = 0

        let item = AVPlayerItem(url: url)
        player.replaceCurrentItem(with: item)

        if autoPlay {
            player.play()
            isPlaying = true
        }
        updateNowPlayingInfo(for: track)
    }

    /// `userInitiated`: bấm nút Next thì bỏ qua chế độ lặp-1-bài;
    /// hết bài tự động thì tôn trọng nó.
    private func advance(userInitiated: Bool) {
        if repeatMode == .one && !userInitiated {
            seek(to: 0)
            resume()
            return
        }

        if orderPosition + 1 < order.count {
            orderPosition += 1
        } else if repeatMode != .off {
            orderPosition = 0
        } else {
            pause()
            seek(to: 0)
            return
        }
        loadCurrentItem(autoPlay: true)
    }

    private func rebuildOrder(keepingCurrent: Bool) {
        guard !queue.isEmpty else { return }
        let currentTrackIndex = order.indices.contains(orderPosition) ? order[orderPosition] : 0

        if isShuffleOn {
            order = Array(queue.indices).shuffled()
            if let position = order.firstIndex(of: currentTrackIndex) {
                order.swapAt(0, position)
            }
            orderPosition = 0
        } else {
            order = Array(queue.indices)
            orderPosition = currentTrackIndex
        }
    }

    /// Cho phép app phát nhạc khi màn hình khoá / chuyển sang app khác.
    /// Cặp đôi bắt buộc: category `.playback` + capability "Background Modes → Audio".
    private func configureAudioSession() {
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            print("⚠️ Không cấu hình được audio session: \(error)")
        }
    }

    private func observePlaybackTime() {
        let interval = CMTime(seconds: 0.2, preferredTimescale: 600)
        timeObserver = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            // `[weak self]` cực kỳ quan trọng: player giữ closure, closure giữ self,
            // self giữ player → vòng lặp tham chiếu (retain cycle) → không bao giờ
            // được giải phóng. `weak` cắt vòng đó.
            //
            // Ta truyền `queue: .main` nên closure chắc chắn chạy trên main thread,
            // vì vậy `assumeIsolated` ở đây là an toàn và không tốn chi phí.
            MainActor.assumeIsolated {
                self?.handleTimeUpdate(time)
            }
        }
    }

    private func handleTimeUpdate(_ time: CMTime) {
        guard !isScrubbing else { return }
        currentTime = time.seconds

        if let itemDuration = player.currentItem?.duration, itemDuration.isNumeric {
            if duration != itemDuration.seconds {
                duration = itemDuration.seconds
                isLoading = false
                updateNowPlayingPlaybackState()
            }
        }
    }

    private func observeTrackEnd() {
        NotificationCenter.default.addObserver(
            forName: AVPlayerItem.didPlayToEndTimeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.advance(userInitiated: false)
            }
        }
    }
}
