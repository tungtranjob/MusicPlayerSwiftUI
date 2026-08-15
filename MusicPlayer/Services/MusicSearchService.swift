import Foundation

/// Protocol = "hợp đồng". Tương đương `interface` trong TypeScript, nhưng mạnh hơn.
///
/// Vì sao cần? Để sau này viết unit test bạn tạo `MockSearchService` implement
/// protocol này và inject vào ViewModel — không cần gọi mạng thật.
/// Đây là ranh giới rõ nhất giữa junior và middle: code phụ thuộc vào ABSTRACTION,
/// không phụ thuộc vào implementation cụ thể.
nonisolated protocol MusicSearching: Sendable {
    func search(term: String) async throws -> [Track]
}

/// Lỗi có kiểu, thay vì ném string lung tung như JS.
nonisolated enum SearchError: LocalizedError {
    case badResponse(status: Int)
    case invalidURL

    /// `errorDescription` là yêu cầu của `LocalizedError` → `error.localizedDescription`
    /// sẽ trả về đúng chuỗi này để hiển thị cho user.
    var errorDescription: String? {
        switch self {
        case .badResponse(let status): "Máy chủ trả về lỗi \(status)"
        case .invalidURL: "Không tạo được URL tìm kiếm"
        }
    }
}

/// Gọi iTunes Search API — public, miễn phí, không cần API key.
/// Trả về đoạn preview 30 giây (.m4a) cho mỗi bài hát.
nonisolated struct MusicSearchService: MusicSearching {
    private let session: URLSession

    /// Dependency injection qua init, có giá trị mặc định.
    /// Test có thể truyền vào một `URLSession` cấu hình riêng.
    init(session: URLSession = .shared) {
        self.session = session
    }

    func search(term: String) async throws -> [Track] {
        // URLComponents tự lo phần encode query string — đừng bao giờ nối chuỗi tay.
        var components = URLComponents(string: "https://itunes.apple.com/search")
        components?.queryItems = [
            URLQueryItem(name: "term", value: term),
            URLQueryItem(name: "entity", value: "song"),
            URLQueryItem(name: "limit", value: "50"),
        ]
        guard let url = components?.url else { throw SearchError.invalidURL }

        // `try await` = `await fetch(...)` của JS, nhưng lỗi phải được xử lý tường minh:
        // hàm nào có thể ném lỗi thì bắt buộc gọi kèm `try`.
        let (data, response) = try await session.data(from: url)

        guard let http = response as? HTTPURLResponse else {
            throw SearchError.badResponse(status: -1)
        }
        guard (200..<300).contains(http.statusCode) else {
            throw SearchError.badResponse(status: http.statusCode)
        }

        let decoded = try JSONDecoder().decode(ITunesSearchResponse.self, from: data)

        // compactMap = map + loại bỏ nil. Bài nào không có previewUrl thì bỏ.
        return decoded.results.compactMap(\.asTrack)
    }
}

// MARK: - DTO: phản chiếu đúng JSON của iTunes, chỉ sống trong file này

/// `Decodable` + tên property trùng key JSON → Swift tự sinh code parse.
/// Không cần viết mapping tay, không cần thư viện ngoài (khác hẳn RN).
private nonisolated struct ITunesSearchResponse: Decodable {
    let results: [ITunesSong]
}

private nonisolated struct ITunesSong: Decodable {
    let trackId: Int?
    let trackName: String?
    let artistName: String?
    let collectionName: String?
    let artworkUrl100: String?
    let previewUrl: String?

    /// Chuyển DTO → domain model. Trả `nil` nếu thiếu dữ liệu bắt buộc.
    var asTrack: Track? {
        // `guard let` unwrap nhiều optional cùng lúc; thiếu cái nào là thoát ngay.
        guard let trackId, let trackName,
              let previewUrl, let previewURL = URL(string: previewUrl)
        else { return nil }

        return Track(
            id: trackId,
            title: trackName,
            artist: artistName ?? "Nghệ sĩ không rõ",   // `??` = toán tử `||` an toàn của Swift
            album: collectionName ?? "",
            artworkURL: artworkUrl100.flatMap(URL.init(string:)),
            previewURL: previewURL
        )
    }
}
