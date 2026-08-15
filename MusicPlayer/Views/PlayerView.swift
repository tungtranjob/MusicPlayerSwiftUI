import SwiftUI

/// Màn hình player toàn màn hình.
struct PlayerView: View {
    @Environment(AudioPlayer.self) private var player
    /// `dismiss` là "action" lấy từ environment — cách SwiftUI đóng sheet/cover.
    @Environment(\.dismiss) private var dismiss

    /// Giá trị tạm khi user đang kéo slider. Nếu bind thẳng vào `player.currentTime`
    /// thì mỗi tick 0.2s của player sẽ giật ngón tay bạn ra.
    @State private var scrubValue: Double = 0

    var body: some View {
        ZStack {
            background

            VStack(spacing: 28) {
                grabber

                ArtworkView(url: player.currentTrack?.artworkLargeURL, cornerRadius: 16)
                    .aspectRatio(1, contentMode: .fit)
                    .shadow(color: .black.opacity(0.4), radius: 24, y: 12)
                    .padding(.horizontal, 32)
                    // Ảnh thu nhỏ lại khi tạm dừng — chi tiết nhỏ tạo cảm giác "app xịn".
                    .scaleEffect(player.isPlaying ? 1 : 0.88)
                    .animation(.spring(duration: 0.4), value: player.isPlaying)

                trackInfo
                scrubber
                controls
                secondaryControls

                Spacer(minLength: 0)
            }
            .padding(.top, 12)
        }
    }

    // MARK: - Các thành phần

    private var background: some View {
        LinearGradient(
            colors: [Color(white: 0.16), Color(white: 0.04)],
            startPoint: .top,
            endPoint: .bottom
        )
        .ignoresSafeArea()
    }

    private var grabber: some View {
        Capsule()
            .fill(.tertiary)
            .frame(width: 40, height: 5)
            .onTapGesture { dismiss() }
    }

    private var trackInfo: some View {
        VStack(spacing: 6) {
            Text(player.currentTrack?.title ?? "—")
                .font(.title2.bold())
                .lineLimit(1)
            Text(player.currentTrack?.artist ?? "")
                .font(.title3)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(.horizontal, 32)
    }

    private var scrubber: some View {
        VStack(spacing: 4) {
            Slider(
                value: $scrubValue,
                in: 0...max(player.duration, 0.1)
            ) { isEditing in
                // Closure này chạy khi bắt đầu và kết thúc kéo.
                player.isScrubbing = isEditing
                if !isEditing {
                    player.seek(to: scrubValue)
                }
            }
            // Đồng bộ ngược: player chạy → cập nhật slider (trừ lúc đang kéo).
            .onChange(of: player.currentTime) { _, newValue in
                if !player.isScrubbing { scrubValue = newValue }
            }

            HStack {
                Text(timeString(scrubValue))
                Spacer()
                Text("-" + timeString(max(player.duration - scrubValue, 0)))
            }
            .font(.caption.monospacedDigit())   // monospaced để số không nhảy qua lại
            .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 32)
    }

    private var controls: some View {
        HStack(spacing: 44) {
            Button(action: player.previous) {
                Image(systemName: "backward.fill").font(.title)
            }
            .disabled(!player.canGoPrevious)

            Button(action: player.togglePlayPause) {
                Image(systemName: player.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                    .font(.system(size: 66))
                    .contentTransition(.symbolEffect(.replace))
            }

            Button(action: player.next) {
                Image(systemName: "forward.fill").font(.title)
            }
            .disabled(!player.canGoNext)
        }
        .foregroundStyle(.primary)
    }

    private var secondaryControls: some View {
        HStack(spacing: 60) {
            Button {
                player.isShuffleOn.toggle()
            } label: {
                Image(systemName: "shuffle")
                    .foregroundStyle(player.isShuffleOn ? Color.accentColor : .secondary)
            }

            Button(action: player.cycleRepeatMode) {
                Image(systemName: player.repeatMode.systemImage)
                    .foregroundStyle(player.repeatMode == .off ? .secondary : Color.accentColor)
            }
        }
        .font(.title3)
    }

    /// Định dạng giây → "m:ss".
    private func timeString(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "0:00" }
        let total = Int(seconds)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

#Preview {
    PlayerView()
        .environment(AudioPlayer())
}
