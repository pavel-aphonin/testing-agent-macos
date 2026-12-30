import Foundation
import AppKit
import ServiceManagement
import UniformTypeIdentifiers

public enum ServerPreset: String, CaseIterable, Identifiable, Sendable {
    case vercelCloud = "vercel"
    case localBench = "local"
    case customEnterprise = "custom"

    public var id: String { rawValue }

    public var defaultURL: String? {
        switch self {
        case .vercelCloud: return "https://api.markovagent.app"
        case .localBench: return "http://127.0.0.1:8000"
        case .customEnterprise: return nil
        }
    }

    public func title(_ lang: AppLanguage) -> String {
        switch (self, lang) {
        case (.vercelCloud, .ru): return "Облако"
        case (.vercelCloud, .en): return "Cloud"
        case (.localBench, .ru): return "Локальный"
        case (.localBench, .en): return "Local"
        case (.customEnterprise, .ru): return "Корпоративный"
        case (.customEnterprise, .en): return "Enterprise"
        }
    }

    public var subtitle: String {
        switch self {
        case .vercelCloud: return "api.markovagent.app"
        case .localBench: return "127.0.0.1:8000"
        case .customEnterprise: return "Private Cloud / On-Prem"
        }
    }
}

public enum EngineLifecycleState: String, Sendable {
    case offline
    case starting
    case online
    case busyOnRun

    public func pillLabel(_ lang: AppLanguage) -> String {
        switch (self, lang) {
        case (.offline, .ru): return "Не в сети"
        case (.offline, .en): return "Offline"
        case (.starting, .ru): return "Запуск…"
        case (.starting, .en): return "Starting…"
        case (.online, .ru): return "В сети"
        case (.online, .en): return "Online"
        case (.busyOnRun, .ru): return "Выполняется прогон"
        case (.busyOnRun, .en): return "Running Test"
        }
    }
}

public struct ConsoleLogEntry: Identifiable, Sendable {
    public enum Source: String, Sendable {
        case system = "SYS"
        case agent = "AGENT"
        case llama = "LLM"
        case mirror = "MIRROR"

        public func localizedTitle(_ lang: AppLanguage) -> String {
            switch (self, lang) {
            case (.system, .ru): return "Система"
            case (.system, .en): return "System"
            case (.agent, .ru): return "Агент"
            case (.agent, .en): return "Agent"
            case (.llama, .ru): return "Модели"
            case (.llama, .en): return "Models"
            case (.mirror, .ru): return "Трансляция"
            case (.mirror, .en): return "Stream"
            }
        }
    }

    public enum Level: String, Sendable {
        case info
        case success
        case warning
        case error
    }

    public let id = UUID()
    public let timestamp: Date
    public let source: Source
    public let level: Level
    public let message: String
    public let rawJSON: String?
}

public struct LastRunSummary: Sendable {
    public enum Outcome: String, Sendable {
        case passed
        case failed
        case cancelled
    }

    public let outcome: Outcome
    public let goal: String
    public let completedSteps: Int
    public let totalSteps: Int
}

@MainActor
@Observable
public final class EngineSupervisor {
    public static let appVersion = "0.17.2"

    private static let serverURLKey = "markov.serverURL"
    private static let presetKey = "markov.serverPreset"
    private static let workspaceKey = "markov.workspaceName"
    private static let runnerNameKey = "markov.runnerName"
    private static let profileKey = "markov.selectedProfile"
    private static let languageKey = "markov.language"
    private static let appearanceKey = "markov.appearanceMode"
    private static let launchAtLoginKey = "markov.launchAtLogin"
    private static let liveMirrorKey = "markov.liveMirrorEnabled"
    private static let acceptingTasksKey = "markov.acceptingTasks"

    public var language: AppLanguage {
        didSet { UserDefaults.standard.set(language.rawValue, forKey: Self.languageKey) }
    }

    public var appearanceMode: AppAppearanceMode = .system {
        didSet {
            UserDefaults.standard.set(appearanceMode.rawValue, forKey: Self.appearanceKey)
            applySystemAppearance()
        }
    }

    public var selectedTab: ControlTab = .connection
    public var showInlineSettings: Bool = false
    public var showSettingsSheet: Bool {
        get { showInlineSettings }
        set { showInlineSettings = newValue }
    }

    // Accessibility preview toggles (`7.01–7.07 Параметры · Универсальный доступ`)
    public var previewReduceTransparency: Bool = false
    public var previewIncreaseContrast: Bool = false
    public var previewReduceMotion: Bool = false
    public var previewShowBorders: Bool = false

    // Transient inline toast feedback (`Ключ скопирован`, `Адрес скопирован`, `ID скопирован`)
    public var transientFeedbackMessage: String? = nil

    // Floating stream indicator visibility (`4.18` / `6.07` / `6.20`)
    public var isBroadcastIndicatorHidden: Bool = false
    public var activeBroadcastDeviceName: String? = nil

    // Edge states (`2.04 Нет сети`, `2.08 Агент остановлен`, `6.13–6.16 Итог прогона`)
    public var hasNetworkError: Bool = false
    public var isAgentServiceStopped: Bool = false
    public var activeStepActionSummary: String? = nil
    public var lastRunSummary: LastRunSummary? = nil

    public var isBroadcastStreamingActive: Bool {
        liveMirrorEnabled && (activeBroadcastDeviceName != nil || simMirrorManagedActive || (activeRunId != nil && deviceDiscovery.screenCaptureGranted))
    }

    public func startBroadcastStream(deviceName: String) {
        activeBroadcastDeviceName = deviceName
        isBroadcastIndicatorHidden = false
        liveMirrorEnabled = true
        BroadcastHUDController.shared.syncVisibility(supervisor: self)
    }

    public func stopBroadcastStream() {
        activeBroadcastDeviceName = nil
        isBroadcastIndicatorHidden = false
        if activeRunId == nil {
            liveMirrorEnabled = false
        }
        stopSimMirror()
        BroadcastHUDController.shared.syncVisibility(supervisor: self)
    }

    public var localDemoOnly: Bool = UserDefaults.standard.bool(forKey: "markov.localDemoOnly") {
        didSet { UserDefaults.standard.set(localDemoOnly, forKey: "markov.localDemoOnly") }
    }

    public var acceptingTasks: Bool = true {
        didSet {
            UserDefaults.standard.set(acceptingTasks, forKey: Self.acceptingTasksKey)
            if acceptingTasks {
                isAgentServiceStopped = false
                if isPaired && !isEngineRunning {
                    Task { await startEngine() }
                }
            } else {
                if isEngineRunning && activeRunId == nil {
                    stopEngine()
                }
            }
        }
    }

    public var serverURL: String {
        didSet { UserDefaults.standard.set(serverURL, forKey: Self.serverURLKey) }
    }

    public var selectedPreset: ServerPreset {
        didSet { UserDefaults.standard.set(selectedPreset.rawValue, forKey: Self.presetKey) }
    }

    public var workspaceName: String {
        didSet { UserDefaults.standard.set(workspaceName, forKey: Self.workspaceKey) }
    }

    public var runnerName: String {
        didSet { UserDefaults.standard.set(runnerName, forKey: Self.runnerNameKey) }
    }

    public var runnerToken: String = ""

    public var selectedProfile: AgentProfile {
        didSet { UserDefaults.standard.set(selectedProfile.rawValue, forKey: Self.profileKey) }
    }

    public var launchAtLoginEnabled: Bool
    public var launchAtLoginStatusNote: String?

    public var liveMirrorEnabled: Bool {
        didSet {
            UserDefaults.standard.set(liveMirrorEnabled, forKey: Self.liveMirrorKey)
            if !liveMirrorEnabled && simMirrorManagedActive {
                stopSimMirror()
            }
        }
    }

    public var hardware: HardwareSnapshot
    public let modelManager: ModelPackManager
    public let deviceDiscovery: DeviceDiscovery

    // Live runtime state
    public var lifecycleState: EngineLifecycleState = .offline
    public var isEngineRunning: Bool = false
    public var isConnected: Bool = false
    public var isTestingConnection: Bool = false
    public var lastHeartbeat: Date?
    public var latencyMs: Int?
    public var connectionStatusDetail: String?

    // Active run telemetry
    public var activeRunId: String?
    public var currentStep: Int = 0
    public var totalEstimatedSteps: Int = 25
    public var screensFound: Int = 0
    public var activeSimulator: String?
    public var activeRunGoal: String?

    // Process status badges
    public var llamaManagedActive: Bool = false
    public var simMirrorManagedActive: Bool = false
    public var resolvedExplorerPath: String?
    public var resolvedPythonPath: String?

    // Live Console stream (capped at 600 entries)
    public var consoleLogs: [ConsoleLogEntry] = []

    private var agentProcess: Process?
    private var llamaProcess: Process?
    private var perceptionProcess: Process?
    private var simMirrorProcess: Process?
    private var heartbeatTask: Task<Void, Never>?
    private var hardwareRefreshTask: Task<Void, Never>?

    public init() {
        let hw = HardwareInspector.captureSnapshot()
        self.hardware = hw
        self.modelManager = ModelPackManager()
        self.deviceDiscovery = DeviceDiscovery()

        let savedLang = UserDefaults.standard.string(forKey: Self.languageKey)
        self.language = AppLanguage(rawValue: savedLang ?? "RU") ?? .ru

        if let savedApp = UserDefaults.standard.string(forKey: Self.appearanceKey),
           let mode = AppAppearanceMode(rawValue: savedApp) {
            self.appearanceMode = mode
        } else {
            self.appearanceMode = .system
        }

        if UserDefaults.standard.object(forKey: Self.acceptingTasksKey) != nil {
            self.acceptingTasks = UserDefaults.standard.bool(forKey: Self.acceptingTasksKey)
        } else {
            self.acceptingTasks = true
        }

        let initialURL = UserDefaults.standard.string(forKey: Self.serverURLKey)
            ?? "http://127.0.0.1:8000"
        self.serverURL = initialURL

        if let savedPresetRaw = UserDefaults.standard.string(forKey: Self.presetKey),
           let savedPreset = ServerPreset(rawValue: savedPresetRaw) {
            self.selectedPreset = savedPreset
            if savedPreset == .vercelCloud && initialURL.contains("testing-agent-backend.vercel.app") {
                self.serverURL = "https://api.markovagent.app"
            }
        } else if initialURL.contains("markovagent.app") || initialURL.contains("artel-ai.dev") || initialURL.contains("testing-agent-backend.vercel.app") {
            self.selectedPreset = .vercelCloud
        } else if initialURL.contains("127.0.0.1:8000") || initialURL.contains("localhost:8000") {
            self.selectedPreset = .localBench
        } else {
            self.selectedPreset = .customEnterprise
        }

        self.workspaceName = UserDefaults.standard.string(forKey: Self.workspaceKey)
            ?? "Основное пространство"
        self.runnerName = UserDefaults.standard.string(forKey: Self.runnerNameKey)
            ?? Host.current().localizedName ?? "Mac Studio"

        if let savedProfileRaw = UserDefaults.standard.string(forKey: Self.profileKey),
           let savedProfile = AgentProfile(rawValue: savedProfileRaw) {
            self.selectedProfile = savedProfile
        } else {
            self.selectedProfile = hw.recommendedProfile
        }

        let smEnabled = (SMAppService.mainApp.status == .enabled)
        if UserDefaults.standard.object(forKey: Self.launchAtLoginKey) != nil {
            self.launchAtLoginEnabled = smEnabled || UserDefaults.standard.bool(forKey: Self.launchAtLoginKey)
        } else {
            self.launchAtLoginEnabled = smEnabled
        }

        if UserDefaults.standard.object(forKey: Self.liveMirrorKey) != nil {
            self.liveMirrorEnabled = UserDefaults.standard.bool(forKey: Self.liveMirrorKey)
        } else {
            self.liveMirrorEnabled = true
        }

        self.runnerToken = KeychainStore.loadRunnerToken() ?? ""

        let envResolution = Self.resolveExplorerEnvironment()
        self.resolvedExplorerPath = envResolution.explorerDir
        self.resolvedPythonPath = envResolution.pythonBin

        appendLog(
            source: .system,
            level: .info,
            message: "Марков Агент v\(Self.appVersion) готов к работе (\(hw.chipName), \(hw.totalMemoryGB) ГБ ОЗУ, свободно \(String(format: "%.0f", hw.freeDiskSpaceGB)) ГБ SSD)"
        )

        startPeriodicHardwareMonitor()
        applySystemAppearance()
        Task {
            await deviceDiscovery.refreshAll()
        }
    }

    public func applySystemAppearance() {
        switch appearanceMode {
        case .system:
            NSApp?.appearance = nil
        case .light:
            NSApp?.appearance = NSAppearance(named: .aqua)
        case .dark:
            NSApp?.appearance = NSAppearance(named: .darkAqua)
        }
    }

    public var cleanServerHost: String {
        let base = normalizedServerURL
        if let url = URL(string: base), let host = url.host {
            if let port = url.port, port != 80 && port != 443 {
                return "\(host):\(port)"
            }
            return host
        }
        return base
            .replacingOccurrences(of: "https://", with: "")
            .replacingOccurrences(of: "http://", with: "")
    }

    public func flashFeedback(_ text: String) {
        transientFeedbackMessage = text
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_200_000_000)
            if transientFeedbackMessage == text {
                transientFeedbackMessage = nil
            }
        }
    }

    public var isPaired: Bool {
        !runnerToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public var activePreset: ServerPreset {
        selectedPreset
    }

    public var normalizedServerURL: String {
        var trimmed = serverURL.trimmingCharacters(in: .whitespacesAndNewlines)
        while trimmed.hasSuffix("/") {
            trimmed.removeLast()
        }
        if !trimmed.isEmpty && !trimmed.hasPrefix("http://") && !trimmed.hasPrefix("https://") {
            if trimmed.hasPrefix("127.0.0.1") || trimmed.hasPrefix("localhost") {
                trimmed = "http://\(trimmed)"
            } else {
                trimmed = "https://\(trimmed)"
            }
        }
        return trimmed
    }

    public func applyPreset(_ preset: ServerPreset) {
        selectedPreset = preset
        if let url = preset.defaultURL {
            serverURL = url
        }
    }

    public func setLaunchAtLogin(_ enabled: Bool) {
        launchAtLoginEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: Self.launchAtLoginKey)
        do {
            if enabled {
                try SMAppService.mainApp.register()
                launchAtLoginStatusNote = nil
                appendLog(
                    source: .system,
                    level: .success,
                    message: L10n.tr(
                        language,
                        ru: "Автозапуск в строке меню при входе в macOS включён",
                        en: "Launch at login in macOS menu bar enabled"
                    )
                )
            } else {
                try SMAppService.mainApp.unregister()
                launchAtLoginStatusNote = nil
                appendLog(
                    source: .system,
                    level: .info,
                    message: L10n.tr(
                        language,
                        ru: "Автозапуск при входе в macOS отключён",
                        en: "Launch at login disabled"
                    )
                )
            }
        } catch {
            // Ad-hoc signed or unpacked builds may receive Operation not permitted from launchd; keep preference stored gracefully.
            launchAtLoginStatusNote = L10n.tr(
                language,
                ru: "Настройка сохранена (системная регистрация станет активна после переноса в /Applications)",
                en: "Preference saved (system login item activates once moved to /Applications)"
            )
            appendLog(
                source: .system,
                level: .info,
                message: "Настройка автозапуска сохранена (\(error.localizedDescription))"
            )
        }
    }

    public func persistTokenToKeychain() {
        let ok = KeychainStore.saveRunnerToken(runnerToken)
        if ok {
            appendLog(
                source: .system,
                level: .success,
                message: L10n.tr(
                    language,
                    ru: "Ключ доступа сохранён в Связке ключей macOS",
                    en: "Access token saved to macOS Keychain"
                )
            )
        }
    }

    public func unpairNode() {
        if isEngineRunning {
            stopEngine()
        }
        runnerToken = ""
        KeychainStore.deleteRunnerToken()
        isConnected = false
        lastHeartbeat = nil
        latencyMs = nil
        connectionStatusDetail = L10n.tr(
            language,
            ru: "Этот Mac отвязан от рабочего пространства",
            en: "This Mac has been unpaired from the workspace"
        )
        appendLog(
            source: .system,
            level: .info,
            message: L10n.tr(
                language,
                ru: "Этот Mac отвязан, ключ доступа удалён из Связки ключей macOS",
                en: "Mac unpaired and access token removed from macOS Keychain"
            )
        )
    }

    // MARK: - Deep Link Pairing (`markov://connect?server=...&token=...&name=...&workspace=...`)

    public func handleDeepLink(_ url: URL) {
        guard url.scheme?.lowercased() == "markov" else { return }
        let host = url.host?.lowercased() ?? ""
        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        let items = components?.queryItems ?? []

        func param(_ names: [String]) -> String? {
            for n in names {
                if let val = items.first(where: { $0.name.lowercased() == n })?.value,
                   !val.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    return val.trimmingCharacters(in: .whitespacesAndNewlines)
                }
            }
            return nil
        }

        appendLog(source: .system, level: .info, message: "Принята ссылка быстрого подключения: markov://\(host)")

        if let srv = param(["server", "backend", "url", "api"]) {
            self.serverURL = srv
            if srv.contains("markovagent.app") || srv.contains("artel-ai.dev") || srv.contains("testing-agent-backend.vercel.app") {
                self.selectedPreset = .vercelCloud
            } else if srv.contains("127.0.0.1:8000") || srv.contains("localhost:8000") {
                self.selectedPreset = .localBench
            } else {
                self.selectedPreset = .customEnterprise
            }
        }
        if let name = param(["name", "runner", "runner_name"]) {
            self.runnerName = name
        }
        if let ws = param(["workspace", "ws", "org"]) {
            self.workspaceName = ws
        }
        if let profRaw = param(["profile", "tier"]), let prof = AgentProfile(rawValue: profRaw) {
            self.selectedProfile = prof
        }
        if let tok = param(["token", "key", "worker_token"]) {
            self.runnerToken = tok
            KeychainStore.saveRunnerToken(tok)
            appendLog(source: .system, level: .success, message: "Ключ \(Self.maskedToken(tok)) сохранён в Связке ключей macOS")
        }

        self.selectedTab = .connection

        Task {
            let ok = await testHeartbeatConnection()
            if ok || !self.runnerToken.isEmpty {
                await startEngine()
            }
        }
    }

    public static func maskedToken(_ token: String) -> String {
        let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "•••••••••••" }
        let suffix = String(trimmed.suffix(4)).uppercased()
        return "••••••••••• \(suffix)"
    }

    // MARK: - Heartbeat & Latency Check

    @discardableResult
    public func testHeartbeatConnection() async -> Bool {
        let base = normalizedServerURL
        guard !base.isEmpty else {
            connectionStatusDetail = L10n.tr(language, ru: "Укажите адрес сервера", en: "Enter Server URL")
            return false
        }

        if !runnerToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            KeychainStore.saveRunnerToken(runnerToken)
        }

        isTestingConnection = true
        defer { isTestingConnection = false }

        let candidatePaths = [
            "/api/internal/runs/heartbeat",
            "/api/internal/worker/heartbeat"
        ]

        let supportedModes: [String] = (selectedProfile == .coreOnly)
            ? ["deterministic"]
            : ["deterministic", "hybrid", "llm_only"]

        let payload: [String: Any] = [
            "hostname": Host.current().localizedName ?? runnerName,
            "runner_name": runnerName,
            "workspace": workspaceName,
            "profile_mode": selectedProfile.rawValue,
            "profile": selectedProfile.rawValue,
            "platform": "macos-arm64",
            "os_info": hardware.osVersionString,
            "os_version": hardware.osVersionString,
            "chip_name": hardware.chipName,
            "chip": hardware.chipName,
            "ram_gb": hardware.totalMemoryGB,
            "free_disk_gb": hardware.freeDiskSpaceGB,
            "capabilities": [
                "supported_modes": supportedModes,
                "xcode": hardware.xcodeAvailable,
                "llama_server": hardware.llamaServerPath != nil,
                "live_mirror_enabled": liveMirrorEnabled,
                "simulators_count": deviceDiscovery.iosSimulators.count,
                "android_avds_count": deviceDiscovery.androidAVDs.count,
                "bus_mode": "memory"
            ],
            "agent_version": Self.appVersion
        ]
        let bodyData = try? JSONSerialization.data(withJSONObject: payload)

        for path in candidatePaths {
            guard let endpoint = URL(string: "\(base)\(path)") else { continue }
            var req = URLRequest(url: endpoint)
            req.httpMethod = "POST"
            req.timeoutInterval = 6.0
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.setValue("MarkovAgent/\(Self.appVersion)", forHTTPHeaderField: "User-Agent")
            let tok = runnerToken.trimmingCharacters(in: .whitespacesAndNewlines)
            if !tok.isEmpty {
                req.setValue("Bearer \(tok)", forHTTPHeaderField: "Authorization")
                req.setValue(tok, forHTTPHeaderField: "X-Runner-Token")
            }
            req.httpBody = bodyData

            let t0 = ContinuousClock.now
            do {
                let (data, resp) = try await URLSession.shared.data(for: req)
                let elapsed = t0.duration(to: ContinuousClock.now)
                let ms = max(1, Int(elapsed.components.seconds * 1000 + elapsed.components.attoseconds / 1_000_000_000_000_000))

                if let http = resp as? HTTPURLResponse {
                    if (200...299).contains(http.statusCode) {
                        self.latencyMs = ms
                        self.lastHeartbeat = Date()
                        self.isConnected = true
                        self.hasNetworkError = false
                        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                           let wsName = json["workspace_name"] as? String ?? json["workspace"] as? String,
                           !wsName.isEmpty {
                            self.workspaceName = wsName
                        }
                        self.connectionStatusDetail = L10n.tr(
                            language,
                            ru: "Связь установлена · отклик \(ms) мс",
                            en: "Connected · latency \(ms) ms"
                        )
                        return true
                    } else if http.statusCode == 404 && path == "/api/internal/runs/heartbeat" {
                        continue
                    } else if http.statusCode == 401 || http.statusCode == 403 {
                        self.latencyMs = ms
                        self.isConnected = false
                        self.connectionStatusDetail = L10n.tr(
                            language,
                            ru: "Ключ доступа не принят сервером (код \(http.statusCode))",
                            en: "Access token rejected by server (HTTP \(http.statusCode))"
                        )
                        appendLog(source: .system, level: .warning, message: "Сервер отклонил ключ доступа (HTTP \(http.statusCode))")
                        return false
                    }
                }
            } catch {
                if path == candidatePaths.last {
                    self.isConnected = false
                    self.hasNetworkError = true
                    self.connectionStatusDetail = L10n.tr(
                        language,
                        ru: "Сервер недоступен — проверьте адрес или сеть",
                        en: "Server unreachable — check address or network"
                    )
                }
            }
        }

        return false
    }

    // MARK: - Explorer Python Resolution

    nonisolated public static func resolveExplorerEnvironment() -> (pythonBin: String, explorerDir: String?) {
        let env = ProcessInfo.processInfo.environment
        let fm = FileManager.default

        var explorerCandidates: [String] = []
        if let customExplorer = env["MARKOV_EXPLORER_DIR"], !customExplorer.isEmpty {
            explorerCandidates.append(customExplorer)
        }
        if let customPyPath = env["MARKOV_PYTHON_PATH"], !customPyPath.isEmpty {
            var isDir: ObjCBool = false
            if fm.fileExists(atPath: customPyPath, isDirectory: &isDir), isDir.boolValue {
                explorerCandidates.append(customPyPath)
            }
        }
        if let resPath = Bundle.main.resourcePath {
            explorerCandidates.append("\(resPath)/explorer")
        }

        explorerCandidates.append("/Users/pavelafonin/Projects/AI/testing-agent-explorer-integration")
        explorerCandidates.append("/Users/pavelafonin/Projects/AI/testing-agent-explorer")
        let resolvedExplorer = explorerCandidates.first { dir in
            fm.fileExists(atPath: "\(dir)/explorer/__init__.py")
        }

        var pythonCandidates: [String] = []
        if let customPy = env["MARKOV_PYTHON_PATH"], fm.isExecutableFile(atPath: customPy) {
            var isDir: ObjCBool = false
            if fm.fileExists(atPath: customPy, isDirectory: &isDir), !isDir.boolValue {
                pythonCandidates.append(customPy)
            }
        }
        if let exp = resolvedExplorer {
            pythonCandidates.append("\(exp)/.venv/bin/python3")
        }
        pythonCandidates.append("/Users/pavelafonin/Projects/AI/testing-agent-explorer-integration/.venv/bin/python3")
        pythonCandidates.append("/Users/pavelafonin/Projects/AI/testing-agent-explorer/.venv/bin/python3")
        pythonCandidates.append("/opt/homebrew/bin/python3")
        pythonCandidates.append("/usr/bin/python3")

        let resolvedPy = pythonCandidates.first { fm.isExecutableFile(atPath: $0) } ?? "/usr/bin/python3"
        return (resolvedPy, resolvedExplorer)
    }

    // MARK: - Process Supervision (Start / Stop)

    public func toggleEngine() {
        if isEngineRunning {
            stopEngine()
        } else {
            Task { await startEngine() }
        }
    }

    public func stopActiveRun() {
        guard activeRunId != nil else { return }
        let stoppedId = activeRunId ?? ""
        terminateProcess(&agentProcess, name: "Agent Worker")
        terminateProcess(&simMirrorProcess, name: "SimMirror")
        simMirrorManagedActive = false
        activeRunId = nil
        activeRunGoal = nil
        currentStep = 0
        lifecycleState = isEngineRunning ? .online : .offline

        appendLog(
            source: .agent,
            level: .warning,
            message: L10n.tr(
                language,
                ru: "Прогон #\(stoppedId.prefix(8)) остановлен пользователем",
                en: "Run #\(stoppedId.prefix(8)) stopped by user"
            )
        )

        if isEngineRunning {
            spawnMacAgentWorker()
        }
    }

    public func startEngine() async {
        guard !isEngineRunning else { return }
        isEngineRunning = true
        lifecycleState = .starting

        if !runnerToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            KeychainStore.saveRunnerToken(runnerToken)
        }

        hardware = HardwareInspector.captureSnapshot()
        modelManager.scanInstalledModels()

        appendLog(
            source: .system,
            level: .info,
            message: "Запуск Марков Агент в режиме «\(selectedProfile.title(.ru))» → \(normalizedServerURL)"
        )

        if selectedProfile.requiresLLM {
            await ensureLlamaServerIfNeeded()
            if selectedProfile == .fullAI {
                await ensurePerceptionServerIfNeeded()
            }
        } else {
            appendLog(
                source: .system,
                level: .info,
                message: "Режим «Только ядро»: локальная шина в памяти без загрузки нейросетей (< 300 МБ ОЗУ)"
            )
        }

        let hbOK = await testHeartbeatConnection()
        if hbOK {
            lifecycleState = .online
        }

        spawnMacAgentWorker()
        startHeartbeatLoop()

        if lifecycleState == .starting {
            lifecycleState = .online
        }
    }

    private func ensureLlamaServerIfNeeded() async {
        let alreadyListening = await Task.detached {
            HardwareInspector.isTCPPortOpen(port: 8080)
        }.value

        if alreadyListening {
            llamaManagedActive = true
            appendLog(
                source: .llama,
                level: .success,
                message: "Обнаружен активный локальный сервер моделей Metal GPU на 127.0.0.1:8080"
            )
            return
        }

        guard let llamaBin = HardwareInspector.locateLlamaServer() else {
            appendLog(
                source: .llama,
                level: .warning,
                message: "Локальный движок моделей (llama-server) не установлен. Агент продолжит работу в гибридном режиме."
            )
            return
        }

        modelManager.scanInstalledModels()

        if selectedProfile == .fullAI && modelManager.installedRoleModelsCount >= 2 {
            let cacheDir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("ai.markov.agent.macos", isDirectory: true)
            let presetURL = cacheDir.appendingPathComponent("markov-models.ini")
            do {
                let entries = try modelManager.writeModelsPresetINI(to: presetURL)
                let proc = Process()
                proc.executableURL = URL(fileURLWithPath: llamaBin)
                proc.arguments = [
                    "--models-preset", presetURL.path,
                    "--models-max", "8",
                    "--host", "127.0.0.1",
                    "--port", "8080",
                    "-fa", "on",
                    "--cache-reuse", "256"
                ]
                attachAsyncOutputPipes(to: proc, source: .llama)
                try proc.run()
                self.llamaProcess = proc
                self.llamaManagedActive = true
                appendLog(
                    source: .llama,
                    level: .success,
                    message: "Режим «Только AI»: запущен мультимодельный роутер Apple Metal (PID \(proc.processIdentifier), GGUF-моделей: \(entries.count) + 3 перцептивные MPS-модели = 11 моделей / 13 ролей)"
                )
                return
            } catch {
                appendLog(
                    source: .llama,
                    level: .warning,
                    message: "Не удалось создать роутер-пресет markov-models.ini (\(error.localizedDescription)); переключение на одиночную модель."
                )
            }
        }

        guard let modelPair = modelManager.resolveModelForProfile(selectedProfile) else {
            appendLog(
                source: .llama,
                level: .warning,
                message: "Модель для режима «\(selectedProfile.title(.ru))» ещё не загружена. Откройте «Режим и модели» для скачивания или выберите «Только ядро»."
            )
            return
        }

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: llamaBin)
        var args = [
            "-m", modelPair.modelPath,
            "--host", "127.0.0.1",
            "--port", "8080",
            "-c", "32768",
            "-ngl", "99",
            "-fa", "on",
            "--cache-reuse", "256",
            "-ctk", "q8_0",
            "-ctv", "q8_0",
            "--alias", "chat",
            "--jinja"
        ]
        if let mmproj = modelPair.mmprojPath {
            args.append(contentsOf: ["--mmproj", mmproj])
        }
        proc.arguments = args

        attachAsyncOutputPipes(to: proc, source: .llama)

        do {
            try proc.run()
            self.llamaProcess = proc
            self.llamaManagedActive = true
            let modelName = URL(fileURLWithPath: modelPair.modelPath).lastPathComponent
            appendLog(
                source: .llama,
                level: .success,
                message: "Запущен сервер локальных моделей Apple Metal (PID \(proc.processIdentifier)): \(modelName)"
            )
        } catch {
            appendLog(
                source: .llama,
                level: .error,
                message: "Не удалось запустить сервер моделей: \(error.localizedDescription)"
            )
        }
    }

    private func ensurePerceptionServerIfNeeded() async {
        let alreadyListening = await Task.detached {
            HardwareInspector.isTCPPortOpen(port: 8090)
        }.value

        if alreadyListening {
            appendLog(
                source: .llama,
                level: .success,
                message: "Обнаружен активный перцептивный сервер MPS (DeBERTa + SigLIP 2 + OmniParser) на 127.0.0.1:8090"
            )
            return
        }

        let fm = FileManager.default
        let perceptionDirCandidates = [
            "/Users/pavelafonin/Projects/AI/testing-agent-infra/perception",
            ((resolvedExplorerPath ?? "") as NSString).deletingLastPathComponent + "/testing-agent-infra/perception"
        ]
        guard let perceptionDir = perceptionDirCandidates.first(where: {
            fm.fileExists(atPath: "\($0)/service.py") && fm.isExecutableFile(atPath: "\($0)/.venv/bin/uvicorn")
        }) else {
            return
        }

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "\(perceptionDir)/.venv/bin/uvicorn")
        proc.currentDirectoryURL = URL(fileURLWithPath: perceptionDir, isDirectory: true)
        proc.arguments = ["service:app", "--host", "127.0.0.1", "--port", "8090"]
        attachAsyncOutputPipes(to: proc, source: .llama)

        do {
            try proc.run()
            self.perceptionProcess = proc
            appendLog(
                source: .llama,
                level: .success,
                message: "Запущен сервер перцептивных моделей Apple MPS (PID \(proc.processIdentifier): DeBERTa v3, SigLIP 2, OmniParser v2)"
            )
        } catch {
            appendLog(
                source: .llama,
                level: .warning,
                message: "Не удалось запустить перцептивный сервер 127.0.0.1:8090: \(error.localizedDescription)"
            )
        }
    }

    public func ensureSimMirrorRunning() {
        guard liveMirrorEnabled else { return }
        if HardwareInspector.isTCPPortOpen(port: 9999) {
            simMirrorManagedActive = true
            deviceDiscovery.simMirrorActive = true
            return
        }
        guard simMirrorProcess == nil || !(simMirrorProcess?.isRunning ?? false) else { return }
        guard let mirrorBin = HardwareInspector.locateSimMirror() else {
            appendLog(source: .mirror, level: .warning, message: "Модуль видео-трансляции экрана симулятора не найден")
            return
        }

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: mirrorBin)
        proc.arguments = ["--bind", "127.0.0.1", "--port", "9999"]
        attachAsyncOutputPipes(to: proc, source: .mirror)

        do {
            try proc.run()
            self.simMirrorProcess = proc
            self.simMirrorManagedActive = true
            self.deviceDiscovery.simMirrorActive = true
            appendLog(
                source: .mirror,
                level: .success,
                message: "Прямая трансляция симулятора активна (ScreenCaptureKit, PID \(proc.processIdentifier))"
            )
        } catch {
            appendLog(source: .mirror, level: .error, message: "Ошибка запуска видео-трансляции: \(error.localizedDescription)")
        }
    }

    public func stopSimMirror() {
        terminateProcess(&simMirrorProcess, name: "SimMirror")
        simMirrorManagedActive = false
        deviceDiscovery.simMirrorActive = HardwareInspector.isTCPPortOpen(port: 9999)
    }

    private func spawnMacAgentWorker() {
        let resolved = Self.resolveExplorerEnvironment()
        self.resolvedPythonPath = resolved.pythonBin
        self.resolvedExplorerPath = resolved.explorerDir

        guard let explorerDir = resolved.explorerDir else {
            appendLog(
                source: .agent,
                level: .info,
                message: "Локальный исполнитель в режиме ожидания задач облачного сервера"
            )
            return
        }

        let macAgentFile = "\(explorerDir)/explorer/mac_agent.py"
        let workerFile = "\(explorerDir)/explorer/worker.py"
        let fm = FileManager.default

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: resolved.pythonBin)
        let cacheDir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("ai.markov.agent.macos", isDirectory: true)
        try? fm.createDirectory(at: cacheDir, withIntermediateDirectories: true)
        proc.currentDirectoryURL = cacheDir

        let tokenClean = runnerToken.trimmingCharacters(in: .whitespacesAndNewlines)
        if fm.fileExists(atPath: macAgentFile) {
            let args = [
                "-m", "explorer.mac_agent",
                "--backend-url", normalizedServerURL,
                "--profile", selectedProfile.rawValue,
                "--llm-url", "http://127.0.0.1:8080",
                "--json-events"
            ]
            proc.arguments = args
        } else if fm.fileExists(atPath: workerFile) {
            appendLog(
                source: .agent,
                level: .info,
                message: "Запуск совместимого исполнителя тестовых прогонов (локальная шина в памяти)"
            )
            proc.arguments = ["-m", "explorer.worker"]
        } else {
            appendLog(
                source: .agent,
                level: .warning,
                message: "Модуль исполнителя тестов не найден в папке \(explorerDir)"
            )
            return
        }

        var env = ProcessInfo.processInfo.environment
        let existingPyPath = env["PYTHONPATH"] ?? ""
        env["PYTHONPATH"] = existingPyPath.isEmpty ? explorerDir : "\(explorerDir):\(existingPyPath)"
        env["TA_BUS_MODE"] = "memory"
        env["PYTHONUNBUFFERED"] = "1"
        // Writing __pycache__ below Contents/Resources invalidates the app signature.
        env["PYTHONDONTWRITEBYTECODE"] = "1"
        env["BACKEND_URL"] = normalizedServerURL
        env["MARKOV_BACKEND_URL"] = normalizedServerURL
        env["MARKOV_PROFILE"] = selectedProfile.rawValue
        if let bin = Bundle.main.executableURL?.deletingLastPathComponent() {
            env["MARKOV_KEYCHAIN_HELPER"] = bin.appendingPathComponent("MarkovKeychain").path
        }
        env["MARKOV_OFFER_BYOK"] = UserDefaults.standard.bool(forKey: "markov.offerLinkedModels") ? "1" : "0"
        env["MARKOV_BYOK_EN"] = language == .en ? "1" : "0"
        env["TA_LOCAL_DEMO_ONLY"] = localDemoOnly ? "1" : "0"
        env["MARKOV_RUNNER_NAME"] = runnerName
        env["LLM_BASE_URL"] = "http://127.0.0.1:8080"
        env["TA_LLM_BASE_URL"] = "http://127.0.0.1:8080"
        env["TA_PERCEPTION_BASE_URL"] = "http://127.0.0.1:8090"
        env["TA_PROFILE_MODE"] = selectedProfile.rawValue
        if !tokenClean.isEmpty {
            env["TA_WORKER_TOKEN"] = tokenClean
            env["WORKER_TOKEN"] = tokenClean
            env["MARKOV_RUNNER_TOKEN"] = tokenClean
        }
        proc.environment = env

        attachAsyncOutputPipes(to: proc, source: .agent)

        proc.terminationHandler = { [weak self] finished in
            let code = finished.terminationStatus
            Task { @MainActor [weak self] in
                guard let self else { return }
                if self.isEngineRunning {
                    self.appendLog(
                        source: .agent,
                        level: code == 0 ? .info : .warning,
                        message: "Исполнитель прогонов завершил сессию (код \(code))"
                    )
                }
            }
        }

        do {
            try proc.run()
            self.agentProcess = proc
            appendLog(
                source: .agent,
                level: .success,
                message: "Исполнитель прогонов запущен (PID \(proc.processIdentifier), локальная шина в памяти)"
            )
        } catch {
            appendLog(
                source: .agent,
                level: .error,
                message: "Не удалось запустить исполнитель прогонов: \(error.localizedDescription)"
            )
        }
    }

    private final class WeakSupervisorRef: @unchecked Sendable {
        weak var value: EngineSupervisor?
        init(_ value: EngineSupervisor) { self.value = value }
    }

    private func attachAsyncOutputPipes(to process: Process, source: ConsoleLogEntry.Source) {
        let outPipe = Pipe()
        let errPipe = Pipe()
        process.standardOutput = outPipe
        process.standardError = errPipe

        let weakRef = WeakSupervisorRef(self)
        let lineQueue = DispatchQueue(label: "ai.markov.agent.pipe.\(source.rawValue).\(UUID().uuidString)")
        nonisolated(unsafe) var stdoutCarry = ""
        nonisolated(unsafe) var stderrCarry = ""

        outPipe.fileHandleForReading.readabilityHandler = { handle in
            let data = handle.availableData
            guard !data.isEmpty else {
                handle.readabilityHandler = nil
                return
            }
            lineQueue.async {
                guard let chunk = String(data: data, encoding: .utf8) else { return }
                stdoutCarry.append(chunk)
                let lines = Self.drainCompleteLines(from: &stdoutCarry)
                guard !lines.isEmpty else { return }
                Task { @MainActor in
                    guard let supervisor = weakRef.value else { return }
                    for line in lines {
                        supervisor.ingestProcessLine(line, source: source, isErrorStream: false)
                    }
                }
            }
        }

        errPipe.fileHandleForReading.readabilityHandler = { handle in
            let data = handle.availableData
            guard !data.isEmpty else {
                handle.readabilityHandler = nil
                return
            }
            lineQueue.async {
                guard let chunk = String(data: data, encoding: .utf8) else { return }
                stderrCarry.append(chunk)
                let lines = Self.drainCompleteLines(from: &stderrCarry)
                guard !lines.isEmpty else { return }
                Task { @MainActor in
                    guard let supervisor = weakRef.value else { return }
                    for line in lines {
                        supervisor.ingestProcessLine(line, source: source, isErrorStream: true)
                    }
                }
            }
        }
    }

    nonisolated private static func drainCompleteLines(from buffer: inout String) -> [String] {
        var extracted: [String] = []
        while let newlineIndex = buffer.firstIndex(where: { $0 == "\n" || $0 == "\r" }) {
            let line = String(buffer[..<newlineIndex]).trimmingCharacters(in: .whitespacesAndNewlines)
            if !line.isEmpty {
                extracted.append(line)
            }
            let nextIndex = buffer.index(after: newlineIndex)
            buffer.removeSubrange(..<nextIndex)
        }
        return extracted
    }

    private func ingestProcessLine(_ line: String, source: ConsoleLogEntry.Source, isErrorStream: Bool) {
        if source == .agent,
           line.first == "{",
           let data = line.data(using: .utf8),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            handleAgentJSONEvent(json, rawLine: line)
            return
        }

        let lower = line.lowercased()
        let level: ConsoleLogEntry.Level
        if lower.contains("error") || lower.contains("traceback") || lower.contains("exception") {
            level = .error
        } else if lower.contains("warn") {
            level = .warning
        } else if lower.contains("listening") || lower.contains("ready") || lower.contains("connected") {
            level = .success
        } else {
            level = isErrorStream && source == .agent ? .info : .info
        }

        appendLog(source: source, level: level, message: line)
    }

    private func handleAgentJSONEvent(_ json: [String: Any], rawLine: String) {
        let eventType = (json["event"] as? String)
            ?? (json["type"] as? String)
            ?? "event"

        if let hbMs = json["latency_ms"] as? Int {
            self.latencyMs = hbMs
        }
        if let connected = json["connected"] as? Bool {
            self.isConnected = connected
        }

        switch eventType {
        case "heartbeat", "heartbeat_ok", "agent_ready", "connected", "ready":
            self.isConnected = true
            self.lastHeartbeat = Date()
            if self.activeRunId == nil {
                self.lifecycleState = .online
            }
            if let msg = json["message"] as? String {
                appendLog(source: .agent, level: .success, message: msg, rawJSON: rawLine)
            } else if eventType == "agent_ready" {
                appendLog(source: .agent, level: .success, message: "Агент готов к приёму тестовых прогонов", rawJSON: rawLine)
            }

        case "run_started", "run_claimed", "claim":
            let runId = (json["run_id"] as? String) ?? "run"
            self.activeRunId = runId
            self.currentStep = (json["step"] as? Int) ?? 0
            if let maxSteps = (json["max_steps"] as? Int) ?? (json["budget_steps"] as? Int), maxSteps > 0 {
                self.totalEstimatedSteps = maxSteps
            } else {
                self.totalEstimatedSteps = 25
            }
            self.screensFound = (json["screens_found"] as? Int) ?? (json["screens"] as? Int) ?? 0
            self.activeSimulator = (json["simulator"] as? String) ?? (json["device"] as? String) ?? "iOS Simulator"
            self.activeRunGoal = json["goal"] as? String
            self.lifecycleState = .busyOnRun

            let platform = ((json["platform"] as? String) ?? "ios").lowercased()
            if platform.contains("ios") && liveMirrorEnabled {
                ensureSimMirrorRunning()
            }

            appendLog(
                source: .agent,
                level: .success,
                message: "Принят прогон #\(runId.prefix(8)) (\(self.activeSimulator ?? "Simulator"))",
                rawJSON: rawLine
            )

        case "step", "step_completed", "progress", "screen_discovered", "run_event":
            if let runId = json["run_id"] as? String {
                self.activeRunId = runId
            }
            if let step = (json["step"] as? Int) ?? (json["step_idx"] as? Int) {
                self.currentStep = step
            }
            if let maxSteps = (json["max_steps"] as? Int) ?? (json["budget_steps"] as? Int), maxSteps > 0 {
                self.totalEstimatedSteps = maxSteps
            }
            if let screens = (json["screens_found"] as? Int) ?? (json["screens"] as? Int) {
                self.screensFound = screens
            } else if (json["event_type"] as? String) == "screen_discovered", (json["is_new"] as? Bool) != false {
                self.screensFound += 1
            }
            if let sim = (json["simulator"] as? String) ?? (json["device"] as? String) {
                self.activeSimulator = sim
            }
            self.lifecycleState = .busyOnRun
            let action = (json["action"] as? String)
                ?? (json["screen_name"] as? String)
                ?? (json["message"] as? String)
                ?? (json["event_type"] as? String)
                ?? eventType
            self.activeStepActionSummary = action
            BroadcastHUDController.shared.syncVisibility(supervisor: self)
            appendLog(
                source: .agent,
                level: .info,
                message: "Шаг \(self.currentStep) · Экранов: \(self.screensFound) · \(action)",
                rawJSON: rawLine
            )

        case "run_finished", "run_completed", "run_failed", "run_cancelled":
            let finishedId = self.activeRunId ?? (json["run_id"] as? String) ?? ""
            let lvl: ConsoleLogEntry.Level = eventType == "run_failed" ? .error : .success
            let outcome: LastRunSummary.Outcome = {
                if eventType == "run_failed" { return .failed }
                if eventType == "run_cancelled" { return .cancelled }
                return .passed
            }()
            self.lastRunSummary = LastRunSummary(
                outcome: outcome,
                goal: self.activeRunGoal ?? L10n.tr(language, ru: "Автоматический прогон", en: "Automated test run"),
                completedSteps: max(self.currentStep, 1),
                totalSteps: max(self.totalEstimatedSteps, max(self.currentStep, 1))
            )
            appendLog(
                source: .agent,
                level: lvl,
                message: "Прогон #\(finishedId.prefix(8)) завершён · Шагов: \(self.currentStep), экранов: \(self.screensFound)",
                rawJSON: rawLine
            )
            self.activeRunId = nil
            self.activeRunGoal = nil
            self.activeStepActionSummary = nil
            self.lifecycleState = self.isEngineRunning ? .online : .offline
            BroadcastHUDController.shared.syncVisibility(supervisor: self)

        case "error", "heartbeat_error":
            let msg = (json["error"] as? String) ?? (json["message"] as? String) ?? rawLine
            if eventType == "heartbeat_error" {
                self.hasNetworkError = true
            }
            appendLog(source: .agent, level: .error, message: msg, rawJSON: rawLine)

        default:
            let msg = (json["message"] as? String) ?? "\(eventType)"
            appendLog(source: .agent, level: .info, message: msg, rawJSON: rawLine)
        }
    }

    private func startHeartbeatLoop() {
        heartbeatTask?.cancel()
        let loopStartedAt = ContinuousClock.now
        heartbeatTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self, self.isEngineRunning else { break }

                let isRemoteHTTPS = self.normalizedServerURL.lowercased().hasPrefix("https://")
                    && !self.normalizedServerURL.contains("localhost")
                    && !self.normalizedServerURL.contains("127.0.0.1")

                // When the Python `explorer.mac_agent` child process is running, it already
                // manages synchronized claim/heartbeat ticks + 5.5-minute cloud eco-sleep
                // (so Neon Postgres on Vercel Free Tier scales to zero at $0/mo) and emits
                // `heartbeat_ok` JSON events over stdout. Avoid sending duplicate 10s pings!
                if let proc = self.agentProcess, proc.isRunning {
                    try? await Task.sleep(for: .seconds(15))
                    continue
                }

                let sleepSec: Int
                if isRemoteHTTPS && self.activeRunId == nil {
                    let idleElapsed = loopStartedAt.duration(to: ContinuousClock.now).components.seconds
                    if idleElapsed < 90 {
                        sleepSec = 15
                    } else if idleElapsed < 240 {
                        sleepSec = 60
                    } else {
                        sleepSec = 330
                    }
                } else {
                    sleepSec = 10
                }

                try? await Task.sleep(for: .seconds(sleepSec))
                guard !Task.isCancelled, self.isEngineRunning else { break }
                if let proc = self.agentProcess, proc.isRunning {
                    continue
                }
                let ok = await self.testHeartbeatConnection()
                if ok && self.activeRunId == nil {
                    self.lifecycleState = .online
                }
            }
        }
    }

    private func startPeriodicHardwareMonitor() {
        hardwareRefreshTask?.cancel()
        hardwareRefreshTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(6))
                guard !Task.isCancelled, let self else { break }
                let snap = await Task.detached {
                    HardwareInspector.captureSnapshot()
                }.value
                self.hardware = snap
                self.deviceDiscovery.simMirrorActive = snap.simMirrorListening
            }
        }
    }

    public func stopEngine() {
        heartbeatTask?.cancel()
        heartbeatTask = nil
        isEngineRunning = false
        isConnected = false
        activeRunId = nil
        activeRunGoal = nil
        lifecycleState = .offline

        terminateProcess(&agentProcess, name: "Agent Worker")
        terminateProcess(&llamaProcess, name: "llama-server")
        terminateProcess(&perceptionProcess, name: "Perception MPS")
        terminateProcess(&simMirrorProcess, name: "SimMirror")
        llamaManagedActive = false
        simMirrorManagedActive = false

        appendLog(source: .system, level: .info, message: "Марков Агент остановлен")
    }

    public func terminateAllSynchronously() {
        heartbeatTask?.cancel()
        hardwareRefreshTask?.cancel()
        terminateProcess(&agentProcess, name: "Agent Worker")
        terminateProcess(&llamaProcess, name: "llama-server")
        terminateProcess(&perceptionProcess, name: "Perception MPS")
        terminateProcess(&simMirrorProcess, name: "SimMirror")
    }

    private func terminateProcess(_ procRef: inout Process?, name: String) {
        guard let proc = procRef else { return }
        procRef = nil
        if let outPipe = proc.standardOutput as? Pipe {
            outPipe.fileHandleForReading.readabilityHandler = nil
        }
        if let errPipe = proc.standardError as? Pipe {
            errPipe.fileHandleForReading.readabilityHandler = nil
        }
        guard proc.isRunning else { return }
        let pid = proc.processIdentifier
        proc.terminate()
        DispatchQueue.global().asyncAfter(deadline: .now() + 0.8) {
            if proc.isRunning {
                kill(pid, SIGKILL)
            }
        }
    }

    // MARK: - Console & Diagnostics Export

    public func appendLog(
        source: ConsoleLogEntry.Source,
        level: ConsoleLogEntry.Level,
        message: String,
        rawJSON: String? = nil
    ) {
        let entry = ConsoleLogEntry(
            timestamp: Date(),
            source: source,
            level: level,
            message: message,
            rawJSON: rawJSON
        )
        consoleLogs.append(entry)
        if consoleLogs.count > 600 {
            consoleLogs.removeFirst(consoleLogs.count - 600)
        }
    }

    public func clearLogs() {
        consoleLogs.removeAll()
    }

    public func formattedDiagnosticsReport(entries: [ConsoleLogEntry]? = nil, redactSensitive: Bool = true) -> String {
        let formatter = ISO8601DateFormatter()
        let logs = entries ?? consoleLogs
        var header: [String] = [
            "=== Марков Агент · Диагностический отчёт (v\(Self.appVersion)) ===",
            "Дата выгрузки: \(formatter.string(from: Date()))",
            "Система: \(hardware.osVersionString) · \(hardware.macModelName) · \(hardware.chipName)",
            "Память (ОЗУ): \(String(format: "%.1f", hardware.usedMemoryGB)) / \(hardware.totalMemoryGB) ГБ (\(hardware.memoryPressure.rawValue))",
            "Свободно на SSD: \(String(format: "%.1f", hardware.freeDiskSpaceGB)) ГБ",
            "Режим производительности: \(selectedProfile.rawValue)",
            "Сервер: \(redactSensitive ? "[скрыт]" : normalizedServerURL) (\(selectedPreset.rawValue))",
            "Симуляторы iOS: \(deviceDiscovery.iosSimulators.count) (изолировано QA стендов: \(deviceDiscovery.filteredProtectedCount))",
            "Трансляция экрана: \(liveMirrorEnabled ? "включена" : "отключена") (разрешение ScreenCaptureKit: \(deviceDiscovery.screenCaptureGranted))",
            "=============================================================",
            ""
        ]
        let tok = runnerToken.trimmingCharacters(in: .whitespacesAndNewlines)
        for item in logs {
            var line = item.message
            if redactSensitive {
                if !tok.isEmpty {
                    line = line.replacingOccurrences(of: tok, with: "[ключ скрыт]")
                }
                if !cleanServerHost.isEmpty {
                    line = line.replacingOccurrences(of: normalizedServerURL, with: "[сервер скрыт]")
                }
            }
            header.append("[\(formatter.string(from: item.timestamp))] [\(item.source.rawValue)] [\(item.level.rawValue.uppercased())] \(line)")
        }
        return header.joined(separator: "\n")
    }

    public func copyLogsToClipboard(entries: [ConsoleLogEntry]? = nil) {
        let dump = formattedDiagnosticsReport(entries: entries)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(dump, forType: .string)
    }

    public func exportDiagnosticsToFile(entries: [ConsoleLogEntry]? = nil) {
        let panel = NSSavePanel()
        panel.title = L10n.tr(language, ru: "Выгрузить диагностику Марков Агент", en: "Export Markov Agent Diagnostics")
        panel.prompt = L10n.tr(language, ru: "Сохранить", en: "Save")
        let stamp = ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "-")
        panel.nameFieldStringValue = "markov-agent-diagnostics-\(stamp).log"
        panel.allowedContentTypes = [.log, .plainText]
        panel.canCreateDirectories = true

        if panel.runModal() == .OK, let url = panel.url {
            let report = formattedDiagnosticsReport(entries: entries)
            do {
                try report.write(to: url, atomically: true, encoding: .utf8)
                appendLog(
                    source: .system,
                    level: .success,
                    message: L10n.tr(
                        language,
                        ru: "Диагностика сохранена: \(url.lastPathComponent)",
                        en: "Diagnostics exported: \(url.lastPathComponent)"
                    )
                )
            } catch {
                appendLog(
                    source: .system,
                    level: .error,
                    message: L10n.tr(
                        language,
                        ru: "Не удалось сохранить файл диагностики: \(error.localizedDescription)",
                        en: "Failed to save diagnostics file: \(error.localizedDescription)"
                    )
                )
            }
        }
    }
}
