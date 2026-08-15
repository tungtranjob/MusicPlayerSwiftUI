import Foundation

/// Model "sạch" mà toàn bộ app dùng — không dính gì tới hình dạng JSON của server.
///
/// So với RN: bạn hay dùng thẳng object JSON từ API khắp nơi. Ở đây ta tách
/// DTO (xem `ITunesSong` trong MusicSearchService) khỏi domain model. Lợi ích:
/// server đổi tên field → chỉ sửa 1 chỗ mapping, không sửa cả app.
///
/// `struct` = value type: mỗi lần gán/truyền là một BẢN SAO. Không ai sửa trộm
/// dữ liệu của bạn từ nơi khác. Đây là mặc định nên dùng trong Swift.
nonisolated struct Track: Identifiable, Hashable, Sendable {
    /// `Identifiable` cho phép SwiftUI `ForEach`/`List` biết item nào là item nào
    /// — đúng vai trò của prop `key` trong React, nhưng bắt buộc và type-safe.
    let id: Int
    let title: String
    let artist: String
    let album: String
    /// `URL?` — dấu `?` nghĩa là "có thể không có". Swift không có `undefined`;
    /// mọi giá trị có thể vắng mặt PHẢI được khai báo optional.
    let artworkURL: URL?
    let previewURL: URL?

    /// Computed property — tính lúc đọc, không lưu trữ. Giống getter trong JS class.
    var artworkLargeURL: URL? {
        // iTunes trả ảnh 100x100; đổi tên file để lấy bản 600x600 nét hơn.
        guard let artworkURL else { return nil }
        let big = artworkURL.absoluteString.replacingOccurrences(of: "100x100bb", with: "600x600bb")
        return URL(string: big)
    }

    var subtitle: String {
        album.isEmpty ? artist : "\(artist) • \(album)"
    }
}

// MARK: - Dữ liệu mẫu cho SwiftUI Preview

extension Track {
    static let sample = Track(
        id: 1,
        title: "Bohemian Rhapsody",
        artist: "Queen",
        album: "A Night at the Opera",
        artworkURL: URL(string: "https://example.com/100x100bb.jpg"),
        previewURL: nil
    )
}
