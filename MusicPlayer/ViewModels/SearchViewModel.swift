import Foundation
import Observation

/// ViewModel cho màn hình tìm kiếm (mô hình MVVM).
///
/// Nguyên tắc: View chỉ VẼ, ViewModel giữ state + gọi service. Nhờ vậy bạn có
/// thể unit-test toàn bộ logic màn hình này mà không cần dựng UI.
@MainActor
@Observable
final class SearchViewModel {

    /// State máy trạng thái thay vì 3 biến rời `isLoading` / `error` / `data`.
    /// Enum khiến các tổ hợp vô lý (vừa loading vừa lỗi) trở nên BẤT KHẢ THI —
    /// điều mà TypeScript làm được nhưng ít ai kỷ luật để làm.
    enum State {
        case loading
        case loaded([Track])
        case failed(String)
    }

    var query = "top hits"
    private(set) var state: State = .loading

    /// Phụ thuộc vào protocol, không phải class cụ thể → test dễ dàng.
    private let service: MusicSearching

    init(service: MusicSearching = MusicSearchService()) {
        self.service = service
    }

    /// Gọi từ `.task(id:)` của View. Có debounce sẵn bên trong.
    func search() async {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else {
            state = .loaded([])
            return
        }

        // Debounce: chờ 400ms; nếu user gõ tiếp, SwiftUI huỷ Task cũ và
        // `Task.sleep` sẽ ném lỗi cancel → thoát sớm, không gọi mạng thừa.
        // So với RN: đây là setTimeout + clearTimeout, nhưng tự động và an toàn.
        do {
            try await Task.sleep(for: .milliseconds(400))
        } catch {
            return
        }

        state = .loading
        do {
            let tracks = try await service.search(term: term)
            // Task có thể đã bị huỷ trong lúc chờ mạng → đừng ghi đè state.
            guard !Task.isCancelled else { return }
            state = .loaded(tracks)
        } catch is CancellationError {
            return
        } catch {
            guard !Task.isCancelled else { return }
            state = .failed(error.localizedDescription)
        }
    }
}
