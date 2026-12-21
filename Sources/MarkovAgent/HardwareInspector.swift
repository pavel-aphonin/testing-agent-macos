import Foundation
import Darwin

public enum MemoryPressureLevel: String, Sendable {
    case normal
    case moderate
    case high

    public func label(_ lang: AppLanguage) -> String {
        switch (self, lang) {
        case (.normal, .ru): return "Нормальная"
        case (.normal, .en): return "Nominal"
        case (.moderate, .ru): return "Умеренная"
        case (.moderate, .en): return "Moderate"
        case (.high, .ru): return "Высокая"
        case (.high, .en): return "High"
        }
    }
}

public struct HardwareSnapshot: Sendable {
    public let macModelName: String
    public let chipName: String
    public let cpuCores: Int
    public let totalMemoryGB: Int
    public let usedMemoryGB: Double
    public let freeDiskSpaceGB: Double
    public let totalDiskSpaceGB: Int
    public let memoryPressure: MemoryPressureLevel
    public let xcodeAvailable: Bool
    public let llamaServerPath: String?
    public let llamaServerListening: Bool
    public let simMirrorPath: String?
    public let simMirrorListening: Bool
    public let osVersionString: String

    public var freeMemoryGB: Double {
        max(0.0, Double(totalMemoryGB) - usedMemoryGB)
    }

    public var recommendedProfile: AgentProfile {
        if totalMemoryGB >= 36 {
            return .fullAI
        } else if totalMemoryGB >= 18 {
            return .compactAI
        } else {
            return .coreOnly
        }
    }
}

public enum HardwareInspector {
    private static let cachedMacModelName: String = {
        // Read marketing model family from sysctl hw.model or localized host name without slow subprocesses
        var size: Int = 0
        var rawModel = ""
        if sysctlbyname("hw.model", nil, &size, nil, 0) == 0, size > 0 {
            var buffer = [CChar](repeating: 0, count: size)
            if sysctlbyname("hw.model", &buffer, &size, nil, 0) == 0 {
                let bytes = buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }
                rawModel = String(decoding: bytes, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }
        let lowerModel = rawModel.lowercased()
        if lowerModel.contains("macbookpro") { return "MacBook Pro" }
        if lowerModel.contains("macbookair") { return "MacBook Air" }
        if lowerModel.contains("macmini") { return "Mac mini" }
        if lowerModel.contains("imac") { return "iMac" }
        if lowerModel.contains("macpro") { return "Mac Pro" }

        let hostLower = (Host.current().localizedName ?? "").lowercased()
        if hostLower.contains("air") { return "MacBook Air" }
        if hostLower.contains("studio") { return "Mac Studio" }
        if hostLower.contains("mini") { return "Mac mini" }
        if hostLower.contains("imac") { return "iMac" }
        if hostLower.contains("macbook") { return "MacBook Pro" }

        // Apple Silicon Mac13,1 / Mac13,2 / Mac14,13 / Mac14,14 / Mac15,14 are Mac Studio; most high-RAM laptops are MacBook Pro
        if ["mac13,1", "mac13,2", "mac14,13", "mac14,14", "mac15,14"].contains(lowerModel) {
            return "Mac Studio"
        }
        if ["mac14,2", "mac14,15", "mac15,12", "mac15,13", "mac16,12", "mac16,13"].contains(lowerModel) {
            return "MacBook Air"
        }
        return "MacBook Pro"
    }()

    public static func readChipBrand() -> String {
        var size: Int = 0
        if sysctlbyname("machdep.cpu.brand_string", nil, &size, nil, 0) == 0, size > 0 {
            var buffer = [CChar](repeating: 0, count: size)
            if sysctlbyname("machdep.cpu.brand_string", &buffer, &size, nil, 0) == 0 {
                let bytes = buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }
                let str = String(decoding: bytes, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
                if !str.isEmpty { return str }
            }
        }
        return "Apple Silicon"
    }

    public static func readDiskSpaceGB() -> (freeGB: Double, totalGB: Int) {
        let home = NSHomeDirectory()
        if let attrs = try? FileManager.default.attributesOfFileSystem(forPath: home) {
            let freeBytes = (attrs[.systemFreeSize] as? NSNumber)?.doubleValue ?? 0.0
            let totalBytes = (attrs[.systemSize] as? NSNumber)?.doubleValue ?? 0.0
            let freeGB = (freeBytes / 1_000_000_000.0 * 10.0).rounded() / 10.0
            let totalGB = Int((totalBytes / 1_000_000_000.0).rounded())
            return (freeGB, totalGB)
        }
        return (0.0, 0)
    }

    public static func readFreeDiskSpaceGB() -> Double {
        readDiskSpaceGB().freeGB
    }

    public static func readMemoryStats() -> (totalGB: Int, usedGB: Double, pressure: MemoryPressureLevel) {
        let physicalBytes = ProcessInfo.processInfo.physicalMemory
        let totalGB = Int((Double(physicalBytes) / 1_073_741_824.0).rounded())

        var vmStats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.size / MemoryLayout<integer_t>.size)
        let hostPort = mach_host_self()
        let kr = withUnsafeMutablePointer(to: &vmStats) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                host_statistics64(hostPort, HOST_VM_INFO64, intPtr, &count)
            }
        }
        mach_port_deallocate(mach_task_self_, hostPort)

        guard kr == KERN_SUCCESS else {
            return (totalGB, 0.0, .normal)
        }

        var pageSize: vm_size_t = 16384
        host_page_size(mach_host_self(), &pageSize)
        let pageBytes = UInt64(pageSize)
        let usedPages = UInt64(vmStats.active_count) + UInt64(vmStats.wire_count) + UInt64(vmStats.compressor_page_count)
        let usedBytes = usedPages * pageBytes
        let usedGB = (Double(usedBytes) / 1_073_741_824.0 * 100.0).rounded() / 100.0

        let ratio = Double(usedBytes) / Double(max(physicalBytes, 1))
        let pressure: MemoryPressureLevel
        if ratio > 0.86 {
            pressure = .high
        } else if ratio > 0.70 {
            pressure = .moderate
        } else {
            pressure = .normal
        }
        return (totalGB, usedGB, pressure)
    }

    public static func locateLlamaServer() -> String? {
        let candidates = [
            "/opt/homebrew/bin/llama-server",
            "/opt/homebrew/opt/llama.cpp/bin/llama-server",
            "/usr/local/bin/llama-server"
        ]
        for path in candidates where FileManager.default.isExecutableFile(atPath: path) {
            return path
        }
        return nil
    }

    public static func locateSimMirror() -> String? {
        let bundleExecDir = Bundle.main.executableURL?.deletingLastPathComponent().path
        var candidates: [String] = []
        if let dir = bundleExecDir {
            candidates.append("\(dir)/SimMirror")
            candidates.append("\(dir)/sim-mirror")
        }
        candidates.append(contentsOf: [
            "/Users/pavelafonin/Projects/AI/testing-agent-sim-mirror/.build/release/SimMirror",
            "/Users/pavelafonin/Projects/AI/testing-agent-sim-mirror/.build/release/sim-mirror",
            "/Users/pavelafonin/Projects/AI/testing-agent-sim-mirror/.build/arm64-apple-macosx/release/SimMirror",
            "/usr/local/bin/sim-mirror"
        ])
        for path in candidates where FileManager.default.isExecutableFile(atPath: path) {
            return path
        }
        return nil
    }

    public static func isTCPPortOpen(host: String = "127.0.0.1", port: UInt16, timeoutMs: Int32 = 180) -> Bool {
        let sock = socket(AF_INET, SOCK_STREAM, 0)
        guard sock >= 0 else { return false }
        defer { close(sock) }

        let flags = fcntl(sock, F_GETFL, 0)
        _ = fcntl(sock, F_SETFL, flags | O_NONBLOCK)

        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = port.bigEndian
        inet_pton(AF_INET, host, &addr.sin_addr)

        let res = withUnsafePointer(to: &addr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { saPtr in
                connect(sock, saPtr, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        if res == 0 { return true }
        guard errno == EINPROGRESS else { return false }

        var pfd = pollfd(fd: sock, events: Int16(POLLOUT), revents: 0)
        let polled = poll(&pfd, 1, timeoutMs)
        guard polled > 0 && (pfd.revents & Int16(POLLOUT)) != 0 else { return false }

        var soError: Int32 = 0
        var len = socklen_t(MemoryLayout<Int32>.size)
        getsockopt(sock, SOL_SOCKET, SO_ERROR, &soError, &len)
        return soError == 0
    }

    public static func captureSnapshot() -> HardwareSnapshot {
        let chip = readChipBrand()
        let cores = ProcessInfo.processInfo.activeProcessorCount
        let mem = readMemoryStats()
        let disk = readDiskSpaceGB()
        let xcodeExists = FileManager.default.isExecutableFile(atPath: "/usr/bin/xcrun")
            && (FileManager.default.fileExists(atPath: "/Applications/Xcode.app")
                || FileManager.default.fileExists(atPath: "/Library/Developer/CommandLineTools"))
        let llamaPath = locateLlamaServer()
        let llamaOpen = isTCPPortOpen(port: 8080)
        let mirrorPath = locateSimMirror()
        let mirrorOpen = isTCPPortOpen(port: 9999)
        let osVer = ProcessInfo.processInfo.operatingSystemVersion
        let osString = "macOS \(osVer.majorVersion).\(osVer.minorVersion)"

        return HardwareSnapshot(
            macModelName: cachedMacModelName,
            chipName: chip,
            cpuCores: cores,
            totalMemoryGB: mem.totalGB,
            usedMemoryGB: mem.usedGB,
            freeDiskSpaceGB: disk.freeGB,
            totalDiskSpaceGB: disk.totalGB,
            memoryPressure: mem.pressure,
            xcodeAvailable: xcodeExists,
            llamaServerPath: llamaPath,
            llamaServerListening: llamaOpen,
            simMirrorPath: mirrorPath,
            simMirrorListening: mirrorOpen,
            osVersionString: osString
        )
    }
}
