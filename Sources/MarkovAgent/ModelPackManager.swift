import Foundation
import AppKit

public struct ModelFileSpec: Identifiable, Sendable {
    public let id: String
    public let displayName: String
    public let canonicalFilename: String
    public let alternateFilenames: [String]
    public let downloadURL: URL
    public let approximateBytes: Int64
    public let isMMProj: Bool
}

public struct ResolvedModelPair: Sendable {
    public let modelPath: String
    public let mmprojPath: String?
    public let sourceDirectory: String
}

@MainActor
@Observable
public final class ModelPackManager {
    private static let customDirDefaultsKey = "markov.customModelsDirectory"

    public var customModelsDirectory: String? {
        didSet {
            if let dir = customModelsDirectory, !dir.isEmpty {
                UserDefaults.standard.set(dir, forKey: Self.customDirDefaultsKey)
            } else {
                UserDefaults.standard.removeObject(forKey: Self.customDirDefaultsKey)
            }
            scanInstalledModels()
        }
    }

    public var installedFilesBySpecID: [String: String] = [:]
    public var activeDownloadProfile: AgentProfile?
    public var isPaused: Bool = false
    public var currentDownloadingFile: String?
    public var downloadProgress: Double = 0.0
    public var downloadedBytes: Int64 = 0
    public var totalBytes: Int64 = 0
    public var downloadSpeedMBps: Double = 0.0
    public var lastError: String?

    private var downloadQueue: [ModelFileSpec] = []
    private var activeSpec: ModelFileSpec?
    private var downloadDelegate: DownloadSessionBridge?
    private var urlSession: URLSession?
    private var currentTask: URLSessionDownloadTask?
    private var speedSampleTime: Date = Date()
    private var speedSampleBytes: Int64 = 0

    // MARK: - Western Model Stack (Google Gemma 4, Mistral Ministral 3 & Shieldstral, IBM Granite 4.1, Nomic Embed v2)

    public static let gemmaWeights = ModelFileSpec(
        id: "gemma4_e4b_weights",
        displayName: "Google Gemma 4 E4B (Planner & Critic)",
        canonicalFilename: "gemma-4-E4B-it-Q4_K_M.gguf",
        alternateFilenames: [
            "gemma-4-E4B-it-Q4_K_M.gguf",
            "gemma-4-E4B_q4_0-it.gguf"
        ],
        downloadURL: URL(string: "https://huggingface.co/unsloth/gemma-4-E4B-it-GGUF/resolve/main/gemma-4-E4B-it-Q4_K_M.gguf")!,
        approximateBytes: 5_150_000_000,
        isMMProj: false
    )

    public static let gemmaMMProj = ModelFileSpec(
        id: "gemma4_e4b_mmproj",
        displayName: "Google Gemma 4 E4B Vision Projector",
        canonicalFilename: "gemma-4-E4B-it-mmproj-F16.gguf",
        alternateFilenames: [
            "gemma-4-E4B-it-mmproj-F16.gguf",
            "gemma-4-E4B-it-mmproj.gguf"
        ],
        downloadURL: URL(string: "https://huggingface.co/unsloth/gemma-4-E4B-it-GGUF/resolve/main/mmproj-F16.gguf")!,
        approximateBytes: 946_000_000,
        isMMProj: true
    )

    public static let gemma2BWeights = ModelFileSpec(
        id: "gemma4_e2b_weights",
        displayName: "Google Gemma 4 E2B (Reflection)",
        canonicalFilename: "gemma-4-E2B_q4_0-it.gguf",
        alternateFilenames: [
            "gemma-4-E2B_q4_0-it.gguf",
            "gemma-4-E2B-it-Q4_K_M.gguf"
        ],
        downloadURL: URL(string: "https://huggingface.co/unsloth/gemma-4-E2B-it-GGUF/resolve/main/gemma-4-E2B-it-Q4_K_M.gguf")!,
        approximateBytes: 3_350_000_000,
        isMMProj: false
    )

    public static let gemma2BMMProj = ModelFileSpec(
        id: "gemma4_e2b_mmproj",
        displayName: "Google Gemma 4 E2B Vision Projector",
        canonicalFilename: "gemma-4-E2B-it-mmproj.gguf",
        alternateFilenames: [
            "gemma-4-E2B-it-mmproj.gguf",
            "gemma-4-E2B-it-mmproj-F16.gguf"
        ],
        downloadURL: URL(string: "https://huggingface.co/unsloth/gemma-4-E2B-it-GGUF/resolve/main/mmproj-F16.gguf")!,
        approximateBytes: 941_000_000,
        isMMProj: true
    )

    public static let ministral8BWeights = ModelFileSpec(
        id: "ministral3_8b_weights",
        displayName: "Mistral Ministral 3 8B (Grounder)",
        canonicalFilename: "Ministral-3-8B-Instruct-2512-Q4_K_M.gguf",
        alternateFilenames: [
            "Ministral-3-8B-Instruct-2512-Q4_K_M.gguf"
        ],
        downloadURL: URL(string: "https://huggingface.co/mistralai/Ministral-3-8B-Instruct-2512-GGUF/resolve/main/Ministral-3-8B-Instruct-2512-Q4_K_M.gguf")!,
        approximateBytes: 5_150_000_000,
        isMMProj: false
    )

    public static let ministral8BMMProj = ModelFileSpec(
        id: "ministral3_8b_mmproj",
        displayName: "Mistral Ministral 3 8B Vision Projector",
        canonicalFilename: "Ministral-3-8B-Instruct-2512-BF16-mmproj.gguf",
        alternateFilenames: [
            "Ministral-3-8B-Instruct-2512-BF16-mmproj.gguf"
        ],
        downloadURL: URL(string: "https://huggingface.co/mistralai/Ministral-3-8B-Instruct-2512-GGUF/resolve/main/Ministral-3-8B-Instruct-2512-BF16-mmproj.gguf")!,
        approximateBytes: 858_000_000,
        isMMProj: true
    )

    public static let ministral3BWeights = ModelFileSpec(
        id: "ministral3_3b_weights",
        displayName: "Mistral Ministral 3 3B (Grounding Verifier)",
        canonicalFilename: "Ministral-3-3B-Instruct-2512-Q4_K_M.gguf",
        alternateFilenames: [
            "Ministral-3-3B-Instruct-2512-Q4_K_M.gguf"
        ],
        downloadURL: URL(string: "https://huggingface.co/mistralai/Ministral-3-3B-Instruct-2512-GGUF/resolve/main/Ministral-3-3B-Instruct-2512-Q4_K_M.gguf")!,
        approximateBytes: 2_150_000_000,
        isMMProj: false
    )

    public static let ministral3BMMProj = ModelFileSpec(
        id: "ministral3_3b_mmproj",
        displayName: "Mistral Ministral 3 3B Vision Projector",
        canonicalFilename: "Ministral-3-3B-Instruct-2512-BF16-mmproj.gguf",
        alternateFilenames: [
            "Ministral-3-3B-Instruct-2512-BF16-mmproj.gguf"
        ],
        downloadURL: URL(string: "https://huggingface.co/mistralai/Ministral-3-3B-Instruct-2512-GGUF/resolve/main/Ministral-3-3B-Instruct-2512-BF16-mmproj.gguf")!,
        approximateBytes: 842_000_000,
        isMMProj: true
    )

    public static let shieldstralWeights = ModelFileSpec(
        id: "shieldstral_3b_weights",
        displayName: "Mistral Shieldstral 1.0 3B (Safety Guard)",
        canonicalFilename: "Shieldstral-1.0-3B-Q4_K_M.gguf",
        alternateFilenames: [
            "Shieldstral-1.0-3B-Q4_K_M.gguf"
        ],
        downloadURL: URL(string: "https://huggingface.co/mistralai/Shieldstral-1.0-3B-GGUF/resolve/main/Shieldstral-1.0-3B-Q4_K_M.gguf")!,
        approximateBytes: 2_100_000_000,
        isMMProj: false
    )

    public static let graniteWeights = ModelFileSpec(
        id: "granite41_3b_weights",
        displayName: "IBM Granite 4.1 3B (Ambiguity Resolver)",
        canonicalFilename: "granite-4.1-3b-Q4_K_M.gguf",
        alternateFilenames: [
            "granite-4.1-3b-Q4_K_M.gguf"
        ],
        downloadURL: URL(string: "https://huggingface.co/ibm-granite/granite-4.1-3b-GGUF/resolve/main/granite-4.1-3b-Q4_K_M.gguf")!,
        approximateBytes: 2_100_000_000,
        isMMProj: false
    )

    public static let nomicEmbedWeights = ModelFileSpec(
        id: "nomic_embed_v2_moe",
        displayName: "Nomic Embed Text v2 MoE (Memory)",
        canonicalFilename: "nomic-embed-text-v2-moe.Q8_0.gguf",
        alternateFilenames: [
            "nomic-embed-text-v2-moe.Q8_0.gguf"
        ],
        downloadURL: URL(string: "https://huggingface.co/nomic-ai/nomic-embed-text-v2-moe-GGUF/resolve/main/nomic-embed-text-v2-moe.Q8_0.gguf")!,
        approximateBytes: 550_000_000,
        isMMProj: false
    )

    public static let allWesternSpecs: [ModelFileSpec] = [
        gemmaWeights,
        gemmaMMProj,
        gemma2BWeights,
        gemma2BMMProj,
        ministral8BWeights,
        ministral8BMMProj,
        ministral3BWeights,
        ministral3BMMProj,
        shieldstralWeights,
        graniteWeights,
        nomicEmbedWeights
    ]

    public init() {
        self.customModelsDirectory = UserDefaults.standard.string(forKey: Self.customDirDefaultsKey)
        setupSession()
        scanInstalledModels()
    }

    private func setupSession() {
        let bridge = DownloadSessionBridge(owner: self)
        self.downloadDelegate = bridge
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 60
        config.timeoutIntervalForResource = 86_400
        self.urlSession = URLSession(configuration: config, delegate: bridge, delegateQueue: nil)
    }

    public var primaryManagedModelsDirectory: URL {
        if let custom = customModelsDirectory, !custom.isEmpty {
            return URL(fileURLWithPath: custom)
        }
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return appSupport.appendingPathComponent("Markov/models", isDirectory: true)
    }

    public var resumeDataDirectory: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return appSupport.appendingPathComponent("Markov/downloads", isDirectory: true)
    }

    public var searchDirectories: [String] {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        var dirs: [String] = []
        if let custom = customModelsDirectory, !custom.isEmpty {
            dirs.append(custom)
        }
        dirs.append("\(home)/Library/Application Support/Markov/models")
        dirs.append("/var/lib/llm-models")
        dirs.append("\(home)/Models")
        dirs.append("/Users/pavelafonin/Projects/AI/testing-agent-infra/volumes/llm-models")
        dirs.append("\(home)/Library/Application Support/TypeAhead/Models")
        dirs.append("\(home)/.lmstudio/models/nomic-ai/nomic-embed-text-v2-moe-GGUF")
        return dirs
    }

    public func specs(for profile: AgentProfile) -> [ModelFileSpec] {
        switch profile {
        case .coreOnly:
            return []
        case .compactAI:
            return [Self.gemmaWeights, Self.gemmaMMProj]
        case .fullAI:
            return Self.allWesternSpecs
        }
    }

    public func isPackReady(_ profile: AgentProfile) -> Bool {
        switch profile {
        case .coreOnly:
            return true
        case .compactAI:
            return installedFilesBySpecID[Self.gemmaWeights.id] != nil
        case .fullAI:
            return installedFilesBySpecID[Self.gemmaWeights.id] != nil
                && installedFilesBySpecID[Self.ministral8BWeights.id] != nil
                && installedFilesBySpecID[Self.ministral3BWeights.id] != nil
                && installedFilesBySpecID[Self.graniteWeights.id] != nil
                && installedFilesBySpecID[Self.shieldstralWeights.id] != nil
        }
    }

    public func isPackFullyCompleteWithVision(_ profile: AgentProfile) -> Bool {
        let required = specs(for: profile)
        return required.allSatisfy { installedFilesBySpecID[$0.id] != nil }
    }

    public func resolveModelForProfile(_ profile: AgentProfile) -> ResolvedModelPair? {
        switch profile {
        case .coreOnly:
            return nil
        case .compactAI, .fullAI:
            if let gemma = installedFilesBySpecID[Self.gemmaWeights.id] {
                let mmproj = installedFilesBySpecID[Self.gemmaMMProj.id]
                return ResolvedModelPair(
                    modelPath: gemma,
                    mmprojPath: mmproj,
                    sourceDirectory: URL(fileURLWithPath: gemma).deletingLastPathComponent().path
                )
            }
            if let ministral = installedFilesBySpecID[Self.ministral8BWeights.id] {
                let mmproj = installedFilesBySpecID[Self.ministral8BMMProj.id]
                return ResolvedModelPair(
                    modelPath: ministral,
                    mmprojPath: mmproj,
                    sourceDirectory: URL(fileURLWithPath: ministral).deletingLastPathComponent().path
                )
            }
            return nil
        }
    }

    public func scanInstalledModels() {
        var found: [String: String] = [:]
        let allSpecs = Self.allWesternSpecs
        let fm = FileManager.default

        for spec in allSpecs {
            outer: for dir in searchDirectories {
                for candidate in spec.alternateFilenames {
                    let fullPath = (dir as NSString).appendingPathComponent(candidate)
                    let resolved = URL(fileURLWithPath: fullPath).resolvingSymlinksInPath().path
                    if fm.fileExists(atPath: resolved),
                       let attrs = try? fm.attributesOfItem(atPath: resolved),
                       let size = attrs[.size] as? Int64,
                       size > 10_000_000 {
                        found[spec.id] = resolved
                        break outer
                    }
                }
            }
        }
        self.installedFilesBySpecID = found
    }

    public func chooseCustomModelsFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        panel.prompt = "Выбрать папку"
        panel.message = "Выберите папку с локальными GGUF моделями (Gemma 4 / Ministral 3 / Granite 4.1 / Nomic)"
        if panel.runModal() == .OK, let url = panel.url {
            self.customModelsDirectory = url.path
        }
    }

    public func hasSavedResumeData(for profile: AgentProfile) -> Bool {
        let fm = FileManager.default
        for spec in specs(for: profile) {
            let resumeURL = resumeFileURL(for: spec)
            if fm.fileExists(atPath: resumeURL.path) {
                return true
            }
        }
        return false
    }

    private func resumeFileURL(for spec: ModelFileSpec) -> URL {
        resumeDataDirectory.appendingPathComponent("\(spec.id).resume")
    }

    public func startOrResumeDownload(for profile: AgentProfile) {
        guard profile != .coreOnly else { return }
        lastError = nil
        scanInstalledModels()

        let missing = specs(for: profile).filter { installedFilesBySpecID[$0.id] == nil }
        guard !missing.isEmpty else {
            activeDownloadProfile = nil
            isPaused = false
            return
        }

        try? FileManager.default.createDirectory(at: primaryManagedModelsDirectory, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: resumeDataDirectory, withIntermediateDirectories: true)

        activeDownloadProfile = profile
        isPaused = false
        downloadQueue = missing
        startNextInQueue()
    }

    private func startNextInQueue() {
        guard !downloadQueue.isEmpty else {
            activeSpec = nil
            activeDownloadProfile = nil
            currentDownloadingFile = nil
            downloadProgress = 1.0
            downloadSpeedMBps = 0.0
            scanInstalledModels()
            return
        }

        let next = downloadQueue.removeFirst()
        activeSpec = next
        currentDownloadingFile = next.canonicalFilename
        downloadProgress = 0.0
        downloadedBytes = 0
        totalBytes = next.approximateBytes
        downloadSpeedMBps = 0.0
        speedSampleTime = Date()
        speedSampleBytes = 0

        let resumeURL = resumeFileURL(for: next)
        if let resumeData = try? Data(contentsOf: resumeURL), !resumeData.isEmpty {
            try? FileManager.default.removeItem(at: resumeURL)
            let task = urlSession?.downloadTask(withResumeData: resumeData)
            currentTask = task
            task?.resume()
        } else {
            var req = URLRequest(url: next.downloadURL)
            req.setValue("MarkovAgent/0.16.1 (macOS 27.3; arm64)", forHTTPHeaderField: "User-Agent")
            let task = urlSession?.downloadTask(with: req)
            currentTask = task
            task?.resume()
        }
    }

    public func pauseDownload() {
        guard let task = currentTask, let spec = activeSpec else { return }
        let resumeURL = resumeFileURL(for: spec)
        let resumeDir = resumeDataDirectory
        isPaused = true
        downloadSpeedMBps = 0.0
        currentTask = nil

        task.cancel { data in
            if let data, !data.isEmpty {
                try? FileManager.default.createDirectory(at: resumeDir, withIntermediateDirectories: true)
                try? data.write(to: resumeURL, options: .atomic)
            }
        }
    }

    public func cancelDownload() {
        currentTask?.cancel()
        currentTask = nil
        if let profile = activeDownloadProfile {
            for spec in specs(for: profile) {
                try? FileManager.default.removeItem(at: resumeFileURL(for: spec))
            }
        }
        downloadQueue.removeAll()
        activeSpec = nil
        activeDownloadProfile = nil
        isPaused = false
        currentDownloadingFile = nil
        downloadProgress = 0.0
        downloadedBytes = 0
        totalBytes = 0
        downloadSpeedMBps = 0.0
    }

    fileprivate func handleProgress(totalWritten: Int64, totalExpected: Int64) {
        let expected = totalExpected > 0 ? totalExpected : (activeSpec?.approximateBytes ?? 1)
        self.downloadedBytes = totalWritten
        self.totalBytes = expected
        self.downloadProgress = min(max(Double(totalWritten) / Double(max(expected, 1)), 0.0), 1.0)

        let now = Date()
        let dt = now.timeIntervalSince(speedSampleTime)
        if dt >= 0.45 {
            let deltaBytes = max(totalWritten - speedSampleBytes, 0)
            let mbps = (Double(deltaBytes) / 1_048_576.0) / dt
            self.downloadSpeedMBps = (mbps * 10.0).rounded() / 10.0
            self.speedSampleTime = now
            self.speedSampleBytes = totalWritten
        }
    }

    fileprivate func handleFinishedFile(tempURL: URL) {
        guard let spec = activeSpec else { return }
        let destDir = primaryManagedModelsDirectory
        try? FileManager.default.createDirectory(at: destDir, withIntermediateDirectories: true)
        let destURL = destDir.appendingPathComponent(spec.canonicalFilename)

        do {
            if FileManager.default.fileExists(atPath: destURL.path) {
                try FileManager.default.removeItem(at: destURL)
            }
            try FileManager.default.moveItem(at: tempURL, to: destURL)
            try? FileManager.default.removeItem(at: resumeFileURL(for: spec))
            scanInstalledModels()
            startNextInQueue()
        } catch {
            self.lastError = error.localizedDescription
            self.activeDownloadProfile = nil
            self.currentTask = nil
        }
    }

    fileprivate func handleTaskError(_ error: Error) {
        let nsErr = error as NSError
        if nsErr.domain == NSURLErrorDomain && nsErr.code == NSURLErrorCancelled {
            return
        }
        if let resumeData = nsErr.userInfo[NSURLSessionDownloadTaskResumeData] as? Data,
           let spec = activeSpec {
            try? FileManager.default.createDirectory(at: resumeDataDirectory, withIntermediateDirectories: true)
            try? resumeData.write(to: resumeFileURL(for: spec), options: .atomic)
            self.isPaused = true
        }
        self.lastError = nsErr.localizedDescription
        self.downloadSpeedMBps = 0.0
    }
}

private final class DownloadSessionBridge: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    private weak var owner: ModelPackManager?

    init(owner: ModelPackManager) {
        self.owner = owner
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64,
        totalBytesExpectedToWrite: Int64
    ) {
        Task { @MainActor [weak owner] in
            owner?.handleProgress(totalWritten: totalBytesWritten, totalExpected: totalBytesExpectedToWrite)
        }
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didFinishDownloadingTo location: URL
    ) {
        // Move immediately to a safe staging URL before URLSession deletes `location`.
        let stagedURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("markov-dl-\(UUID().uuidString).gguf")
        do {
            try FileManager.default.moveItem(at: location, to: stagedURL)
            Task { @MainActor [weak owner] in
                owner?.handleFinishedFile(tempURL: stagedURL)
            }
        } catch {
            Task { @MainActor [weak owner] in
                owner?.handleTaskError(error)
            }
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let error else { return }
        Task { @MainActor [weak owner] in
            owner?.handleTaskError(error)
        }
    }
}
