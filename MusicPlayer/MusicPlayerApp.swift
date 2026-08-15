import SwiftUI

/// Điểm khởi động của app. `@main` ~ file `index.js` + `AppRegistry` của RN.
@main
struct MusicPlayerApp: App {
    /// Tạo AudioPlayer MỘT LẦN và giữ sống suốt vòng đời app.
    ///
    /// Vì sao `@State` chứ không phải `let`? Vì `App`/`View` là struct và bị tạo
    /// lại liên tục. `@State` bảo SwiftUI: "giữ hộ tôi object này ở bên ngoài,
    /// đừng khởi tạo lại". Đây chính là vai trò của `useRef`/`useState` trong React.
    @State private var player = AudioPlayer()

    var body: some Scene {
        WindowGroup {
            RootView()
                // Bơm object xuống toàn bộ cây view — tương đương <Context.Provider>.
                .environment(player)
                .preferredColorScheme(.dark)
        }
    }
}
