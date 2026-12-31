import AppKit
import SwiftUI

/// Bài kiểm tra cỡ màn hình, chạy trước mỗi lần phát hành (kiem-man-hinh.sh). Dock được dựng trong cửa sổ rộng đúng bằng từng cỡ màn hình,
/// rồi đo bằng số và bằng ảnh. Chỉ chạy khi có BEN_SELFTEST=man, với thư mục cấu hình riêng trong BEN_HOME.
@MainActor final class ScreenTest {
    /// Cỡ logic macOS cho chọn, từ chữ to nhất tới nhiều không gian nhất.
    static let screens: [(name: String, w: Double, h: Double)] = [
        ("MacBook 12, chữ to nhất", 1024, 640), ("MacBook Air 13, chữ to nhất", 1024, 665), ("MacBook Pro 14, chữ to", 1147, 745), ("MacBook Pro 16, chữ to nhất", 1168, 755),
        ("Màn dọc 1080", 1080, 1920), ("Màn dọc 1200", 1200, 1920), ("MacBook 12, mặc định", 1280, 800), ("MacBook Air 13, chữ to", 1280, 832), ("MacBook Pro 16, chữ to", 1312, 848),
        ("MacBook Pro 14, trung bình", 1352, 878), ("MacBook Air 11", 1366, 768), ("MacBook Air cũ, mặc định", 1440, 900), ("MacBook Air 13, mặc định", 1470, 956), ("MacBook Pro 16, trung bình", 1496, 967),
        ("4K, chữ to nhất", 1504, 846), ("MacBook Pro 14, mặc định", 1512, 982), ("5K, chữ to nhất", 1600, 900), ("MacBook Air cũ, nhiều không gian", 1680, 1050), ("MacBook Air 13, nhiều không gian", 1710, 1107),
        ("MacBook Pro 16, mặc định", 1728, 1117), ("MacBook Pro 14, nhiều không gian", 1800, 1169), ("Full HD, 4K mặc định", 1920, 1080), ("MacBook Air 15, nhiều không gian", 1920, 1243), ("5K, chữ to", 2048, 1152),
        ("MacBook Pro 16, nhiều không gian", 2056, 1329), ("iMac 24, mặc định", 2240, 1260), ("iMac 24, nhiều không gian", 2520, 1418), ("4K và 5K, 2560", 2560, 1440), ("5K, 2880", 2880, 1620), ("4K, 3008; 6K mặc định", 3008, 1692),
        ("5K, nhiều không gian", 3200, 1800), ("4K, 3360", 3360, 1890), ("Siêu rộng 3440", 3440, 1440), ("6K, 3384", 3384, 1904), ("4K, 1x", 3840, 2160), ("5K, 1x", 5120, 2880), ("Siêu rộng 5120", 5120, 1440), ("6K, 1x", 6016, 3384),
    ]
    private static var me: ScreenTest?
    private let c: DockController, app: AppDelegate, env = ProcessInfo.processInfo.environment
    private var t = CACurrentMediaTime() + 1, bad: [String: Int] = [:], runs = 0, done = 0
    private let apps: [String] = {
        let d = ["/System/Applications", "/System/Applications/Utilities"].flatMap { p in ((try? FileManager.default.contentsOfDirectory(atPath: p)) ?? []).filter { $0.hasSuffix(".app") }.sorted().map { p + "/" + $0 } }
        return d + (0..<160).map { "/Applications/Ứng dụng thử số \($0).app" }
    }()
    static func run(_ a: AppDelegate, _ c: DockController) { me = ScreenTest(a, c); me!.all() }
    private init(_ a: AppDelegate, _ c: DockController) { app = a; self.c = c }

    private func all() {
        DockController.stepping = true; Pets.shared.hidden = false
        let part = env["BEN_MAN"] ?? "so,anh,giaodien,bang,doi", t0 = CACurrentMediaTime()
        for p in part.split(separator: ",") {
            switch p { case "so": numbers(); case "anh": pictures(); pattern(); case "giaodien": themes(); case "bang": panels(); case "doi": changes(); default: say("có phần kiểm tra tên \(p)", false, "") }
        }
        for (k, n) in bad.sorted(by: { $0.key < $1.key }) { print("HONG tổng:", k, "×\(n)") }
        print(bad.isEmpty ? "OK   " : "HONG ", "\(part): \(done) lần đo, \(Int(CACurrentMediaTime() - t0)) giây"); print("HET"); fflush(stdout); exit(bad.isEmpty ? 0 : 1)
    }
    private func say(_ what: String, _ ok: Bool, _ detail: @autoclosure () -> String) {
        done += 1; guard !ok else { return }
        bad[what, default: 0] += 1; if bad[what]! <= 6 { print("HONG", what, "|", detail()); fflush(stdout) }
    }

    // MARK: Dựng dock ở một cỡ

    private func set(_ size: CGSize, icon: Double, mag: Double, apps n: Int, theme: ThemeID? = nil, widgets: [WidgetKind] = [.clock, .focus, .system]) {
        let s = Store.shared; var q = s.config
        q.iconSize = icon; q.magnifyOn = mag > 1; q.magnify = max(1.1, mag); if let theme { q.theme = theme }
        let i = q.workspaces.firstIndex { $0.id == q.current } ?? 0
        q.workspaces[i].apps = Array(apps.prefix(n)); q.workspaces[i].widgets = widgets; q.workspaces[i].folders = []; s.config = q
        c.thu = size; c.rebuild(); c.place(); c.park(nil)
    }
    private func label(_ s: (name: String, w: Double, h: Double), _ i: Double, _ m: Double, _ n: Int) -> String { "\(s.name) \(Int(s.w))×\(Int(s.h)), icon \(Int(i)), phóng \(m), \(n) app" }
    /// Số app để dock lúc phóng to dài gần đúng `want`.
    private func fill(_ size: CGSize, _ icon: Double, _ mag: Double, _ want: Double) -> Int {
        set(size, icon: icon, mag: mag, apps: 0); let a = c.state.total + (mag - 1) * 2.5 * icon
        return max(0, min(apps.count, Int((want - a) / (icon + 8))))
    }

    // MARK: Đo bằng số: mọi cỡ màn hình, icon, mức phóng, số app

    private func numbers() {
        let few = env["BEN_NGAN"] != nil
        for s in Self.screens { for icon in few ? [32.0, 46, 72] : [32.0, 36, 40, 41, 46, 54, 64, 72] { for mag in few ? [1.0, 1.55, 2] : [1.0, 1.1, 1.55, 1.8, 2] { for n in few ? [0, 12, 40] : [0, 1, 4, 9, 14, 20, 28, 40, 64] {
            set(CGSize(width: s.w, height: s.h), icon: icon, mag: mag, apps: n)
            let st = c.state, W = s.w, rest = st.slots, name = label(s, icon, mag, n), a0 = st.rest0, w0 = st.restW
            func now() {
                say("dock nằm trong màn hình", st.x0 >= 13.9 && st.x0 + st.total <= W - 13.9, "\(name): \(st.x0) … \(st.x0 + st.total)")
                say("các ô nối liền nhau", zip(st.slots, st.slots.dropFirst()).allSatisfy { abs($0.x + $0.w - $1.x) < 0.01 } && st.slots.allSatisfy { $0.w > 0 && $0.icon > 0 }, name)
                say("khung vẽ không rộng hơn cửa sổ", self.c.panel.frame.width == W && self.c.panel.frame.minX == self.c.area.minX, "\(name): \(self.c.panel.frame)")
            }
            now()
            for u in stride(from: 0.0, through: 1, by: 0.05) { c.park(a0 + w0 * u); now()
                let top = DockController.margin + 12 * st.k + (st.slots.map(\.icon).max() ?? 0); say("biểu tượng, độ nảy và nhãn không chạm trần cửa sổ", top + 26 * st.k + 22 + 12 <= DockController.windowH, "\(name): \(top)") }
            for r in rest where r.item.isIcon { let m = r.x + r.w / 2; c.park(m); let on = c.slot(at: m)
                say("chuột chỉ đúng biểu tượng", on?.id == r.id, "\(name): \(r.id) → \(on?.id ?? "không có")")
                say("biểu tượng dưới chuột lớn nhất", (on?.icon ?? 0) >= (st.slots.filter { $0.item.isIcon }.map(\.icon).max() ?? 0) - 0.01, name) }
        } } } }
    }

    // MARK: Đo bằng ảnh

    private func beat(_ n: Int) { for _ in 0..<n { t += 1.0 / 60; c.step(at: t) } }
    /// `scale` là 1 thì chụp như màn hình thường, 2 là Retina.
    private func shot(_ scale: Double) -> NSBitmapImageRep? {
        guard let v = c.panel.contentView else { return nil }
        v.layoutSubtreeIfNeeded(); CATransaction.flush()
        guard let r = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(v.bounds.width * scale), pixelsHigh: Int(v.bounds.height * scale), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 32) else { return nil }
        r.size = v.bounds.size; v.cacheDisplay(in: v.bounds, to: r); return r
    }
    /// Đứng yên rồi chụp hai lần: một lần trong cửa sổ rộng bằng màn hình, một lần trong cửa sổ rộng hơn hẳn. Mọi lớp neo đúng góc thì hai ảnh giống hệt nhau.
    private func look(_ name: String, _ scale: Double) {
        let st = c.state, W = c.area.width, glass = [.kinh, .kinhtrong].contains(Store.shared.config.theme)
        // Hai vòng: vòng đầu để giao diện nhận trạng thái mới, vòng sau để vẽ xong.
        for _ in 0..<2 { RunLoop.main.run(mode: .default, before: Date() + 0.003); CATransaction.flush() }
        guard let a = shot(scale) else { return say("chụp được dock", false, name) }
        var f = c.panel.frame; f.size.width += 700; c.panel.setFrame(f, display: false); let b = shot(scale); c.place()
        guard let b, let pa = a.bitmapData, let pb = b.bitmapData else { return say("chụp được dock", false, name) }
        var off = 0; let ra = a.bytesPerRow, rb = b.bytesPerRow, w = a.pixelsWide, h = a.pixelsHigh
        for y in 0..<h { let p = pa + y * ra, q = pb + y * rb; if memcmp(p, q, w * 4) == 0 { continue }
            for x in 0..<w { let i = x * 4; if abs(Int(p[i]) - Int(q[i])) + abs(Int(p[i + 1]) - Int(q[i + 1])) + abs(Int(p[i + 2]) - Int(q[i + 2])) + abs(Int(p[i + 3]) - Int(q[i + 3])) > 48 { off += 1 } } }
        let part = Double(off) / (st.total * st.height * scale * scale)
        say("các lớp không trượt khỏi nhau", part < 0.004, "\(name): \(String(format: "%.1f", part * 100))% dock bị lệch")
        if glass { return save(a, name, part) }
        let y = h - Int((DockController.margin + st.height / 2) * scale); var l = -1, r = -1; for x in 0..<w where pa[y * ra + x * 4 + 3] > 110 { if l < 0 { l = x }; r = x }
        let dl = Double(l) / scale - st.x0, dr = Double(r + 1) / scale - st.x0 - st.total
        say("nền khớp hai mép dock", abs(dl) < 1.1 && abs(dr) < 1.1, "\(name): trái \(String(format: "%.1f", dl)), phải \(String(format: "%.1f", dr))")
        var top = 0; for y in 0..<2 { for x in 0..<w where pa[y * ra + x * 4 + 3] > 12 { top += 1 } }; say("hình không bị cắt ở trần cửa sổ", top == 0, name)
        say("chụp đúng bề rộng màn hình", w == Int(W * scale), name); save(a, name, part)
    }
    private func save(_ a: NSBitmapImageRep, _ name: String, _ part: Double) { runs += 1
        if let o = env["BEN_ANH"] { try? a.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: "\(o)/\(String(format: "%04d", runs)) \(name.replacingOccurrences(of: "/", with: "-")).png")) } }
    /// Rê chuột bằng đúng đường mà app dùng, rồi đợi dock đứng yên.
    private func hover(_ u: Double?) {
        let f = c.panel.frame, st = c.state
        c.pointer(u.map { NSPoint(x: f.minX + st.rest0 + st.restW * $0, y: f.minY + DockController.margin + st.height / 2) } ?? NSPoint(x: f.minX + 5, y: f.minY + 400)); beat(50)
    }
    /// Mỗi màn hình: dock ngắn, dock dài hơn một chút so với mốc từng gây lỗi, và dock kín màn hình.
    private func pictures() {
        for (i, s) in Self.screens.enumerated() { let size = CGSize(width: s.w, height: s.h), icon = [40.0, 72, 32, 54][i % 4], mag = [1.55, 2.0, 1.8][i % 3]
            for n in [4, fill(size, icon, mag, s.w - 60), fill(size, icon, mag, s.w * 1.25)] {
                set(size, icon: icon, mag: mag, apps: n, theme: [.dalat, .phoco, .caurong, .ben][i % 4]); hover(nil)
                for u in n == 4 ? [0.5] : [nil, 0.02, 0.5, 0.98] { hover(u); look(label(s, icon, mag, n) + (u.map { ", rê \($0)" } ?? ", đứng yên"), s.w >= 3840 || i % 3 == 2 ? 1 : 2) }
            } }
    }
    /// Dock dài hơn ảnh nền thì hoạ tiết phải giữ nguyên cỡ: cùng một chỗ, dock 3000 điểm và dock 3812 điểm phải vẽ giống nhau.
    private func pattern() {
        for th in [ThemeID.gachbong, .phienda, .tau] { let k = 1.0, h = 67.0
            func strip(_ w: Double) -> CGImage? { Snap(Scene(theme: Theme.all[th]!, w: w, h: h, k: k, x0: -206, still: true).offset(x: -400).frame(width: 2400, height: h + Scene.head, alignment: .topLeading).clipped(), 1).cgImage }
            guard let a = strip(3000), let b = strip(3812), let p = a.dataProvider?.data as Data?, let q = b.dataProvider?.data as Data? else { say("vẽ được hoạ tiết", false, th.rawValue); continue }
            let off = zip(p, q).reduce(0) { $0 + (abs(Int($1.0) - Int($1.1)) > 40 ? 1 : 0) }; say("hoạ tiết không bị kéo giãn", p.count == q.count && Double(off) / Double(p.count) < 0.01, "\(th.rawValue): \(off * 100 / max(1, p.count))%")
        }
    }
    private func themes() {
        let want = (env["BEN_THEMES"] ?? "").split(separator: ",").compactMap { ThemeID(rawValue: String($0)) }
        for th in want.isEmpty ? ThemeID.allCases : want { for (w, h, icon) in [(1024.0, 640.0, 40.0), (1800, 1169, 72), (3840, 2160, 72), (5120, 1440, 64)] { let size = CGSize(width: w, height: h)
            set(size, icon: icon, mag: 1.8, apps: fill(size, icon, 1.8, w * 1.1), theme: th); hover(nil); hover(0.5); look("\(th.rawValue) \(Int(w))", w > 3000 ? 1 : 2) } }
    }

    // MARK: Bảng tiện ích và cửa sổ

    private func panels() {
        for s in Self.screens where s.h < 770 || s.w == 1080 || s.w == 1800 || s.h == 1440 { for icon in [32.0, 72] {
            set(CGSize(width: s.w, height: s.h), icon: icon, mag: 1.55, apps: 6, widgets: WidgetKind.allCases); hover(nil)
            let kinds = WidgetKind.allCases.map { PopKind.widget($0) } + [.workspaces, .folder("/System/Applications")]
            for k in kinds { for id in [c.state.slots.first!, c.state.slots.last!] {
                Popup.shared.show(k, c, id, key: false); RunLoop.main.run(mode: .default, before: Date() + 0.01)
                guard let f = Popup.shared.frame else { say("mở được bảng", false, "\(k)"); continue }; let a = c.area, bar = NSStatusBar.system.thickness
                say("bảng nằm trọn trong màn hình", f.minX >= a.minX && f.maxX <= a.maxX && f.minY >= a.minY && f.maxY <= a.maxY - bar, "\(k) trên \(s.name) \(Int(s.w))×\(Int(s.h)), icon \(Int(icon)): cao \(Int(f.height)), \(f)")
            } }; Popup.shared.close()
        } }
        for h in [596.0, 641, 773, 854, 1130] { let v = NSHostingView(rootView: WelcomeView(room: h - 40) {}).fittingSize.height; say("cửa sổ chào mừng vừa màn hình", v + 28 <= h && v > 300, "màn \(h): cao \(v)") }
        let ask = NSHostingView(rootView: AskView()).fittingSize.height; say("cửa sổ cập nhật vừa màn hình thấp nhất", ask + 28 <= 596, "cao \(ask)")
        for h in [596.0, 641, 773, 1130] { let z = AppDelegate.settingsSize(h); say("cửa sổ cài đặt vừa màn hình", z.height + 28 <= h && z.height >= 520, "màn \(h): \(z)") }
    }

    // MARK: Đổi cỡ màn hình khi app đang chạy, hai màn hình khác cỡ

    private func changes() {
        let sizes = [(1024.0, 640.0), (1512, 982), (1800, 1169), (1024, 640), (3840, 2160), (1147, 745), (5120, 1440), (1470, 956)]
        set(CGSize(width: 1800, height: 1169), icon: 54, mag: 1.8, apps: 40, theme: .dalat); hover(0.5)
        for (w, h) in sizes { c.thu = CGSize(width: w, height: h); c.rebuild(); c.place(); beat(1); look("đang rê thì đổi sang \(Int(w))", 1); hover(0.5); look("đổi sang \(Int(w))", 1); hover(nil); look("đổi sang \(Int(w)), đứng yên", 1)
            say("đổi cỡ xong dock vẫn trong màn hình", c.state.x0 >= 13.9 && c.state.x0 + c.state.total <= w - 13.9, "\(w)") }
        for m in [2.0, 1.1, 1.8, 1.3] { c.thu = CGSize(width: 1512, height: 982); var q = Store.shared.config; q.magnify = m; Store.shared.config = q; c.rebuild(); c.place(); beat(1); look("kéo mức phóng to tới \(m)", 1); hover(0.5) }
        let d = DockController(screen: c.screen)
        for (w, h) in sizes { d.thu = CGSize(width: w, height: h); d.rebuild(); d.place(); c.thu = CGSize(width: 1800, height: 1169); c.rebuild(); c.place(); d.park(d.state.rest0 + d.state.restW / 2)
            say("mỗi màn hình có dock vừa riêng nó", d.state.x0 >= 13.9 && d.state.x0 + d.state.total <= w - 13.9 && d.panel.frame.width == w && c.state.x0 + c.state.total <= 1786.1 && c.panel.frame.width == 1800, "\(w)") }
        d.close()
        // Đường thật khi macOS báo đổi màn hình: app dựng lại dock theo màn hình đang có.
        c.thu = nil; NotificationCenter.default.post(name: NSApplication.didChangeScreenParametersNotification, object: nil); RunLoop.main.run(mode: .default, before: Date() + 0.2)
        say("macOS báo đổi màn hình thì dock dựng lại đúng cỡ", !app.docks.isEmpty && app.docks.allSatisfy { $0.panel.frame.width == $0.screen.frame.width && $0.state.x0 + $0.state.total <= $0.screen.frame.width - 13.9 }, "")
    }
}
