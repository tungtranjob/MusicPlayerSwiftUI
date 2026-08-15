# MusicPlayer

App nghe nhạc iOS viết bằng SwiftUI — dành cho lập trình viên React Native học Swift.
Toàn bộ code có comment tiếng Việt kèm đối chiếu với khái niệm tương ứng bên RN.

Mở bằng: `open MusicPlayer.xcodeproj` → chọn simulator → `Cmd+R`.

## Ảnh chụp màn hình

| Tìm kiếm + mini player | Player toàn màn hình |
|---|---|
| <img src="rootView.png" width="300" alt="RootView — danh sách kết quả tìm kiếm và mini player ở đáy" /> | <img src="playerView.png" width="300" alt="PlayerView — artwork, seek bar, nút điều khiển" /> |

## Nguồn nhạc

iTunes Search API (`https://itunes.apple.com/search`) — public, miễn phí, không cần API key.
Trả về đoạn **preview 30 giây** dạng `.m4a` cho mỗi bài, kèm ảnh bìa.

## Tính năng đã có

- Tìm kiếm bài hát (có debounce 400 ms, tự huỷ request cũ)
- Danh sách kết quả kèm ảnh bìa
- Player toàn màn hình: artwork, seek, play/pause, next/prev, shuffle, repeat
- Mini player dính đáy màn hình, giữ nguyên khi chuyển màn hình
- Phát nền khi khoá máy / chuyển app
- Điều khiển từ Control Center & màn hình khoá (title, artist, artwork, tua)

## Cấu trúc

```
MusicPlayer/
├── MusicPlayerApp.swift          @main — tạo AudioPlayer, bơm xuống cây view
├── Info.plist                    UIBackgroundModes = audio (bắt buộc để phát nền)
├── Models/
│   └── Track.swift               domain model, thuần dữ liệu
├── Services/
│   ├── MusicSearchService.swift  gọi API + DTO riêng, ẩn sau protocol
│   ├── AudioPlayer.swift         lõi: hàng đợi, AVPlayer, state cho UI
│   └── AudioPlayer+NowPlaying.swift   Control Center / lock screen
├── ViewModels/
│   └── SearchViewModel.swift     state máy trạng thái của màn tìm kiếm
└── Views/
    ├── RootView.swift            NavigationStack + mini player xếp chồng
    ├── SearchView.swift          ô search + danh sách + TrackRow
    ├── PlayerView.swift          player toàn màn hình
    ├── MiniPlayerView.swift      thanh nhỏ ở đáy
    └── ArtworkView.swift         component ảnh bìa tái sử dụng
```

## Luồng dữ liệu

```
SearchView  --(gõ chữ)-->  SearchViewModel  --(protocol)-->  MusicSearchService --> iTunes API
    |                                                                                    |
    | (bấm 1 bài)                                                          [Track] <-----+
    v
AudioPlayer  --> AVPlayer (phát tiếng)
     |
     +--> @Observable --> SwiftUI vẽ lại MiniPlayerView / PlayerView
     |
     +--> MPNowPlayingInfoCenter --> Control Center / lock screen
```

`AudioPlayer` là nguồn sự thật duy nhất (single source of truth) cho trạng thái phát nhạc.
Nó được tạo một lần ở `MusicPlayerApp` và inject qua `.environment(...)` — mọi view lấy ra
bằng `@Environment(AudioPlayer.self)`. Không có state phát nhạc nào nằm rải rác trong view.

## Đối chiếu với React Native

| Khái niệm | Trong project này |
|---|---|
| `useState` | `@State` (`isShowingFullPlayer` trong RootView) |
| `useRef` giữ instance | `@State private var player = AudioPlayer()` |
| Context Provider / Consumer | `.environment(player)` / `@Environment(AudioPlayer.self)` |
| Zustand / MobX store | `@Observable final class AudioPlayer` |
| `useEffect` + cleanup + AbortController | `.task(id:)` trong SearchView |
| `setTimeout` debounce | `try await Task.sleep(for:)` trong SearchViewModel |
| `key` của list item | `Identifiable` trên `Track` |
| `interface` | `protocol MusicSearching` |
| `react-native-track-player` | `AVPlayer` + `MPNowPlayingInfoCenter` (đều có sẵn) |

## Ba chỗ đáng đọc kỹ nhất

1. **`AudioPlayer.observePlaybackTime()`** — `[weak self]` và lý do bắt buộc phải có.
   Đây là retain cycle, thứ RN không bắt bạn nghĩ tới vì JS có garbage collector.

2. **`AudioPlayer.timeObserver`** — vì sao cần `nonisolated` / `nonisolated(unsafe)`.
   `deinit` luôn chạy ngoài MainActor nên không đọc được property main-actor-isolated.

3. **`AudioPlayer+NowPlaying.loadArtwork()`** — `{ @Sendable _ in image }`.
   Bỏ `@Sendable` là app **crash thật** (đã kiểm chứng): MediaPlayer gọi closure đó trên
   background queue, còn project bật `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor` nên
   closure mặc định bị coi là MainActor.

## Cấu hình build đáng chú ý

- `SWIFT_VERSION = 6.0` + `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`
  → mặc định mọi thứ chạy trên main thread, code UI dễ viết hơn nhiều.
  Đổi lại: type dữ liệu / service phải đánh dấu `nonisolated` (xem `Track`, `MusicSearchService`).
- `IPHONEOS_DEPLOYMENT_TARGET = 18.0`
- Project dùng **synchronized folder** (Xcode 16+): thêm file `.swift` vào thư mục là tự
  vào target, không cần sửa `.xcodeproj`. `Info.plist` được loại trừ khỏi Copy Bundle Resources
  bằng một `membershipExceptions` trong `project.pbxproj`.

## Bài tập mở rộng (theo thứ tự khó dần)

1. **Nút xoá 1 bài khỏi hàng đợi** — làm quen mutate array + `@Observable`.
2. **Màn hình "Danh sách phát"** hiện `player.queue`, kéo thả đổi thứ tự (`.onMove`).
3. **Lưu bài yêu thích** bằng SwiftData, thêm tab thứ hai.
4. **Kéo mini player lên để mở player** với `matchedGeometryEffect` (hiệu ứng như Apple Music).
5. **Unit test `SearchViewModel`** — tạo `MockSearchService: MusicSearching`, test 3 case:
   thành công, lỗi mạng, debounce huỷ giữa chừng. Đây là bài quan trọng nhất cho mức middle.
6. **Cache ảnh xuống đĩa** — thay `AsyncImage` bằng component tự viết dùng `URLCache`.
7. **Tách `Services/` thành một local Swift Package** — bước đầu của modularization.

## Giới hạn hiện tại

- Chỉ phát được preview 30 giây (giới hạn của iTunes API, không phải của code).
- `AsyncImage` chỉ cache trong bộ nhớ, cuộn nhanh sẽ tải lại ảnh.
- Chưa có test.
- Chưa xử lý gián đoạn audio (có cuộc gọi đến, rút tai nghe) — xem `AVAudioSession.interruptionNotification`.
