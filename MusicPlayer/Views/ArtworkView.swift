import SwiftUI

/// Ảnh bìa album, có placeholder khi chưa tải xong / không có ảnh.
///
/// Component tái sử dụng trong Swift chỉ là một `struct` conform `View`.
/// Các "props" chính là stored properties — và chúng immutable (`let`).
struct ArtworkView: View {
    let url: URL?
    var cornerRadius: CGFloat = 12

    var body: some View {
        // AsyncImage tự tải + cache cơ bản. Với app thật nên dùng Nuke/Kingfisher
        // để có disk cache, prefetch, huỷ request khi cuộn.
        AsyncImage(url: url) { phase in
            switch phase {
            case .success(let image):
                image
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            case .failure:
                placeholder
            case .empty:
                placeholder.overlay { ProgressView() }
            @unknown default:
                // Swift bắt bạn xử lý cả trường hợp Apple thêm case mới trong tương lai.
                placeholder
            }
        }
        .clipShape(.rect(cornerRadius: cornerRadius))
    }

    private var placeholder: some View {
        Rectangle()
            .fill(.quaternary)
            .overlay {
                Image(systemName: "music.note")
                    .foregroundStyle(.secondary)
            }
    }
}

#Preview {
    ArtworkView(url: nil)
        .frame(width: 200, height: 200)
}
