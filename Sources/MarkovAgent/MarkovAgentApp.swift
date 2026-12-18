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

private struct MarkovAppCommands: Commands {
    @Bindable var supervisor: EngineSupervisor
    @Environment(\.openWindow) private var openWindow

    private var lang: AppLanguage { supervisor.language }

    var body: some Commands {
        CommandGroup(after: .appSettings) {
            Button(L10n.tr(lang, ru: "Параметры Марков Агент…", en: "Markov Agent Settings…")) {
                openWindow(id: "main")
                NSApp.activate(ignoringOtherApps: true)
                supervisor.showSettingsSheet = true
            }
            .keyboardShortcut(",", modifiers: .command)

            Menu(L10n.tr(lang, ru: "Язык интерфейса", en: "Interface Language")) {
                ForEach(AppLanguage.allCases) { option in
                    Button {
                        supervisor.language = option
                    } label: {
                        HStack {
                            Text(option.displayTitle)
                            if supervisor.language == option {
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                }
            }
        }

        CommandGroup(after: .windowList) {
            Button(L10n.tr(lang, ru: "Открыть Марков Агент", en: "Open Markov Agent")) {
                openWindow(id: "main")
                NSApp.activate(ignoringOtherApps: true)
            }
            .keyboardShortcut("0", modifiers: .command)
        }

        CommandMenu(L10n.tr(lang, ru: "Узлы", en: "Nodes")) {
            Button(
                supervisor.isEngineRunning
                    ? L10n.tr(lang, ru: "Остановить агент", en: "Stop Agent")
                    : L10n.tr(lang, ru: "Запустить агент", en: "Start Agent")
            ) {
                supervisor.toggleEngine()
            }
            .keyboardShortcut("r", modifiers: .command)

            Divider()

            Button(ControlTab.connection.title(lang)) {
                openWindow(id: "main")
                supervisor.selectedTab = .connection
            }
            .keyboardShortcut("1", modifiers: .command)

            Button(ControlTab.models.title(lang)) {
                openWindow(id: "main")
                supervisor.selectedTab = .models
            }
            .keyboardShortcut("2", modifiers: .command)

            Button(ControlTab.devices.title(lang)) {
                openWindow(id: "main")
                supervisor.selectedTab = .devices
            }
            .keyboardShortcut("3", modifiers: .command)

            Button(ControlTab.console.title(lang)) {
                openWindow(id: "main")
                supervisor.selectedTab = .console
            }
            .keyboardShortcut("4", modifiers: .command)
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
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 960, height: 656)
        .windowResizability(.contentMinSize)
        .commands {
            MarkovAppCommands(supervisor: supervisor)
        }

        MenuBarExtra {
            MenuBarPopoverView(supervisor: supervisor)
        } label: {
            HStack(spacing: 4) {
                Image(systemName: supervisor.activeRunId != nil
                      ? "bolt.horizontal.circle.fill"
                      : (supervisor.isEngineRunning ? "waveform.circle.fill" : "m.circle.fill"))
            }
            .accessibilityLabel(
                L10n.tr(
                    supervisor.language,
                    ru: "Марков Агент в строке меню",
                    en: "Markov Agent in menu bar"
                )
            )
        }
        .menuBarExtraStyle(.window)
    }
}

// MARK: - 1:1 Live Visual Parity Snapshot Renderer (`--render-snapshots <dir>`)

@MainActor
private enum UISnapshotDumper {
    static func dumpAll(to outDir: String) {
        let fm = FileManager.default
        try? fm.createDirectory(atPath: outDir, withIntermediateDirectories: true)

        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)

        let sup = EngineSupervisor()
        sup.language = .ru
        sup.workspaceName = "Альфа-Мобайл QA"
        sup.runnerName = "MacBook Pro Павла"
        sup.selectedPreset = .vercelCloud
        sup.serverURL = "https://testing-agent-backend.vercel.app"
        sup.deviceDiscovery.iosSimulators = DeviceDiscovery.fetchSimulatorsSync().devices
        sup.deviceDiscovery.filteredProtectedCount = DeviceDiscovery.fetchSimulatorsSync().protectedCount

        func renderWindow<V: View>(_ view: V, size: NSSize, appearanceName: NSAppearance.Name, filename: String) {
            let appearance = NSAppearance(named: appearanceName)
            let isDark = (appearanceName == .darkAqua)

            // Provide a realistic macOS Tahoe wallpaper backdrop strictly behind the transparent window during snapshot verification
            let composite = ZStack {
                ZStack {
                    (isDark
                        ? Color(red: 0.05, green: 0.06, blue: 0.09)
                        : Color(red: 0.90, green: 0.94, blue: 0.99))
                    Circle()
                        .fill(Color.blue.opacity(isDark ? 0.55 : 0.42))
                        .frame(width: 460, height: 460)
                        .blur(radius: 85)
                        .offset(x: -260, y: -80)
                    Circle()
                        .fill(Color.purple.opacity(isDark ? 0.50 : 0.36))
                        .frame(width: 480, height: 460)
                        .blur(radius: 90)
                        .offset(x: 240, y: -90)
                    Circle()
                        .fill(Color(red: 0.93, green: 0.20, blue: 0.14).opacity(isDark ? 0.38 : 0.30))
                        .frame(width: 480, height: 360)
                        .blur(radius: 95)
                        .offset(x: -40, y: 180)
                }

                view
                    .environment(\.colorScheme, isDark ? .dark : .light)
            }

            let hosting = NSHostingView(rootView: composite)
            hosting.appearance = appearance
            hosting.frame = NSRect(origin: .zero, size: size)

            let win = NSWindow(
                contentRect: NSRect(origin: .zero, size: size),
                styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                backing: .buffered,
                defer: false
            )
            win.appearance = appearance
            win.titleVisibility = .hidden
            win.titlebarAppearsTransparent = true
            win.isOpaque = false
            win.backgroundColor = .clear
            win.contentView = hosting
            hosting.layoutSubtreeIfNeeded()

            if let rep = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) {
                hosting.cacheDisplay(in: hosting.bounds, to: rep)
                if let png = rep.representation(using: .png, properties: [:]) {
                    let path = (outDir as NSString).appendingPathComponent(filename)
                    try? png.write(to: URL(fileURLWithPath: path))
                }
            }
            win.close()
        }

        // 1. Screen 01: Paired Connection (Dark)
        let savedToken = sup.runnerToken
        sup.runnerToken = savedToken.isEmpty ? "mkv_live_demo9f41e1bb8a4c" : savedToken
        sup.isEngineRunning = true
        sup.lifecycleState = .online
        sup.latencyMs = 14
        sup.selectedTab = .connection
        renderWindow(ControlCenterView(supervisor: sup), size: NSSize(width: 960, height: 656), appearanceName: .darkAqua, filename: "swiftui_01_connection_dark.png")

        // 2. Screen 02: First-Run Unpaired (Light)
        sup.runnerToken = ""
        sup.isEngineRunning = false
        sup.lifecycleState = .offline
        sup.selectedTab = .connection
        renderWindow(ControlCenterView(supervisor: sup), size: NSSize(width: 960, height: 656), appearanceName: .aqua, filename: "swiftui_02_onboarding_light.png")

        // 3. Screen 03: Mode & Models 96GB Full AI (Dark)
        sup.runnerToken = savedToken.isEmpty ? "mkv_live_demo9f41e1bb8a4c" : savedToken
        sup.isEngineRunning = true
        sup.lifecycleState = .online
        sup.selectedProfile = .fullAI
        sup.selectedTab = .models
        renderWindow(ControlCenterView(supervisor: sup), size: NSSize(width: 960, height: 656), appearanceName: .darkAqua, filename: "swiftui_03_models_dark.png")

        // 4. Screen 05: Simulators (Dark)
        sup.selectedTab = .devices
        renderWindow(ControlCenterView(supervisor: sup), size: NSSize(width: 960, height: 656), appearanceName: .darkAqua, filename: "swiftui_05_simulators_dark.png")

        // 5. Screen 06: Event Console (Dark)
        sup.appendLog(source: .mirror, level: .success, message: "ScreenCaptureKit: окно iPhone 18 Pro · 60 кадров/с · задержка 14 мс")
        sup.appendLog(source: .agent, level: .info, message: "Gemma 4 E4B · шаг 14/30: переход «Платежи» → «Между счетами» (418 мс)")
        sup.appendLog(source: .llama, level: .info, message: "OmniParser v2 + Ministral 3 8B · цель «Между счетами» [186, 412] (282 мс)")
        sup.selectedTab = .console
        renderWindow(ControlCenterView(supervisor: sup), size: NSSize(width: 960, height: 656), appearanceName: .darkAqua, filename: "swiftui_06_console_dark.png")

        // 6. Screen 07/08: MenuBarExtra Popover (Dark & Light)
        renderWindow(MenuBarPopoverView(supervisor: sup).clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous)).padding(16), size: NSSize(width: 416, height: 500), appearanceName: .darkAqua, filename: "swiftui_07_popover_dark.png")
        renderWindow(MenuBarPopoverView(supervisor: sup).clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous)).padding(16), size: NSSize(width: 416, height: 500), appearanceName: .aqua, filename: "swiftui_08_popover_light.png")

        // Restore Keychain token untouched
        sup.runnerToken = savedToken
    }
}

@main
enum MarkovAgentEntryPoint {
    static func main() {
        let args = CommandLine.arguments
        if args.contains("--version") {
            print("MarkovAgent \(EngineSupervisor.appVersion) (macOS arm64 Liquid Glass)")
            return
        }
        if let idx = args.firstIndex(of: "--render-snapshots"), idx + 1 < args.count {
            let outDir = args[idx + 1]
            MainActor.assumeIsolated {
                UISnapshotDumper.dumpAll(to: outDir)
            }
            print("RENDERED_SNAPSHOTS_OK: \(outDir)")
            return
        }
        if args.contains("--smoke-test") {
            let hw = HardwareInspector.captureSnapshot()
            let sims = DeviceDiscovery.fetchSimulatorsSync()
            let avds = DeviceDiscovery.fetchAndroidAVDsSync()
            let explorerEnv = EngineSupervisor.resolveExplorerEnvironment()
            let report: [String: Any] = [
                "app": "MarkovAgent",
                "version": EngineSupervisor.appVersion,
                "os": hw.osVersionString,
                "chip": hw.chipName,
                "cpu_cores": hw.cpuCores,
                "ram_gb": hw.totalMemoryGB,
                "used_ram_gb": hw.usedMemoryGB,
                "free_disk_gb": hw.freeDiskSpaceGB,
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
