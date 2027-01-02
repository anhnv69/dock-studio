import AppKit

/// Cách tự đổi giao diện.
enum ShuffleMode: String, Codable, CaseIterable { case off, group, random, order
    var title: String { switch self { case .off: "Tắt"; case .group: "Cùng chủ đề"; case .random: "Ngẫu nhiên"; case .order: "Theo thứ tự" } }
    func detail(_ now: ThemeID) -> String { switch self {
        case .off: "Giữ nguyên giao diện bạn chọn."
        case .group: "Chỉ đổi trong nhóm \(ThemeGroup.of(now).rawValue). Chọn giao diện ở nhóm khác thì đổi theo nhóm đó."
        case .random: "Lấy bất kỳ trong \(ThemeID.allCases.count) giao diện, không lặp lại giao diện vừa dùng."
        case .order: "Lần lượt từ trên xuống theo danh sách bên dưới, hết thì quay lại đầu." } }
}

extension ThemeGroup {
    static func of(_ t: ThemeID) -> ThemeGroup { allCases.first { $0.ids.contains(t) }! }
    /// Thứ tự như trong Cài đặt.
    static var listed: [ThemeID] { allCases.flatMap(\.ids) }
}

/// Đổi giao diện theo giờ. Mốc tính giờ nằm trong cấu hình, nên tắt máy hay mở lại app vẫn đếm tiếp; lỡ nhiều lượt thì chỉ đổi một lần.
final class Shuffle {
    static let shared = Shuffle()
    static let times = [30, 60, 120, 180, 240, 360, 720, 1440]      // phút
    static func title(_ m: Int) -> String { m < 60 ? "\(m) phút" : m < 1440 ? "\(m / 60) tiếng" : "\(m / 1440) ngày" }

    static func next(_ mode: ShuffleMode, _ now: ThemeID) -> ThemeID {
        let l = ThemeGroup.listed
        switch mode {
        case .off: return now
        case .group: return ThemeGroup.of(now).ids.filter { $0 != now }.randomElement() ?? now
        case .random: return l.filter { $0 != now }.randomElement() ?? now
        case .order: return l[(l.firstIndex(of: now)! + 1) % l.count]
        }
    }

    private var key = ""
    private func look(_ c: Config) -> String { "\(c.shuffle) \(c.shuffleEvery) \(c.theme)" }
    /// Lúc mở app: giữ mốc cũ.
    func start() { key = look(Store.shared.config) }
    /// Vừa đổi giao diện (tự đổi hay tự tay chọn), đổi cách hoặc đổi thời gian thì đếm lại từ đầu.
    func changed(at now: Date = Date()) {
        let k = look(Store.shared.config); guard k != key else { return }
        key = k; Store.shared.config.shuffleSince = now.timeIntervalSince1970
    }
    func tick(at now: Date = Date(), busy: Bool) {
        let s = Store.shared, c = s.config, t = now.timeIntervalSince1970
        guard c.shuffle != .off, !Pulse.light else { return }
        if c.shuffleSince <= 0 || c.shuffleSince > t + 60 { s.config.shuffleSince = t; return }      // chưa có mốc, hoặc đồng hồ máy bị vặn lùi
        guard t - c.shuffleSince >= Double(c.shuffleEvery) * 60, !busy else { return }
        s.config.theme = Self.next(c.shuffle, c.theme); changed(at: now)
    }
}
