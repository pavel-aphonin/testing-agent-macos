import Foundation
import AppKit

public enum ServerPreset: String, CaseIterable, Identifiable, Sendable {
    case vercelCloud = "vercel"
    case localBench = "local"
    case customEnterprise = "custom"

    public var id: String { rawValue }

    public var defaultURL: String? {
        switch self {
        case .vercelCloud: return "https://testing-agent-backend.vercel.app"
        case .localBench: return "http://127.0.0.1:8000"
        case .customEnterprise: return nil
        }
    }

    public func title(_ lang: AppLanguage) -> String {
        switch (self, lang) {
        case (.vercelCloud, .ru): return "Vercel Cloud"
        case (.vercelCloud, .en): return "Vercel Cloud"
        case (.localBench, .ru): return "Локальный стенд"
        case (.localBench, .en): return "Local Stand"
        case (.customEnterprise, .ru): return "Enterprise URL"
        case (.customEnterprise, .en): return "Enterprise URL"
        }
    }

    public var subtitle: String {
        switch self {
        case .vercelCloud: return "testing-agent-backend.vercel.app"
        case .localBench: return "127.0.0.1:8000"
        case .customEnterprise: return "On-Prem / Private Cloud"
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
        case (.busyOnRun, .en): return "Busy on Run"
        }
    }
}

public struct ConsoleLogEntry: Identifiable, Sendable {
    public enum Source: String, Sendable {
        case system = "SYS"
        case agent = "AGENT"
        case llama = "LLM"
        case mirror = "MIRROR"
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

@MainActor
@Observable
public final class EngineSupervisor {
    private static let serverURLKey = "markov.serverURL"
    private static let workspaceKey = "markov.workspaceName"
    private static let runnerNameKey = "markov.runnerName"
    private static let profileKey = "markov.selectedProfile"
    private static let languageKey = "markov.language"

    public var language: AppLanguage {
        didSet { UserDefaults.standard.set(language.rawValue, forKey: Self.languageKey) }
    }

    public var selectedTab: ControlTab = .connection

    public var serverURL: String {
        didSet { UserDefaults.standard.set(serverURL, forKey: Self.serverURLKey) }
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

        self.serverURL = UserDefaults.standard.string(forKey: Self.serverURLKey)
            ?? "http://127.0.0.1:8000"
        self.workspaceName = UserDefaults.standard.string(forKey: Self.workspaceKey)
            ?? "Основное пространство"
        self.runnerName = UserDefaults.standard.string(forKey: Self.runnerNameKey)
            ?? Host.current().localizedName ?? "Mac Studio Runner"

        if let savedProfileRaw = UserDefaults.standard.string(forKey: Self.profileKey),
           let savedProfile = AgentProfile(rawValue: savedProfileRaw) {
            self.selectedProfile = savedProfile
        } else {
            // Default cleanly: recommend Full AI on >=36 GB if models exist, else Core Only for instant zero-download experience
            let rec = hw.recommendedProfile
            if rec == .coreOnly {
                self.selectedProfile = .coreOnly
            } else {
                self.selectedProfile = rec
            }
        }

        self.runnerToken = KeychainStore.loadRunnerToken() ?? ""

        let envResolution = Self.resolveExplorerEnvironment()
        self.resolvedExplorerPath = envResolution.explorerDir
        self.resolvedPythonPath = envResolution.pythonBin

        appendLog(
            source: .system,
            level: .info,
            message: "Марков Агент v0.16.0 инициализирован (\(hw.chipName), \(hw.totalMemoryGB) ГБ ОЗУ, \(hw.osVersionString))"
        )

        startPeriodicHardwareMonitor()
        Task {
            await deviceDiscovery.refreshAll()
        }
    }

    public var activePreset: ServerPreset {
        let normalized = normalizedServerURL
        if normalized == "https://testing-agent-backend.vercel.app" {
            return .vercelCloud
        } else if normalized == "http://127.0.0.1:8000" || normalized == "http://localhost:8000" {
            return .localBench
        } else {
            return .customEnterprise
        }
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
        if let url = preset.defaultURL {
            serverURL = url
        }
    }

    public func persistTokenToKeychain() {
        let ok = KeychainStore.saveRunnerToken(runnerToken)
        if ok {
            appendLog(source: .system, level: .success, message: "Токен раннера сохранён в Связке ключей macOS (Keychain)")
        }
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

        appendLog(source: .system, level: .info, message: "Получена deep-link ссылка сопряжения: \(url.scheme ?? "markov")://\(host)")

        if let srv = param(["server", "backend", "url", "api"]) {
            self.serverURL = srv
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
            appendLog(source: .system, level: .success, message: "Токен \(Self.maskedToken(tok)) сохранён в macOS Keychain")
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
        guard token.count > 10 else { return "••••••••" }
        let prefix = token.prefix(8)
        let suffix = token.suffix(4)
        return "\(prefix)…\(suffix)"
    }

    // MARK: - Heartbeat & Latency Check

    @discardableResult
    public func testHeartbeatConnection() async -> Bool {
        let base = normalizedServerURL
        guard !base.isEmpty else {
            connectionStatusDetail = L10n.tr(language, ru: "Укажите URL сервера", en: "Enter Server URL")
            return false
        }

        if !runnerToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            KeychainStore.saveRunnerToken(runnerToken)
        }

        isTestingConnection = true
        defer { isTestingConnection = false }

        // Primary endpoint required by cloud/runner pairing: POST /api/internal/runs/heartbeat
        // Fallback for existing local backend: POST /api/internal/worker/heartbeat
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
            "capabilities": [
                "supported_modes": supportedModes,
                "xcode": hardware.xcodeAvailable,
                "llama_server": hardware.llamaServerPath != nil,
                "simulators_count": deviceDiscovery.iosSimulators.count,
                "android_avds_count": deviceDiscovery.androidAVDs.count,
                "bus_mode": "memory"
            ],
            "agent_version": "0.16.0"
        ]
        let bodyData = try? JSONSerialization.data(withJSONObject: payload)

        for path in candidatePaths {
            guard let endpoint = URL(string: "\(base)\(path)") else { continue }
            var req = URLRequest(url: endpoint)
            req.httpMethod = "POST"
            req.timeoutInterval = 6.0
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.setValue("MarkovAgent/0.16.0", forHTTPHeaderField: "User-Agent")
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
                        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                           let wsName = json["workspace_name"] as? String ?? json["workspace"] as? String,
                           !wsName.isEmpty {
                            self.workspaceName = wsName
                        }
                        self.connectionStatusDetail = L10n.tr(
                            language,
                            ru: "Подключено (\(ms) мс)",
                            en: "Connected (\(ms) ms)"
                        )
                        return true
                    } else if http.statusCode == 404 && path == "/api/internal/runs/heartbeat" {
                        // Try worker heartbeat fallback
                        continue
                    } else if http.statusCode == 401 || http.statusCode == 403 {
                        self.latencyMs = ms
                        self.isConnected = false
                        self.connectionStatusDetail = L10n.tr(
                            language,
                            ru: "Ошибка авторизации токена (HTTP \(http.statusCode))",
                            en: "Token unauthorized (HTTP \(http.statusCode))"
                        )
                        appendLog(source: .system, level: .warning, message: "Сервер отклонил токен (HTTP \(http.statusCode)) на \(path)")
                        return false
                    }
                }
            } catch {
                if path == candidatePaths.last {
                    self.isConnected = false
                    self.connectionStatusDetail = error.localizedDescription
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
            // MARKOV_PYTHON_PATH can point either to a python binary or to PYTHONPATH dir
            var isDir: ObjCBool = false
            if fm.fileExists(atPath: customPyPath, isDirectory: &isDir) {
                if isDir.boolValue {
                    explorerCandidates.append(customPyPath)
                }
            }
        }
        explorerCandidates.append("/Users/pavelafonin/Projects/AI/testing-agent-explorer-integration")
        explorerCandidates.append("/Users/pavelafonin/Projects/AI/testing-agent-explorer")
        if let resPath = Bundle.main.resourcePath {
            explorerCandidates.append("\(resPath)/explorer")
        }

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
            message: "Запуск движка Марков Агент в профиле «\(selectedProfile.title(.ru))» → \(normalizedServerURL)"
        )

        // 1. Optional Local LLM (`llama-server` on Metal GPU) ONLY for compact_ai / full_ai
        if selectedProfile.requiresLLM {
            await ensureLlamaServerIfNeeded()
        } else {
            appendLog(
                source: .system,
                level: .info,
                message: "Профиль «Только ядро»: 0 ГБ нейросетей, запуск алгоритмического PUCT + Go-Explore (< 300 МБ ОЗУ)"
            )
        }

        // 2. Test initial heartbeat
        let hbOK = await testHeartbeatConnection()
        if hbOK {
            lifecycleState = .online
        }

        // 3. Spawn Python `explorer.mac_agent` supervisor
        spawnMacAgentWorker()

        // 4. Start periodic heartbeat loop
        startHeartbeatLoop()

        if lifecycleState == .starting {
            lifecycleState = isConnected ? .online : .online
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
                message: "Обнаружен активный llama-server на 127.0.0.1:8080 — используем существующий Metal-инстанс"
            )
            return
        }

        guard let llamaBin = HardwareInspector.locateLlamaServer() else {
            appendLog(
                source: .llama,
                level: .warning,
                message: "llama-server не найден (/opt/homebrew/bin/llama-server). Агент продолжит работу через серверный/гибридный fallback."
            )
            return
        }

        guard let modelPair = modelManager.resolveModelForProfile(selectedProfile) else {
            appendLog(
                source: .llama,
                level: .warning,
                message: "GGUF модель для профиля «\(selectedProfile.title(.ru))» ещё не скачана. Откройте вкладку «Режим и модели» для загрузки или переключитесь на «Только ядро»."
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
                message: "Запущен llama-server (Metal GPU -ngl 99, PID \(proc.processIdentifier)): \(modelName)"
            )
        } catch {
            appendLog(
                source: .llama,
                level: .error,
                message: "Не удалось запустить llama-server: \(error.localizedDescription)"
            )
        }
    }

    public func ensureSimMirrorRunning() {
        if HardwareInspector.isTCPPortOpen(port: 9999) {
            simMirrorManagedActive = true
            deviceDiscovery.simMirrorActive = true
            return
        }
        guard simMirrorProcess == nil || !(simMirrorProcess?.isRunning ?? false) else { return }
        guard let mirrorBin = HardwareInspector.locateSimMirror() else {
            appendLog(source: .mirror, level: .warning, message: "Бинарник SimMirror не найден; пропуск запуска зеркала :9999")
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
                message: "SimMirror запущен на 127.0.0.1:9999 (ScreenCaptureKit MJPEG, PID \(proc.processIdentifier))"
            )
        } catch {
            appendLog(source: .mirror, level: .error, message: "Ошибка запуска SimMirror: \(error.localizedDescription)")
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
                level: .warning,
                message: "Модуль explorer не найден локально; активен встроенный режим heartbeat-сопряжения"
            )
            return
        }

        let macAgentFile = "\(explorerDir)/explorer/mac_agent.py"
        let workerFile = "\(explorerDir)/explorer/worker.py"
        let fm = FileManager.default

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: resolved.pythonBin)
        proc.currentDirectoryURL = URL(fileURLWithPath: explorerDir)

        let tokenClean = runnerToken.trimmingCharacters(in: .whitespacesAndNewlines)
        if fm.fileExists(atPath: macAgentFile) {
            var args = [
                "-m", "explorer.mac_agent",
                "--backend-url", normalizedServerURL,
                "--profile", selectedProfile.rawValue,
                "--llm-url", "http://127.0.0.1:8080",
                "--json-events"
            ]
            if !tokenClean.isEmpty {
                args.append(contentsOf: ["--token", tokenClean])
            }
            proc.arguments = args
        } else if fm.fileExists(atPath: workerFile) {
            appendLog(
                source: .agent,
                level: .info,
                message: "Используется совместимый модуль explorer.worker (PYTHONPATH=\(explorerDir), TA_BUS_MODE=memory)"
            )
            proc.arguments = ["-m", "explorer.worker"]
        } else {
            appendLog(
                source: .agent,
                level: .warning,
                message: "Точка входа explorer.mac_agent не найдена в \(explorerDir)"
            )
            return
        }

        var env = ProcessInfo.processInfo.environment
        let existingPyPath = env["PYTHONPATH"] ?? ""
        env["PYTHONPATH"] = existingPyPath.isEmpty ? explorerDir : "\(explorerDir):\(existingPyPath)"
        env["TA_BUS_MODE"] = "memory"
        env["PYTHONUNBUFFERED"] = "1"
        env["BACKEND_URL"] = normalizedServerURL
        env["MARKOV_BACKEND_URL"] = normalizedServerURL
        env["MARKOV_PROFILE"] = selectedProfile.rawValue
        env["MARKOV_RUNNER_NAME"] = runnerName
        env["LLM_BASE_URL"] = "http://127.0.0.1:8080"
        if !tokenClean.isEmpty {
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
                        message: "Процесс Python-раннера завершился с кодом \(code)"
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
                message: "Запущен Python-раннер (PID \(proc.processIdentifier), TA_BUS_MODE=memory, профиль \(selectedProfile.rawValue))"
            )
        } catch {
            appendLog(
                source: .agent,
                level: .error,
                message: "Не удалось запустить Python-раннер: \(error.localizedDescription)"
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
        // Parse structured JSON events from `--json-events`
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
                let prof = (json["profile_mode"] as? String) ?? selectedProfile.rawValue
                appendLog(source: .agent, level: .success, message: "Демон explorer.mac_agent готов (профиль: \(prof))", rawJSON: rawLine)
            }

        case "run_started", "run_claimed", "claim":
            let runId = (json["run_id"] as? String) ?? "run"
            self.activeRunId = runId
            self.currentStep = (json["step"] as? Int) ?? 0
            self.screensFound = (json["screens_found"] as? Int) ?? (json["screens"] as? Int) ?? 0
            self.activeSimulator = (json["simulator"] as? String) ?? (json["device"] as? String) ?? "iOS Simulator"
            self.activeRunGoal = json["goal"] as? String
            self.lifecycleState = .busyOnRun

            let platform = ((json["platform"] as? String) ?? "ios").lowercased()
            if platform.contains("ios") {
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
            appendLog(
                source: .agent,
                level: .info,
                message: "Шаг \(self.currentStep) · Экранов: \(self.screensFound) · \(action)",
                rawJSON: rawLine
            )

        case "run_finished", "run_completed", "run_failed", "run_cancelled":
            let finishedId = self.activeRunId ?? (json["run_id"] as? String) ?? ""
            let lvl: ConsoleLogEntry.Level = eventType == "run_failed" ? .error : .success
            appendLog(
                source: .agent,
                level: lvl,
                message: "Прогон #\(finishedId.prefix(8)) завершён (\(eventType)) · Шагов: \(self.currentStep), экранов: \(self.screensFound)",
                rawJSON: rawLine
            )
            self.activeRunId = nil
            self.activeRunGoal = nil
            self.lifecycleState = self.isEngineRunning ? .online : .offline

        case "error", "heartbeat_error":
            let msg = (json["error"] as? String) ?? (json["message"] as? String) ?? rawLine
            appendLog(source: .agent, level: .error, message: msg, rawJSON: rawLine)

        default:
            let msg = (json["message"] as? String) ?? "\(eventType)"
            appendLog(source: .agent, level: .info, message: msg, rawJSON: rawLine)
        }
    }

    private func startHeartbeatLoop() {
        heartbeatTask?.cancel()
        heartbeatTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(10))
                guard !Task.isCancelled, let self, self.isEngineRunning else { break }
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

        terminateProcess(&agentProcess, name: "Python MacAgent")
        terminateProcess(&llamaProcess, name: "llama-server")
        terminateProcess(&simMirrorProcess, name: "SimMirror")
        llamaManagedActive = false
        simMirrorManagedActive = false

        appendLog(source: .system, level: .info, message: "Движок Марков Агент остановлен")
    }

    public func terminateAllSynchronously() {
        heartbeatTask?.cancel()
        hardwareRefreshTask?.cancel()
        terminateProcess(&agentProcess, name: "Python MacAgent")
        terminateProcess(&llamaProcess, name: "llama-server")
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
        // Brief non-blocking grace check, escalate to SIGKILL if stubborn
        DispatchQueue.global().asyncAfter(deadline: .now() + 0.8) {
            if proc.isRunning {
                kill(pid, SIGKILL)
            }
        }
    }

    // MARK: - Console Helpers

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

    public func copyLogsToClipboard() {
        let formatter = ISO8601DateFormatter()
        let dump = consoleLogs.map { item in
            "[\(formatter.string(from: item.timestamp))] [\(item.source.rawValue)] \(item.message)"
        }.joined(separator: "\n")
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(dump, forType: .string)
    }
}
