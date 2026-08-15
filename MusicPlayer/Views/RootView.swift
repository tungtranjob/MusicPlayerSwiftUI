import SwiftUI

/// Khung ngoài cùng: danh sách bài hát + mini player dính đáy màn hình.
struct RootView: View {
    /// Lấy object đã được bơm từ `MusicPlayerApp` — tương đương `useContext`.
    @Environment(AudioPlayer.self) private var player
    @State private var isShowingFullPlayer = false

    var body: some View {
        // ZStack xếp chồng theo trục Z, `alignment: .bottom` ghim mini player xuống đáy.
        ZStack(alignment: .bottom) {
            NavigationStack {
                SearchView()
            }

            if player.currentTrack != nil {
                MiniPlayerView()
                    .onTapGesture { isShowingFullPlayer = true }
                    // Trượt lên khi xuất hiện, mờ dần khi biến mất.
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        // Mọi thay đổi của `currentTrack` sẽ được animate — không cần viết animation riêng.
        .animation(.snappy, value: player.currentTrack)
        .fullScreenCover(isPresented: $isShowingFullPlayer) {
            PlayerView()
        }
    }
}

#Preview {
    RootView()
        .environment(AudioPlayer())
}
