import ReplayKit
import CoreImage
import UIKit

/// 系统录屏广播扩展：抓整屏画面 -> 压成 JPEG -> 按小O投屏协议发给电脑
/// 协议：TCP 连电脑 8871，先发 "OO3|设备名|自增ID\r\n"，电脑回 "OK|电脑名\r\n"，
/// 之后每帧 4 字节大端长度 + JPEG 数据。
class SampleHandler: RPBroadcastSampleHandler {

    private let discoverPort: UInt16 = 8870
    private let framePort: UInt16 = 8871

    private var sock: Int32 = -1
    private var targetIp: String = ""
    private var ctx = CIContext(options: [.useSoftwareRenderer: false])
    private var q = DispatchQueue(label: "oo.broadcast.send")
    private var lastAt: CFTimeInterval = 0
    private var lastTry: CFTimeInterval = 0
    private var stopped = false
    private var interval: CFTimeInterval = 1.0 / 20.0
    private var maxWidth: CGFloat = 1600
    private var quality: CGFloat = 0.55

    override func broadcastStarted(withSetupInfo setupInfo: [String: NSObject]?) {
        stopped = false
        log("broadcast started")
        q.async { [weak self] in
            guard let self = self else { return }
            if let ip = self.discover() {
                self.targetIp = ip
                self.log("target \(ip)")
                _ = self.connect(ip)
            } else {
                self.log("no pc found")
            }
        }
    }

    override func broadcastFinished() {
        stopped = true
        closeSock()
        log("broadcast finished")
    }

    override func processSampleBuffer(_ sampleBuffer: CMSampleBuffer, with sampleBufferType: RPSampleBufferType) {
        guard sampleBufferType == .video, !stopped else { return }
        let now = CFAbsoluteTimeGetCurrent()
        if now - lastAt < interval { return }
        lastAt = now

        guard let px = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        sendFrame(px)
    }

    // MARK: - 画面

    private func sendFrame(_ px: CVPixelBuffer) {
        if sock < 0 {
            let now = CFAbsoluteTimeGetCurrent()
            if now - lastTry < 2 { return }
            lastTry = now
            if targetIp.isEmpty {
                if let ip = discover() { targetIp = ip }
            }
            if targetIp.isEmpty || !connect(targetIp) { return }
        }

        var ci = CIImage(cvPixelBuffer: px)
        let w = ci.extent.width
        if w > maxWidth {
            let s = maxWidth / w
            ci = ci.transformed(by: CGAffineTransform(scaleX: s, y: s))
        }
        guard let cg = ctx.createCGImage(ci, from: ci.extent) else { return }
        guard let data = UIImage(cgImage: cg).jpegData(compressionQuality: quality) else { return }

        var len = UInt32(data.count).bigEndian
        let head = withUnsafeBytes(of: &len) { Data($0) }
        if !sendAll(head) { closeSock(); return }
        if !sendAll(data) { closeSock(); return }
    }

    // MARK: - 网络

    private func discover() -> String? {
        let fd = socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP)
        if fd < 0 { return nil }
        defer { close(fd) }

        var yes: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_BROADCAST, &yes, socklen_t(MemoryLayout<Int32>.size))
        var tv = timeval(tv_sec: 1, tv_usec: 0)
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))

        let msg = "OO1|ios-\(UUID().uuidString.prefix(6))|iPhone|phone|\(framePort)"
        var dst = sockaddr_in()
        dst.sin_family = sa_family_t(AF_INET)
        dst.sin_port = discoverPort.bigEndian
        dst.sin_addr.s_addr = inet_addr("255.255.255.255")

        for _ in 0..<4 {
            msg.withCString { p in
                withUnsafePointer(to: &dst) { ap in
                    ap.withMemoryRebound(to: sockaddr.self, capacity: 1) { sa in
                        _ = sendto(fd, p, strlen(p), 0, sa, socklen_t(MemoryLayout<sockaddr_in>.size))
                    }
                }
            }
            var buf = [UInt8](repeating: 0, count: 1024)
            var from = sockaddr_in()
            var flen = socklen_t(MemoryLayout<sockaddr_in>.size)
            let n = withUnsafeMutablePointer(to: &from) { fp in
                fp.withMemoryRebound(to: sockaddr.self, capacity: 1) { sa in
                    recvfrom(fd, &buf, buf.count, 0, sa, &flen)
                }
            }
            if n > 0 {
                let s = String(bytes: buf[0..<n], encoding: .utf8) ?? ""
                if s.hasPrefix("OO1|") && s.contains("|pc|") {
                    var ipBuf = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
                    var a = from.sin_addr
                    inet_ntop(AF_INET, &a, &ipBuf, socklen_t(INET_ADDRSTRLEN))
                    return String(cString: ipBuf)
                }
            }
        }
        return nil
    }

    private func connect(_ ip: String) -> Bool {
        closeSock()
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        if fd < 0 { return false }

        var tv = timeval(tv_sec: 3, tv_usec: 0)
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))
        setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))
        var yes: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &yes, socklen_t(MemoryLayout<Int32>.size))

        var a = sockaddr_in()
        a.sin_family = sa_family_t(AF_INET)
        a.sin_port = framePort.bigEndian
        a.sin_addr.s_addr = inet_addr(ip)

        let r = withUnsafePointer(to: &a) { ap in
            ap.withMemoryRebound(to: sockaddr.self, capacity: 1) { sa in
                Darwin.connect(fd, sa, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        if r != 0 { close(fd); log("connect fail \(ip)"); return false }

        let hello = "OO3|iPhone|ios-\(Int(Date().timeIntervalSince1970) % 100000)\r\n"
        if !writeAll(fd, Data(hello.utf8)) { close(fd); return false }

        var buf = [UInt8](repeating: 0, count: 128)
        let n = read(fd, &buf, buf.count)
        let resp = n > 0 ? (String(bytes: buf[0..<n], encoding: .utf8) ?? "") : ""
        if !resp.hasPrefix("OK|") { close(fd); log("handshake fail"); return false }

        sock = fd
        log("connected \(ip)")
        return true
    }

    private func writeAll(_ fd: Int32, _ d: Data) -> Bool {
        var off = 0
        return d.withUnsafeBytes { raw -> Bool in
            guard let base = raw.baseAddress else { return false }
            while off < d.count {
                let n = Darwin.send(fd, base + off, d.count - off, 0)
                if n <= 0 { return false }
                off += n
            }
            return true
        }
    }

    private func sendAll(_ d: Data) -> Bool {
        if sock < 0 { return false }
        return writeAll(sock, d)
    }

    private func closeSock() {
        if sock >= 0 { close(sock); sock = -1 }
    }

    private func log(_ s: String) {
        NSLog("[oocast] %@", s)
    }
}