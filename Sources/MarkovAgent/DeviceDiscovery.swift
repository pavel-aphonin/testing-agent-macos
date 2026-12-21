import Foundation
import CoreGraphics
import AppKit

public struct SimulatorDevice: Identifiable, Hashable, Sendable {
    public let udid: String
    public let name: String
    public let runtime: String
    public let state: String
    public let deviceTypeIdentifier: String

    public var id: String { udid }
    public var isBooted: Bool { state.lowercased() == "booted" }
}

public struct AndroidAVD: Identifiable, Hashable, Sendable {
    public let name: String
    public let path: String?

    public var id: String { name }
}

@MainActor
@Observable
public final class DeviceDiscovery {
    public var iosSimulators: [SimulatorDevice] = []
    public var filteredProtectedCount: Int = 0
    public var androidAVDs: [AndroidAVD] = []
    public var isRefreshing: Bool = false
    public var screenCaptureGranted: Bool = false
    public var simMirrorActive: Bool = false
    public var lastRefreshDate: Date?

    public init() {
        self.screenCaptureGranted = CGPreflightScreenCaptureAccess()
        self.simMirrorActive = HardwareInspector.isTCPPortOpen(port: 9999)
    }

    nonisolated public static func isProtectedQADevice(_ name: String) -> Bool {
        let lower = name.lowercased()
        return lower.contains("qa еда")
            || lower.contains("qa_еда")
            || lower.contains("qa-еда")
            || lower.contains("еда qa")
            || lower.contains("qa food")
            || lower.contains("qa_food")
            || lower.contains("qa-food")
            || lower.contains("food qa")
            || lower.contains("food_")
            || lower.contains("codex_")
            || lower.contains("pixel_10_pro_xl")
            || lower.contains("pixel 10 pro xl")
    }

    public func refreshAll() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer {
            isRefreshing = false
            lastRefreshDate = Date()
        }

        let scGranted = CGPreflightScreenCaptureAccess()
        let mirrorUp = await Task.detached {
            HardwareInspector.isTCPPortOpen(port: 9999)
        }.value

        let simResult = await Task.detached {
            Self.fetchSimulatorsSync()
        }.value

        let avds = await Task.detached {
            Self.fetchAndroidAVDsSync()
        }.value

        self.screenCaptureGranted = scGranted
        self.simMirrorActive = mirrorUp
        self.iosSimulators = simResult.devices
        self.filteredProtectedCount = simResult.protectedCount
        self.androidAVDs = avds
    }

    public func requestScreenCapturePermission() {
        _ = CGRequestScreenCaptureAccess()
        screenCaptureGranted = CGPreflightScreenCaptureAccess()
        if !screenCaptureGranted,
           let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(url)
        }
    }

    public func bootSimulator(_ sim: SimulatorDevice) async {
        let udid = sim.udid
        await Task.detached {
            _ = Self.runCommand("/usr/bin/xcrun", arguments: ["simctl", "boot", udid])
            _ = Self.runCommand("/usr/bin/open", arguments: ["-a", "Simulator"])
        }.value
        await refreshAll()
    }

    nonisolated public static func fetchSimulatorsSync() -> (devices: [SimulatorDevice], protectedCount: Int) {
        guard FileManager.default.isExecutableFile(atPath: "/usr/bin/xcrun") else {
            return ([], 0)
        }
        let output = runCommand("/usr/bin/xcrun", arguments: ["simctl", "list", "devices", "available", "-j"])
        guard let data = output.data(using: .utf8),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let devicesMap = root["devices"] as? [String: [[String: Any]]] else {
            return ([], 0)
        }

        var list: [SimulatorDevice] = []
        var protectedSkipped = 0

        for (runtimeKey, entries) in devicesMap {
            guard runtimeKey.contains("iOS") else { continue }
            var cleanRuntime = runtimeKey
                .replacingOccurrences(of: "com.apple.CoreSimulator.SimRuntime.", with: "")
                .replacingOccurrences(of: "iOS-", with: "iOS ")
                .replacingOccurrences(of: "-", with: ".")
            if let extraRange = cleanRuntime.range(of: "\\.(iPhone|iPad).*$", options: .regularExpression) {
                cleanRuntime.removeSubrange(extraRange)
            }

            for item in entries {
                let isAvail = (item["isAvailable"] as? Bool) ?? true
                guard isAvail,
                      let udid = item["udid"] as? String,
                      let name = item["name"] as? String else { continue }

                if isProtectedQADevice(name) {
                    protectedSkipped += 1
                    continue
                }

                let state = (item["state"] as? String) ?? "Shutdown"
                let devType = (item["deviceTypeIdentifier"] as? String) ?? ""
                list.append(SimulatorDevice(
                    udid: udid,
                    name: name,
                    runtime: cleanRuntime,
                    state: state,
                    deviceTypeIdentifier: devType
                ))
            }
        }

        list.sort { lhs, rhs in
            if lhs.isBooted != rhs.isBooted {
                return lhs.isBooted && !rhs.isBooted
            }
            if lhs.runtime != rhs.runtime {
                return lhs.runtime > rhs.runtime
            }
            return lhs.name < rhs.name
        }

        return (list, protectedSkipped)
    }

    nonisolated public static func fetchAndroidAVDsSync() -> [AndroidAVD] {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let envAndroidHome = ProcessInfo.processInfo.environment["ANDROID_HOME"]
            ?? ProcessInfo.processInfo.environment["ANDROID_SDK_ROOT"]

        var emulatorCandidates: [String] = []
        if let sdk = envAndroidHome {
            emulatorCandidates.append("\(sdk)/emulator/emulator")
        }
        emulatorCandidates.append("\(home)/Library/Android/sdk/emulator/emulator")
        emulatorCandidates.append("/opt/homebrew/share/android-commandlinetools/emulator/emulator")

        for bin in emulatorCandidates where FileManager.default.isExecutableFile(atPath: bin) {
            let out = runCommand(bin, arguments: ["-list-avds"])
            let names = out
                .components(separatedBy: .newlines)
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty && !$0.hasPrefix("INFO") && !$0.hasPrefix("WARNING") && !isProtectedQADevice($0) }
            if !names.isEmpty {
                return names.map { AndroidAVD(name: $0, path: "\(home)/.android/avd/\($0).avd") }
            }
        }

        // Fallback: check ~/.android/avd/*.ini
        let avdDir = "\(home)/.android/avd"
        if let entries = try? FileManager.default.contentsOfDirectory(atPath: avdDir) {
            let avds = entries
                .filter { $0.hasSuffix(".ini") }
                .map { String($0.dropLast(4)) }
                .filter { !isProtectedQADevice($0) }
                .sorted()
            return avds.map { AndroidAVD(name: $0, path: "\(avdDir)/\($0).avd") }
        }

        return []
    }

    nonisolated private static func runCommand(_ executable: String, arguments: [String]) -> String {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: executable)
        proc.arguments = arguments
        let outPipe = Pipe()
        proc.standardOutput = outPipe
        proc.standardError = Pipe()
        do {
            try proc.run()
            let data = outPipe.fileHandleForReading.readDataToEndOfFile()
            proc.waitUntilExit()
            return String(data: data, encoding: .utf8) ?? ""
        } catch {
            return ""
        }
    }
}
