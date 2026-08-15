import SwiftUI

/// Thanh player nhỏ dính đáy màn hình (giống Spotify / Apple Music).
struct MiniPlayerView: View {
    @Environment(AudioPlayer.self) private var player

    var body: some View {
        // `if let` ngay trong body: không có bài nào thì không vẽ gì cả.
        if let track = player.currentTrack {
            VStack(spacing: 0) {
                progressBar

                HStack(spacing: 12) {
                    ArtworkView(url: track.artworkURL, cornerRadius: 6)
                        .frame(width: 40, height: 40)

                    VStack(alignment: .leading, spacing: 1) {
                        Text(track.title)
                            .font(.subheadline.weight(.medium))
                            .lineLimit(1)
                        Text(track.artist)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 0)

                    Button(action: player.togglePlayPause) {
                        Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                            .font(.title3)
                            // `.contentTransition` làm icon morph mượt khi đổi trạng thái.
                            .contentTransition(.symbolEffect(.replace))
                    }

                    Button(action: player.next) {
                        Image(systemName: "forward.fill")
                            .font(.title3)
                    }
                    .disabled(!player.canGoNext)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }
            .foregroundStyle(.primary)
            // `.ultraThinMaterial` = hiệu ứng kính mờ của iOS, không cần thư viện ngoài.
            .background(.ultraThinMaterial)
            .clipShape(.rect(cornerRadius: 14))
            .shadow(color: .black.opacity(0.25), radius: 10, y: 4)
            .padding(.horizontal, 10)
            .padding(.bottom, 6)
        }
    }

    private var progressBar: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Rectangle().fill(.quaternary)
                Rectangle()
                    .fill(Color.accentColor)
                    .frame(width: geometry.size.width * player.progress)
            }
        }
        .frame(height: 2)
    }
}

#Preview {
    MiniPlayerView()
        .environment(AudioPlayer())
}
