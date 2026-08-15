import AVFoundation
import MediaPlayer
import UIKit

/// Tích hợp với hệ thống: Control Center, màn hình khoá, tai nghe, CarPlay.
///
/// Tách ra `extension` riêng để `AudioPlayer.swift` chỉ lo logic phát nhạc.
/// Extension của một class `@MainActor` thì cũng tự động `@MainActor`.
extension AudioPlayer {

    // MARK: - Nhận lệnh TỪ hệ thống

    /// Đăng ký các nút bấm ở Control Center / lock screen / tai nghe.
    func configureRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()

        center.playCommand.addTarget { [weak self] _ in
            // Handler này KHÔNG được đảm bảo chạy trên main thread, nên ta không
            // dùng `assumeIsolated` (sẽ crash nếu sai) mà đẩy việc về MainActor.
            Task { @MainActor in self?.resume() }
            return .success
        }

        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.pause() }
            return .success
        }

        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.togglePlayPause() }
            return .success
        }

        center.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.next() }
            return .success
        }

        center.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.previous() }
            return .success
        }

        // Kéo thanh tua ở lock screen.
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let event = event as? MPChangePlaybackPositionCommandEvent else {
                return .commandFailed
            }
            // Lấy giá trị nguyên thuỷ (Double) TRƯỚC khi vào Task — `event` là
            // object không Sendable, không được mang qua ranh giới actor.
            let position = event.positionTime
            Task { @MainActor in self?.seek(to: position) }
            return .success
        }
    }

    // MARK: - Gửi thông tin ĐẾN hệ thống

    /// Cập nhật tiêu đề / nghệ sĩ / ảnh bìa hiển thị ở màn hình khoá.
    func updateNowPlayingInfo(for track: Track) {
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: track.title,
            MPMediaItemPropertyArtist: track.artist,
            MPMediaItemPropertyAlbumTitle: track.album,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0,
        ]
        if duration > 0 {
            info[MPMediaItemPropertyPlaybackDuration] = duration
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info

        // Ảnh bìa tải qua mạng → làm bất đồng bộ, xong mới gắn thêm vào.
        loadArtwork(for: track)
    }

    /// Chỉ cập nhật phần trạng thái (đang phát / vị trí), giữ nguyên tiêu đề & ảnh.
    func updateNowPlayingPlaybackState() {
        var info = MPNowPlayingInfoCenter.default().nowPlayingInfo ?? [:]
        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = currentTime
        info[MPNowPlayingInfoPropertyPlaybackRate] = isPlaying ? 1.0 : 0.0
        if duration > 0 {
            info[MPMediaItemPropertyPlaybackDuration] = duration
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    private func loadArtwork(for track: Track) {
        guard let url = track.artworkLargeURL else { return }

        Task {
            guard let (data, _) = try? await URLSession.shared.data(from: url),
                  let image = UIImage(data: data)
            else { return }

            // Bài hát có thể đã bị đổi trong lúc tải ảnh → kiểm tra lại trước khi gắn.
            guard currentTrack?.id == track.id else { return }

            // `@Sendable` ở đây KHÔNG phải trang trí: MediaPlayer gọi closure này
            // trên background queue của nó. Project bật "default actor isolation =
            // MainActor", nên nếu không đánh dấu, closure sẽ được suy diễn là
            // MainActor-isolated → runtime kiểm tra isolation → app CRASH.
            // Đánh dấu `@Sendable` biến nó thành nonisolated, chạy được ở mọi thread.
            let artwork = MPMediaItemArtwork(boundsSize: image.size) { @Sendable _ in image }
            var info = MPNowPlayingInfoCenter.default().nowPlayingInfo ?? [:]
            info[MPMediaItemPropertyArtwork] = artwork
            MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        }
    }
}
