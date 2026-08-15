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

---

# Roadmap: từ React Native dev → middle-level Swift/iOS dev

Bảng đối chiếu RN ↔ Swift cụ thể trong codebase này nằm ở mục
[Đối chiếu với React Native](#đối-chiếu-với-react-native) phía trên.

**Ước lượng:** học ~2h/ngày → **6–9 tháng** để vững mức middle.
Nếu làm full-time trong một dự án iOS thật → **4–6 tháng**.

## Giai đoạn 1 — Ngôn ngữ Swift (2–4 tuần)

Đây là phần khác biệt lớn nhất so với JS. Đừng viết Swift bằng tư duy JavaScript.

**Nền tảng**
- Value type vs reference type (`struct` vs `class`) — hiểu **thật kỹ**, đây là gốc rễ của SwiftUI
- Optionals: `?`, `!`, `if let`, `guard let`, `??`, optional chaining. Không có `undefined`
- `let` vs `var`, mutability, `mutating func`
- Enum với associated values + `switch` exhaustive + pattern matching (mạnh hơn TS union nhiều)
- Closures, trailing closure syntax, `@escaping`, capture list `[weak self]`
- Protocol + extension + protocol-oriented programming (thay cho interface + mixin)
- Generics, `where` clause, associated types
- Error handling: `throws` / `try` / `do-catch` / `Result` — khác hoàn toàn try-catch của JS

**Trung cấp (bắt buộc cho mức middle)**
- ARC, retain cycle, `weak` / `unowned` — RN không có khái niệm này, bỏ qua là leak memory
- `some` vs `any` (opaque type vs existential)
- Property wrappers (`@propertyWrapper`) — hiểu để biết `@State` hoạt động ra sao
- Result builders — nền tảng của cú pháp SwiftUI
- `Equatable`, `Hashable`, `Identifiable`, `Comparable`, `Codable`
- Access control: `private`, `fileprivate`, `internal`, `public`, `open`

📚 [The Swift Programming Language](https://docs.swift.org/swift-book/) (đọc hết), Hacking with Swift "100 Days of SwiftUI".

> Trong project: [Track.swift](MusicPlayer/Models/Track.swift) (struct, optional, computed property),
> [MusicSearchService.swift](MusicPlayer/Services/MusicSearchService.swift) (protocol, enum error, generics của `Decodable`).

## Giai đoạn 2 — Concurrency (1–2 tuần, đừng bỏ qua)

Swift 6 bật strict concurrency checking. Đây là chỗ dev mới hay chết.

- `async/await`, `Task`, `TaskGroup`, structured concurrency, cancellation
- `actor`, `@MainActor`, isolation
- `Sendable` và data-race safety
- `AsyncSequence` / `AsyncStream`
- **Combine**: publisher/subscriber — vẫn gặp nhiều ở codebase cũ (giống RxJS)
- GCD cũ (`DispatchQueue.main.async`) — chỉ cần đọc hiểu code legacy

> Khác JS: JS đơn luồng nên `await` luôn an toàn. Swift đa luồng thật → phải luôn nghĩ
> "đoạn code này đang chạy trên thread nào".
>
> Trong project: [AudioPlayer.swift](MusicPlayer/Services/AudioPlayer.swift) (`@MainActor`,
> `nonisolated`, `MainActor.assumeIsolated`), [AudioPlayer+NowPlaying.swift](MusicPlayer/Services/AudioPlayer+NowPlaying.swift)
> (`@Sendable` — chỗ từng gây crash thật), [SearchViewModel.swift](MusicPlayer/ViewModels/SearchViewModel.swift) (cancellation).

## Giai đoạn 3 — SwiftUI (4–6 tuần)

- Layout: `VStack`/`HStack`/`ZStack`, `Grid`, `LazyVGrid`, `GeometryReader`, `Spacer`, alignment guides
- State: `@State`, `@Binding`, `@Observable`, `@Environment`, `@Bindable`
- **View identity & diffing** — hiểu `id`, structural identity, vì sao view bị khởi tạo lại.
  Tương tự `key` trong React nhưng ngầm hơn nhiều
- `NavigationStack`, `NavigationPath`, deep link, `.sheet`, `.fullScreenCover`, `.alert`
- `List`, `ForEach`, swipe actions, pull-to-refresh, `LazyVStack` + pagination
- Animation: `withAnimation`, `.animation`, `matchedGeometryEffect`, transitions, `Animatable`
- Custom `ViewModifier`, `PreferenceKey`, custom `Layout` protocol
- Form input, `@FocusState`, xử lý bàn phím
- Performance: tránh re-render thừa, `EquatableView`, chia nhỏ view

> Trong project: toàn bộ thư mục [Views/](MusicPlayer/Views/).

## Giai đoạn 4 — UIKit cơ bản (1–2 tuần)

Không thể bỏ nếu muốn xin việc — phần lớn app production vẫn còn UIKit.

- `UIViewController` lifecycle, `UINavigationController`, `UITabBarController`
- Auto Layout + anchors, `UITableView` / `UICollectionView` + diffable data source
- **Interop**: `UIViewRepresentable`, `UIViewControllerRepresentable`, `UIHostingController`

## Giai đoạn 5 — Nền tảng iOS & networking

- App lifecycle, `SceneDelegate`/`AppDelegate`, `Info.plist`, entitlements
- `URLSession` async, custom `URLProtocol` để mock, interceptor, retry, refresh token
- `Codable` nâng cao: custom `CodingKeys`, `init(from:)`, date strategy, JSON lồng/động
- Persistence: `UserDefaults`, **Keychain**, file system, **SwiftData** và/hoặc **Core Data**
- Permissions: camera, ảnh, vị trí, thông báo
- Push notification (APNs) + Firebase, deep link & Universal Links
- Background tasks, background download
- Image loading/caching (`AsyncImage`, Kingfisher, Nuke)
- Accessibility (VoiceOver, Dynamic Type), localization, dark mode

## Giai đoạn 6 — Kiến trúc & chất lượng (chỗ phân biệt junior/middle)

- **MVVM** chuẩn với SwiftUI, và biết **khi nào không cần** ViewModel
- Dependency Injection (init injection, `@Environment`, hoặc Factory / swift-dependencies)
- Repository / Service layer dựa trên protocol để test được
- Modularization bằng **SPM local packages** (rất được ưa chuộng hiện nay)
- Coordinator / router pattern cho navigation phức tạp
- TCA (The Composable Architecture) — optional, nhưng biết thì rất có giá.
  Tư duy giống Redux nên dev RN học nhanh

**Testing**
- `XCTest` và **Swift Testing** (framework mới: `@Test`, `#expect`)
- Unit test ViewModel, mock qua protocol, test code async
- UI test cơ bản, snapshot testing (swift-snapshot-testing)

## Giai đoạn 7 — Tooling & ship app

- Xcode thành thạo: schemes, build configurations, **xcconfig**, targets, build phases
- SPM & CocoaPods (đọc được Podfile của dự án cũ)
- **Instruments**: Time Profiler, Allocations, Leaks, SwiftUI instrument
- LLDB, breakpoint có điều kiện, symbolic breakpoint, view hierarchy debugger
- Code signing, provisioning profile, certificates
- TestFlight, App Store Connect, quy trình review, **Privacy Manifest** (bắt buộc), ATT
- CI/CD: Fastlane, Xcode Cloud hoặc GitHub Actions
- SwiftLint / SwiftFormat, Crashlytics / Sentry, symbolicate crash log

## Lộ trình thực hành

| # | Project | Học được gì |
|---|---|---|
| 1 | Todo offline | SwiftUI + SwiftData + CRUD, làm quen state & layout |
| 2 | List + detail gọi API | URLSession async, pagination, loading/error state, cache ảnh |
| 3 | **App nhạc này** ✅ | AVFoundation, `@Observable`, MVVM, tích hợp hệ thống |
| 4 | App có auth | Keychain, refresh token, deep link, push notification, tab bar |
| 5 | Refactor #4 | Tách SPM modules, viết unit test, thêm DI, đo bằng Instruments |
| 6 | Viết lại 1 màn hình bằng UIKit | Auto Layout + nhúng vào SwiftUI qua `UIViewControllerRepresentable` |

## Bẫy phổ biến với dev từ RN sang

- Dùng `class` cho mọi thứ như JS object → mặc định nên dùng `struct`
- Quên `[weak self]` trong closure → retain cycle, memory leak
- Force unwrap `!` bừa bãi → crash production
- Nghĩ SwiftUI view là "component instance" → thực ra nó chỉ là **mô tả**, bị tạo lại liên tục
- Cập nhật UI từ background thread → cần `@MainActor`
- Bỏ qua UIKit/Auto Layout vì "đã có SwiftUI" → rớt phỏng vấn
