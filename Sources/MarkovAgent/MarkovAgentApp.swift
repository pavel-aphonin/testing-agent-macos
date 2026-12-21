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

    public func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        let sup = AppRuntimeHolder.shared.supervisor
        if sup.activeRunId != nil {
            let alert = NSAlert()
            alert.messageText = L10n.tr(sup.language, ru: "Завершить Марков Агент?", en: "Quit Markov Agent?")
            alert.informativeText = L10n.tr(
                sup.language,
                ru: "Активный прогон будет отменён. Трансляция и приём новых задач прекратятся.",
                en: "The active test run will be cancelled. Streaming and task intake will stop."
            )
            alert.alertStyle = .warning
            alert.addButton(withTitle: L10n.tr(sup.language, ru: "Завершить агент", en: "Quit Agent"))
            alert.addButton(withTitle: L10n.tr(sup.language, ru: "Отмена", en: "Cancel"))
            let resp = alert.runModal()
            return resp == .alertFirstButtonReturn ? .terminateNow : .terminateCancel
        }
        return .terminateNow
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
            Button(L10n.tr(lang, ru: "Параметры…", en: "Settings…")) {
                openWindow(id: "main")
                NSApp.activate(ignoringOtherApps: true)
                supervisor.showInlineSettings = true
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
                supervisor.showInlineSettings = false
                supervisor.selectedTab = .connection
            }
            .keyboardShortcut("1", modifiers: .command)

            Button(ControlTab.models.title(lang)) {
                openWindow(id: "main")
                supervisor.showInlineSettings = false
                supervisor.selectedTab = .models
            }
            .keyboardShortcut("2", modifiers: .command)

            Button(ControlTab.devices.title(lang)) {
                openWindow(id: "main")
                supervisor.showInlineSettings = false
                supervisor.selectedTab = .devices
            }
            .keyboardShortcut("3", modifiers: .command)

            Button(ControlTab.console.title(lang)) {
                openWindow(id: "main")
                supervisor.showInlineSettings = false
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
            HStack(spacing: 2) {
                Image(nsImage: FocusMark.menu)
                    .renderingMode(.template)
                if supervisor.activeRunId != nil {
                    Image(systemName: "bolt.fill")
                }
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
        let savedToken = sup.runnerToken
        let savedWorkspace = sup.workspaceName
        let savedRunner = sup.runnerName
        let savedPreset = sup.selectedPreset
        let savedURL = sup.serverURL
        let savedAppearance = sup.appearanceMode

        sup.language = .ru
        sup.appearanceMode = .system
        sup.workspaceName = "Марков QA"
        sup.runnerName = "MacBook Pro Павла"
        sup.selectedPreset = .vercelCloud
        sup.serverURL = "https://api.markovagent.app"
        sup.deviceDiscovery.iosSimulators = DeviceDiscovery.fetchSimulatorsSync().devices
        sup.deviceDiscovery.filteredProtectedCount = DeviceDiscovery.fetchSimulatorsSync().protectedCount

        func renderWindow<V: View>(_ view: V, size: NSSize, appearanceName: NSAppearance.Name, filename: String) {
            let appearance = NSAppearance(named: appearanceName)
            let isDark = (appearanceName == .darkAqua)

            // 1:1 Figma `Markov / Desktop` Aurora Wallpaper (`#DCE9FA` Light / `#0C1222` Dark)
            let composite = ZStack {
                ZStack {
                    (isDark
                        ? Color(red: 0x0C / 255.0, green: 0x12 / 255.0, blue: 0x22 / 255.0)
                        : Color(red: 0xDC / 255.0, green: 0xE9 / 255.0, blue: 0xFA / 255.0))
                    Circle()
                        .fill(Color(red: 0.22, green: 0.65, blue: 0.98).opacity(isDark ? 0.45 : 0.48))
                        .frame(width: 480, height: 480)
                        .blur(radius: 90)
                        .offset(x: -260, y: -70)
                    Circle()
                        .fill(Color(red: 0.52, green: 0.48, blue: 0.97).opacity(isDark ? 0.42 : 0.40))
                        .frame(width: 480, height: 460)
                        .blur(radius: 95)
                        .offset(x: 240, y: -80)
                    Circle()
                        .fill(Color(red: 0.96, green: 0.40, blue: 0.50).opacity(isDark ? 0.32 : 0.28))
                        .frame(width: 480, height: 360)
                        .blur(radius: 95)
                        .offset(x: -20, y: 180)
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

        // 1. 1.01 First-Run Unpaired (Light & Dark)
        sup.runnerToken = ""
        sup.isEngineRunning = false
        sup.acceptingTasks = false
        sup.showInlineSettings = false
        sup.selectedTab = .connection
        renderWindow(ControlCenterView(supervisor: sup), size: NSSize(width: 960, height: 656), appearanceName: .aqua, filename: "v0169_1_01_onboarding_light.png")
        renderWindow(ControlCenterView(supervisor: sup), size: NSSize(width: 960, height: 656), appearanceName: .darkAqua, filename: "v0169_1_01_onboarding_dark.png")

        // 2. 2.01 Paired Connection (Light & Dark) + 2.04 Offline + 2.08 Stopped
        sup.runnerToken = savedToken.isEmpty ? "mkv_live_demo9f41e1bb8a4c" : savedToken
        sup.isEngineRunning = true
        sup.acceptingTasks = true
        sup.isAgentServiceStopped = false
        sup.hasNetworkError = false
        sup.lifecycleState = .online
        sup.latencyMs = 14
        sup.liveMirrorEnabled = false
        sup.selectedTab = .connection
        renderWindow(ControlCenterView(supervisor: sup), size: NSSize(width: 960, height: 656), appearanceName: .aqua, filename: "v0169_2_01_connection_light.png")
        renderWindow(ControlCenterView(supervisor: sup), size: NSSize(width: 960, height: 656), appearanceName: .darkAqua, filename: "v0169_2_01_connection_dark.png")

        sup.hasNetworkError = true
        renderWindow(ControlCenterView(supervisor: sup), size: NSSize(width: 960, height: 656), appearanceName: .aqua, filename: "v0169_2_04_offline_light.png")
        sup.hasNetworkError = false

        // 3. 3.01 Mode & Models (Light & Dark)
        sup.selectedProfile = .fullAI
        sup.selectedTab = .models
        renderWindow(ControlCenterView(supervisor: sup), size: NSSize(width: 960, height: 656), appearanceName: .aqua, filename: "v0169_3_01_models_light.png")
        renderWindow(ControlCenterView(supervisor: sup), size: NSSize(width: 960, height: 656), appearanceName: .darkAqua, filename: "v0169_3_01_models_dark.png")

        // 4. 4.01 Simulators (Light & Dark)
        sup.selectedTab = .devices
        renderWindow(ControlCenterView(supervisor: sup), size: NSSize(width: 960, height: 656), appearanceName: .aqua, filename: "v0169_4_01_simulators_light.png")
        renderWindow(ControlCenterView(supervisor: sup), size: NSSize(width: 960, height: 656), appearanceName: .darkAqua, filename: "v0169_4_01_simulators_dark.png")

        // 5. 5.01 Event Log (Light & Dark)
        sup.clearLogs()
        sup.appendLog(source: .agent, level: .info, message: "Начат тест «Перевод 1 000 ₽»")
        sup.appendLog(source: .mirror, level: .info, message: "Подключено окно iPhone 18 Pro · 58 кадров/с")
        sup.appendLog(source: .llama, level: .info, message: "Gemma 4 · шаг 14 · переход к платежам")
        sup.appendLog(source: .agent, level: .warning, message: "Высокая задержка ответа · 1 220 мс")
        sup.appendLog(source: .mirror, level: .error, message: "Не получен кадр · повтор через 2 с")
        sup.appendLog(source: .mirror, level: .info, message: "Видеопоток восстановлен · 16 мс")
        sup.appendLog(source: .llama, level: .info, message: "Шаг 15 · ввод суммы 1 000 ₽ · 450 мс")
        sup.appendLog(source: .agent, level: .info, message: "Шаг 15 · проверка суммы завершена")
        sup.selectedTab = .console
        renderWindow(ControlCenterView(supervisor: sup), size: NSSize(width: 960, height: 656), appearanceName: .aqua, filename: "v0169_5_01_eventlog_light.png")
        renderWindow(ControlCenterView(supervisor: sup), size: NSSize(width: 960, height: 656), appearanceName: .darkAqua, filename: "v0169_5_01_eventlog_dark.png")

        // 6. 6.01, 6.07, 6.20, 6.23 (MenuBar Popover + Floating Broadcast HUD + Active Run in Window in Light & Dark)
        renderWindow(
            MenuBarPopoverView(supervisor: sup)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(MarkovPalette.edge, lineWidth: 1))
                .padding(16),
            size: NSSize(width: 416, height: 536),
            appearanceName: .aqua,
            filename: "v0169_6_01_popover_idle_light.png"
        )
        renderWindow(
            MenuBarPopoverView(supervisor: sup)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(MarkovPalette.edge, lineWidth: 1))
                .padding(16),
            size: NSSize(width: 416, height: 536),
            appearanceName: .darkAqua,
            filename: "v0169_6_01_popover_idle_dark.png"
        )

        sup.activeRunId = "run_demo_15"
        sup.activeRunGoal = "Перевод 1 000 ₽ между счетами"
        sup.activeSimulator = "iPhone 18 Pro"
        sup.activeStepActionSummary = "Gemma 4 · сумма проверена"
        sup.currentStep = 15
        sup.totalEstimatedSteps = 30
        sup.screensFound = 8
        sup.liveMirrorEnabled = true
        renderWindow(
            MenuBarPopoverView(supervisor: sup)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(MarkovPalette.edge, lineWidth: 1))
                .padding(16),
            size: NSSize(width: 416, height: 548),
            appearanceName: .darkAqua,
            filename: "v0169_6_07_popover_run_dark.png"
        )

        // 6.23 Active Run in Main Window
        sup.selectedTab = .connection
        renderWindow(ControlCenterView(supervisor: sup), size: NSSize(width: 960, height: 656), appearanceName: .aqua, filename: "v0169_6_23_run_window_light.png")
        renderWindow(ControlCenterView(supervisor: sup), size: NSSize(width: 960, height: 656), appearanceName: .darkAqua, filename: "v0169_6_23_run_window_dark.png")

        // 6.20 Floating Broadcast Pill
        renderWindow(
            BroadcastFloatingPillView(supervisor: sup).padding(12),
            size: NSSize(width: 306, height: 142),
            appearanceName: .darkAqua,
            filename: "v0169_6_20_broadcast_hud_dark.png"
        )
        sup.activeRunId = nil

        // 7. 7.01 Inline Settings (Light & Dark)
        sup.showInlineSettings = true
        renderWindow(ControlCenterView(supervisor: sup), size: NSSize(width: 960, height: 656), appearanceName: .aqua, filename: "v0169_7_01_settings_light.png")
        renderWindow(ControlCenterView(supervisor: sup), size: NSSize(width: 960, height: 656), appearanceName: .darkAqua, filename: "v0169_7_01_settings_dark.png")

        // Restore persisted user defaults untouched
        sup.runnerToken = savedToken
        sup.workspaceName = savedWorkspace
        sup.runnerName = savedRunner
        sup.selectedPreset = savedPreset
        sup.serverURL = savedURL
        sup.appearanceMode = savedAppearance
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
                "mac_model": hw.macModelName,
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
