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

    public static let gemmaWeights = ModelFileSpec(
        id: "gemma4_e4b_weights",
        displayName: "Gemma 4 E4B (Q4_K_M)",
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
        displayName: "Gemma 4 E4B Vision Projector (F16)",
        canonicalFilename: "gemma-4-E4B-it-mmproj-F16.gguf",
        alternateFilenames: [
            "gemma-4-E4B-it-mmproj-F16.gguf",
            "gemma-4-E4B-it-mmproj.gguf"
        ],
        downloadURL: URL(string: "https://huggingface.co/unsloth/gemma-4-E4B-it-GGUF/resolve/main/mmproj-F16.gguf")!,
        approximateBytes: 850_000_000,
        isMMProj: true
    )

    public static let qwenWeights = ModelFileSpec(
        id: "qwen35_35b_a3b_weights",
        displayName: "Qwen 3.5 35B-A3B MoE (UD-Q4_K_XL)",
        canonicalFilename: "Qwen3.5-35B-A3B-UD-Q4_K_XL.gguf",
        alternateFilenames: [
            "Qwen3.5-35B-A3B-UD-Q4_K_XL.gguf",
            "Qwen3.5-35B-A3B-Q4_K_M.gguf",
            "Qwen3.6-27B-UD-Q4_K_XL.gguf"
        ],
        downloadURL: URL(string: "https://huggingface.co/unsloth/Qwen3.5-35B-A3B-GGUF/resolve/main/Qwen3.5-35B-A3B-UD-Q4_K_XL.gguf")!,
        approximateBytes: 22_400_000_000,
        isMMProj: false
    )

    public static let qwenMMProj = ModelFileSpec(
        id: "qwen35_35b_a3b_mmproj",
        displayName: "Qwen 3.5 35B-A3B Vision Projector (F16)",
        canonicalFilename: "Qwen3.5-35B-A3B-mmproj-F16.gguf",
        alternateFilenames: [
            "Qwen3.5-35B-A3B-mmproj-F16.gguf",
            "mmproj-F16-qwen36.gguf",
            "Qwen3.5-35B-A3B-mmproj.gguf"
        ],
        downloadURL: URL(string: "https://huggingface.co/unsloth/Qwen3.5-35B-A3B-GGUF/resolve/main/mmproj-F16.gguf")!,
        approximateBytes: 2_100_000_000,
        isMMProj: true
    )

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
        return dirs
    }

    public func specs(for profile: AgentProfile) -> [ModelFileSpec] {
        switch profile {
        case .coreOnly:
            return []
        case .compactAI:
            return [Self.gemmaWeights, Self.gemmaMMProj]
        case .fullAI:
            return [Self.gemmaWeights, Self.gemmaMMProj, Self.qwenWeights, Self.qwenMMProj]
        }
    }

    public func isPackReady(_ profile: AgentProfile) -> Bool {
        switch profile {
        case .coreOnly:
            return true
        case .compactAI:
            return installedFilesBySpecID[Self.gemmaWeights.id] != nil
        case .fullAI:
            return installedFilesBySpecID[Self.qwenWeights.id] != nil
                && installedFilesBySpecID[Self.gemmaWeights.id] != nil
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
        case .compactAI:
            guard let weights = installedFilesBySpecID[Self.gemmaWeights.id] else { return nil }
            let mmproj = installedFilesBySpecID[Self.gemmaMMProj.id]
            return ResolvedModelPair(
                modelPath: weights,
                mmprojPath: mmproj,
                sourceDirectory: URL(fileURLWithPath: weights).deletingLastPathComponent().path
            )
        case .fullAI:
            if let qwen = installedFilesBySpecID[Self.qwenWeights.id] {
                let mmproj = installedFilesBySpecID[Self.qwenMMProj.id]
                return ResolvedModelPair(
                    modelPath: qwen,
                    mmprojPath: mmproj,
                    sourceDirectory: URL(fileURLWithPath: qwen).deletingLastPathComponent().path
                )
            }
            if let gemma = installedFilesBySpecID[Self.gemmaWeights.id] {
                let mmproj = installedFilesBySpecID[Self.gemmaMMProj.id]
                return ResolvedModelPair(
                    modelPath: gemma,
                    mmprojPath: mmproj,
                    sourceDirectory: URL(fileURLWithPath: gemma).deletingLastPathComponent().path
                )
            }
            return nil
        }
    }

    public func scanInstalledModels() {
        var found: [String: String] = [:]
        let allSpecs = [Self.gemmaWeights, Self.gemmaMMProj, Self.qwenWeights, Self.qwenMMProj]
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
        panel.message = "Выберите папку с локальными GGUF моделями (Gemma 4 / Qwen 3.5)"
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
            req.setValue("MarkovAgent/0.16.0 (macOS 27.3; arm64)", forHTTPHeaderField: "User-Agent")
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
