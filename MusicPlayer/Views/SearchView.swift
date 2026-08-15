import SwiftUI

/// Màn hình tìm kiếm + danh sách bài hát.
struct SearchView: View {
    @Environment(AudioPlayer.self) private var player
    /// ViewModel thuộc sở hữu của màn hình này → dùng `@State`.
    /// (`@State` giữ object sống qua các lần view struct bị dựng lại.)
    @State private var viewModel = SearchViewModel()

    var body: some View {
        // `@Bindable` cho phép tạo binding ($) tới property của một object @Observable.
        @Bindable var viewModel = viewModel

        content
            .navigationTitle("Nhạc")
            .searchable(
                text: $viewModel.query,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "Tên bài hát, nghệ sĩ…"
            )
            // `.task(id:)` chạy lại mỗi khi `query` đổi, và TỰ ĐỘNG HUỶ task cũ.
            // Đây là useEffect + cleanup + AbortController gộp làm một.
            .task(id: viewModel.query) {
                await viewModel.search()
            }
    }

    /// Tách `body` thành các computed property nhỏ giúp trình biên dịch nhanh hơn
    /// và code dễ đọc hơn — thói quen nên có khi view dài.
    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .loading:
            ProgressView("Đang tải…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)

        case .failed(let message):
            ContentUnavailableView {
                Label("Không tải được", systemImage: "wifi.exclamationmark")
            } description: {
                Text(message)
            }

        case .loaded(let tracks) where tracks.isEmpty:
            ContentUnavailableView.search

        case .loaded(let tracks):
            trackList(tracks)
        }
    }

    private func trackList(_ tracks: [Track]) -> some View {
        List(tracks) { track in
            // `Button` thay vì `.onTapGesture` để có sẵn hiệu ứng nhấn + accessibility.
            Button {
                player.play(track, in: tracks)
            } label: {
                TrackRow(track: track, isPlaying: player.currentTrack == track)
            }
            .buttonStyle(.plain)
            .listRowBackground(Color.clear)
        }
        .listStyle(.plain)
        // Chừa chỗ cho mini player khỏi che bài cuối cùng.
        .safeAreaPadding(.bottom, player.currentTrack == nil ? 0 : 72)
    }
}

/// Một dòng trong danh sách.
struct TrackRow: View {
    let track: Track
    let isPlaying: Bool

    var body: some View {
        HStack(spacing: 12) {
            ArtworkView(url: track.artworkURL, cornerRadius: 6)
                .frame(width: 52, height: 52)

            VStack(alignment: .leading, spacing: 2) {
                Text(track.title)
                    .font(.body)
                    .foregroundStyle(isPlaying ? Color.accentColor : .primary)
                    .lineLimit(1)
                Text(track.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)   // đẩy mọi thứ sang trái, giống flex: 1

            if isPlaying {
                Image(systemName: "waveform")
                    .foregroundStyle(Color.accentColor)
                    .symbolEffect(.variableColor.iterative)
            }
        }
        .padding(.vertical, 4)
        .contentShape(.rect)   // cho phép chạm vào cả vùng trống của hàng
    }
}

#Preview {
    NavigationStack {
        SearchView()
    }
    .environment(AudioPlayer())
}
