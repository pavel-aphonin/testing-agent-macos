import SwiftUI
import AppKit

@MainActor
public final class AppRuntimeHolder {
    public static let shared = AppRuntimeHolder()
    public let supervisor = EngineSupervisor()
    private init() {}
}

public final class MarkovAppDelegate: NSObject, NSApplicationDelegate {
    public func applicationWillFinishLaunching(_ notification: Notification) {
        NSAppleEventManager.shared().setEventHandler(
            self,
            andSelector: #selector(handleGetURLEvent(_:withReplyEvent:)),
            forEventClass: AEEventClass(kInternetEventClass),
            andEventID: AEEventID(kAEGetURL)
        )
    }

    public func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func handleGetURLEvent(_ event: NSAppleEventDescriptor, withReplyEvent replyEvent: NSAppleEventDescriptor) {
        guard let urlString = event.paramDescriptor(forKeyword: AEKeyword(keyDirectObject))?.stringValue,
              let url = URL(string: urlString) else {
            return
        }
        Task { @MainActor in
            AppRuntimeHolder.shared.supervisor.handleDeepLink(url)
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    public func applicationWillTerminate(_ notification: Notification) {
        MainActor.assumeIsolated {
            AppRuntimeHolder.shared.supervisor.terminateAllSynchronously()
        }
    }
}

public struct MarkovAgentSwiftUIApp: App {
    @NSApplicationDelegateAdaptor(MarkovAppDelegate.self) private var appDelegate
    @State private var supervisor = AppRuntimeHolder.shared.supervisor

    public init() {}

    public var body: some Scene {
        Window("Марков Агент", id: "main") {
            ControlCenterView(supervisor: supervisor)
        }
        .defaultSize(width: 880, height: 640)
        .windowResizability(.contentMinSize)

        MenuBarExtra {
            MenuBarPopoverView(supervisor: supervisor)
        } label: {
            HStack(spacing: 4) {
                Image(systemName: supervisor.activeRunId != nil
                      ? "bolt.horizontal.circle.fill"
                      : (supervisor.isEngineRunning ? "waveform.circle.fill" : "m.circle.fill"))
            }
        }
        .menuBarExtraStyle(.window)
    }
}

@main
enum MarkovAgentEntryPoint {
    static func main() {
        let args = CommandLine.arguments
        if args.contains("--version") {
            print("MarkovAgent 0.16.1 (macOS arm64 Liquid Glass)")
            return
        }
        if args.contains("--smoke-test") {
            let hw = HardwareInspector.captureSnapshot()
            let sims = DeviceDiscovery.fetchSimulatorsSync()
            let avds = DeviceDiscovery.fetchAndroidAVDsSync()
            let explorerEnv = EngineSupervisor.resolveExplorerEnvironment()
            let report: [String: Any] = [
                "app": "MarkovAgent",
                "version": "0.16.1",
                "os": hw.osVersionString,
                "chip": hw.chipName,
                "cpu_cores": hw.cpuCores,
                "ram_gb": hw.totalMemoryGB,
                "used_ram_gb": hw.usedMemoryGB,
                "memory_pressure": hw.memoryPressure.rawValue,
                "recommended_profile": hw.recommendedProfile.rawValue,
                "xcode_available": hw.xcodeAvailable,
                "llama_server_installed": hw.llamaServerPath != nil,
                "llama_server_listening_8080": hw.llamaServerListening,
                "sim_mirror_installed": hw.simMirrorPath != nil,
                "ios_simulators_available": sims.devices.count,
                "protected_qa_filtered": sims.protectedCount,
                "android_avds_available": avds.count,
                "python_resolved": explorerEnv.pythonBin,
                "explorer_dir_resolved": explorerEnv.explorerDir ?? "none",
                "status": "ok"
            ]
            if let data = try? JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys]),
               let jsonStr = String(data: data, encoding: .utf8) {
                print(jsonStr)
            } else {
                print("{\"status\":\"ok\"}")
            }
            return
        }

        MarkovAgentSwiftUIApp.main()
    }
}
