import Foundation
import AppKit

public struct ModelFileSpec: Identifiable, Sendable {
    public let id: String
    public let modelTitle: String
    public let roleTitleRU: String
    public let roleTitleEN: String
    public let canonicalFilename: String
    public let alternateFilenames: [String]
    public let downloadURL: URL
    public let approximateBytes: Int64
    public let isMMProj: Bool

    public var displayName: String {
        "\(modelTitle) (\(roleTitleEN))"
    }

    public func localizedDisplayName(_ lang: AppLanguage) -> String {
        let role = (lang == .ru) ? roleTitleRU : roleTitleEN
        return "\(modelTitle) — \(role)"
    }

    public func localizedRole(_ lang: AppLanguage) -> String {
        lang == .ru ? roleTitleRU : roleTitleEN
    }
}

public struct ModelLogicalGroup: Identifiable, Sendable {
    public let id: String
    public let titleRU: String
    public let titleEN: String
    public let subtitleRU: String
    public let subtitleEN: String
    public let symbolName: String
    public let specs: [ModelFileSpec]

    public func title(_ lang: AppLanguage) -> String {
        lang == .ru ? titleRU : titleEN
    }

    public func subtitle(_ lang: AppLanguage) -> String {
        lang == .ru ? subtitleRU : subtitleEN
    }

    public var totalApproximateBytes: Int64 {
        specs.reduce(0) { $0 + $1.approximateBytes }
    }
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
    public var managedDownloadedCount: Int = 0
    public var managedDownloadedBytes: Int64 = 0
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

    // MARK: - Local AI Model Stack (Apple Metal GGUF)

    public static let gemmaWeights = ModelFileSpec(
        id: "gemma4_e4b_weights",
        modelTitle: "Google Gemma 4 E4B",
        roleTitleRU: "Планировщик и критик",
        roleTitleEN: "Planner & Critic",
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
        modelTitle: "Google Gemma 4 E4B Vision",
        roleTitleRU: "Визуальный проектор",
        roleTitleEN: "Vision Projector",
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
        modelTitle: "Google Gemma 4 E2B",
        roleTitleRU: "Рефлексия",
        roleTitleEN: "Reflection",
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
        modelTitle: "Google Gemma 4 E2B Vision",
        roleTitleRU: "Визуальный проектор",
        roleTitleEN: "Vision Projector",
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
        modelTitle: "Mistral Ministral 3 8B",
        roleTitleRU: "Наведение на элементы",
        roleTitleEN: "UI Grounder",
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
        modelTitle: "Mistral Ministral 3 8B Vision",
        roleTitleRU: "Визуальный проектор",
        roleTitleEN: "Vision Projector",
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
        modelTitle: "Mistral Ministral 3 3B",
        roleTitleRU: "Проверка наведения",
        roleTitleEN: "Grounding Verifier",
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
        modelTitle: "Mistral Ministral 3 3B Vision",
        roleTitleRU: "Визуальный проектор",
        roleTitleEN: "Vision Projector",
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
        modelTitle: "Mistral Shieldstral 1.0 3B",
        roleTitleRU: "Контроль безопасности",
        roleTitleEN: "Safety Guard",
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
        modelTitle: "IBM Granite 4.1 3B",
        roleTitleRU: "Разрешение неоднозначностей",
        roleTitleEN: "Ambiguity Resolver",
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
        modelTitle: "Nomic Embed Text v2 MoE",
        roleTitleRU: "Долговременная память",
        roleTitleEN: "Long-Term Memory",
        canonicalFilename: "nomic-embed-text-v2-moe.Q8_0.gguf",
        alternateFilenames: [
            "nomic-embed-text-v2-moe.Q8_0.gguf"
        ],
        downloadURL: URL(string: "https://huggingface.co/nomic-ai/nomic-embed-text-v2-moe-GGUF/resolve/main/nomic-embed-text-v2-moe.Q8_0.gguf")!,
        approximateBytes: 550_000_000,
        isMMProj: false
    )

    public static let allModelSpecs: [ModelFileSpec] = [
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

    public func logicalGroups(for profile: AgentProfile) -> [ModelLogicalGroup] {
        switch profile {
        case .coreOnly:
            return []
        case .compactAI:
            return [
                ModelLogicalGroup(
                    id: "gemma4_compact",
                    titleRU: "Google Gemma 4",
                    titleEN: "Google Gemma 4",
                    subtitleRU: "Планировщик, критик и мультимодальное зрение",
                    subtitleEN: "Planner, critic & multimodal vision",
                    symbolName: "sparkles",
                    specs: [Self.gemmaWeights, Self.gemmaMMProj]
                )
            ]
        case .fullAI:
            return [
                ModelLogicalGroup(
                    id: "group_gemma4",
                    titleRU: "Google Gemma 4",
                    titleEN: "Google Gemma 4",
                    subtitleRU: "Планировщик, критик и рефлексия с визуальными проекторами",
                    subtitleEN: "Planner, critic & reflection with vision projectors",
                    symbolName: "sparkles",
                    specs: [Self.gemmaWeights, Self.gemmaMMProj, Self.gemma2BWeights, Self.gemma2BMMProj]
                ),
                ModelLogicalGroup(
                    id: "group_ministral3",
                    titleRU: "Mistral Ministral 3",
                    titleEN: "Mistral Ministral 3",
                    subtitleRU: "Точное визуальное наведение на элементы и верификация",
                    subtitleEN: "High-precision UI grounding & verification",
                    symbolName: "viewfinder",
                    specs: [Self.ministral8BWeights, Self.ministral8BMMProj, Self.ministral3BWeights, Self.ministral3BMMProj]
                ),
                ModelLogicalGroup(
                    id: "group_safety_ambiguity",
                    titleRU: "Shieldstral & IBM Granite 4.1",
                    titleEN: "Shieldstral & IBM Granite 4.1",
                    subtitleRU: "Контроль безопасности действий и разрешение неоднозначностей",
                    subtitleEN: "Action safety guardrails & ambiguity resolution",
                    symbolName: "checkmark.shield",
                    specs: [Self.shieldstralWeights, Self.graniteWeights]
                ),
                ModelLogicalGroup(
                    id: "group_nomic",
                    titleRU: "Nomic Embed v2",
                    titleEN: "Nomic Embed v2",
                    subtitleRU: "Векторная долговременная память исследованных экранов",
                    subtitleEN: "Vector long-term memory for discovered screens",
                    symbolName: "memorychip",
                    specs: [Self.nomicEmbedWeights]
                )
            ]
        }
    }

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

    /// Strict managed Application Support directory (`~/Library/Application Support/Markov/models`).
    public var defaultAppSupportModelsDirectory: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return appSupport.appendingPathComponent("Markov/models", isDirectory: true)
    }

    public var primaryManagedModelsDirectory: URL {
        if let custom = customModelsDirectory, !custom.isEmpty {
            return URL(fileURLWithPath: custom)
        }
        return defaultAppSupportModelsDirectory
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
        dirs.append("\(home)/Library/Application Support/MarkovAgent/models")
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
            return Self.allModelSpecs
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

    public struct RouterPresetEntry: Sendable {
        public let presetID: String
        public let modelPath: String
        public let mmprojPath: String?
        public let ctxSize: Int
        public let embeddings: Bool
        public let isAliasSlot: Bool
    }

    /// Number of distinct primary Western GGUF role models installed on disk.
    public var installedRoleModelsCount: Int {
        let primaryIDs = [
            Self.gemmaWeights.id,
            Self.gemma2BWeights.id,
            Self.ministral8BWeights.id,
            Self.ministral3BWeights.id,
            Self.shieldstralWeights.id,
            Self.graniteWeights.id,
            Self.nomicEmbedWeights.id
        ]
        return primaryIDs.filter { installedFilesBySpecID[$0] != nil }.count
    }

    private func locatePreferredFile(candidates: [String]) -> String? {
        let fm = FileManager.default
        for dir in searchDirectories {
            for candidate in candidates {
                let fullPath = (dir as NSString).appendingPathComponent(candidate)
                let resolved = URL(fileURLWithPath: fullPath).resolvingSymlinksInPath().path
                if fm.fileExists(atPath: resolved),
                   let attrs = try? fm.attributesOfItem(atPath: resolved),
                   let size = attrs[.size] as? Int64,
                   size > 10_000_000 {
                    return resolved
                }
            }
        }
        return nil
    }

    /// Build the ordered Western GGUF router preset entries available on disk.
    public func resolvedRouterEntries() -> [RouterPresetEntry] {
        var entries: [RouterPresetEntry] = []

        if let gemma4 = installedFilesBySpecID[Self.gemmaWeights.id] {
            entries.append(
                RouterPresetEntry(
                    presetID: "gemma-4-e4b",
                    modelPath: gemma4,
                    mmprojPath: installedFilesBySpecID[Self.gemmaMMProj.id],
                    ctxSize: 32768,
                    embeddings: false,
                    isAliasSlot: false
                )
            )
            let criticPath = locatePreferredFile(
                candidates: ["gemma-4-E4B_q4_0-it.gguf", "gemma-4-E4B-it-Q4_K_M.gguf"]
            ) ?? gemma4
            entries.append(
                RouterPresetEntry(
                    presetID: "gemma-4-e4b-critic",
                    modelPath: criticPath,
                    mmprojPath: nil,
                    ctxSize: 16384,
                    embeddings: false,
                    isAliasSlot: true
                )
            )
        }

        if let gemma2b = installedFilesBySpecID[Self.gemma2BWeights.id] {
            entries.append(
                RouterPresetEntry(
                    presetID: "gemma-4-e2b",
                    modelPath: gemma2b,
                    mmprojPath: installedFilesBySpecID[Self.gemma2BMMProj.id],
                    ctxSize: 16384,
                    embeddings: false,
                    isAliasSlot: false
                )
            )
        }

        if let ministral8b = installedFilesBySpecID[Self.ministral8BWeights.id] {
            entries.append(
                RouterPresetEntry(
                    presetID: "ministral-3-8b-2512",
                    modelPath: ministral8b,
                    mmprojPath: installedFilesBySpecID[Self.ministral8BMMProj.id],
                    ctxSize: 16384,
                    embeddings: false,
                    isAliasSlot: false
                )
            )
        }

        if let ministral3b = installedFilesBySpecID[Self.ministral3BWeights.id] {
            entries.append(
                RouterPresetEntry(
                    presetID: "ministral-3-3b-2512",
                    modelPath: ministral3b,
                    mmprojPath: installedFilesBySpecID[Self.ministral3BMMProj.id],
                    ctxSize: 16384,
                    embeddings: false,
                    isAliasSlot: false
                )
            )
        }

        if let shieldstral = installedFilesBySpecID[Self.shieldstralWeights.id] {
            entries.append(
                RouterPresetEntry(
                    presetID: "shieldstral-1.0-3b",
                    modelPath: shieldstral,
                    mmprojPath: nil,
                    ctxSize: 8192,
                    embeddings: false,
                    isAliasSlot: false
                )
            )
        }

        if let granite = installedFilesBySpecID[Self.graniteWeights.id] {
            entries.append(
                RouterPresetEntry(
                    presetID: "granite-4.1-3b",
                    modelPath: granite,
                    mmprojPath: nil,
                    ctxSize: 16384,
                    embeddings: false,
                    isAliasSlot: false
                )
            )
        }

        if let nomic = installedFilesBySpecID[Self.nomicEmbedWeights.id] {
            entries.append(
                RouterPresetEntry(
                    presetID: "nomic-embed-text-v2-moe",
                    modelPath: nomic,
                    mmprojPath: nil,
                    ctxSize: 8192,
                    embeddings: true,
                    isAliasSlot: false
                )
            )
        }

        return entries
    }

    /// Write a `llama-server --models-preset` INI file for all discovered Western GGUF models.
    @discardableResult
    public func writeModelsPresetINI(to destinationURL: URL) throws -> [RouterPresetEntry] {
        scanInstalledModels()
        let entries = resolvedRouterEntries()
        try FileManager.default.createDirectory(
            at: destinationURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )

        var lines: [String] = [
            "version = 1",
            "",
            "[*]",
            "flash-attn = on",
            "cache-reuse = 256",
            "cache-type-k = q8_0",
            "cache-type-v = q8_0",
            "jinja = true",
            ""
        ]

        for entry in entries {
            lines.append("[\(entry.presetID)]")
            lines.append("model = \(entry.modelPath)")
            if let mmproj = entry.mmprojPath {
                lines.append("mmproj = \(mmproj)")
            }
            lines.append("ctx-size = \(entry.ctxSize)")
            if entry.embeddings {
                lines.append("embeddings = true")
            }
            lines.append("")
        }

        let iniContent = lines.joined(separator: "\n")
        try iniContent.write(to: destinationURL, atomically: true, encoding: .utf8)
        return entries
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

    public var installedTotalBytes: Int64 {
        let fm = FileManager.default
        var sum: Int64 = 0
        for (specID, path) in installedFilesBySpecID {
            if let attrs = try? fm.attributesOfItem(atPath: path),
               let sz = attrs[.size] as? Int64 {
                sum += sz
            } else if let spec = Self.allModelSpecs.first(where: { $0.id == specID }) {
                sum += spec.approximateBytes
            }
        }
        return sum
    }

    public func scanInstalledModels() {
        var found: [String: String] = [:]
        let allSpecs = Self.allModelSpecs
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
        refreshManagedFolderUsage()
    }

    public func refreshManagedFolderUsage() {
        let fm = FileManager.default
        let managedDir = defaultAppSupportModelsDirectory
        guard let items = try? fm.contentsOfDirectory(
            at: managedDir,
            includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else {
            managedDownloadedCount = 0
            managedDownloadedBytes = 0
            return
        }

        var count = 0
        var bytes: Int64 = 0
        for url in items where url.pathExtension.lowercased() == "gguf" {
            if let vals = try? url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey]),
               vals.isRegularFile == true {
                count += 1
                bytes += Int64(vals.fileSize ?? 0)
            }
        }
        managedDownloadedCount = count
        managedDownloadedBytes = bytes
    }

    /// Safely deletes ONLY model files inside the managed `~/Library/Application Support/Markov/models`
    /// and partial resume chunks inside `~/Library/Application Support/Markov/downloads`.
    @discardableResult
    public func deleteManagedDownloadedModels() -> (deletedCount: Int, freedBytes: Int64) {
        if activeDownloadProfile != nil {
            cancelDownload()
        }

        let fm = FileManager.default
        let managedDir = defaultAppSupportModelsDirectory
        var deleted = 0
        var freed: Int64 = 0

        if let items = try? fm.contentsOfDirectory(
            at: managedDir,
            includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) {
            for url in items where url.pathExtension.lowercased() == "gguf" {
                let size = Int64((try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
                if (try? fm.removeItem(at: url)) != nil {
                    deleted += 1
                    freed += size
                }
            }
        }

        if let resumeItems = try? fm.contentsOfDirectory(at: resumeDataDirectory, includingPropertiesForKeys: nil) {
            for url in resumeItems {
                try? fm.removeItem(at: url)
            }
        }

        scanInstalledModels()
        return (deleted, freed)
    }

    public func chooseCustomModelsFolder(language: AppLanguage = .ru) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        panel.prompt = L10n.tr(language, ru: "Выбрать папку", en: "Select Folder")
        panel.message = L10n.tr(
            language,
            ru: "Выберите папку с локальными моделями ИИ в формате GGUF",
            en: "Choose a folder containing local GGUF AI model files"
        )
        if panel.runModal() == .OK, let url = panel.url {
            self.customModelsDirectory = url.path
        }
    }

    public func revealModelsFolderInFinder() {
        let targetDir = primaryManagedModelsDirectory
        try? FileManager.default.createDirectory(at: targetDir, withIntermediateDirectories: true)
        NSWorkspace.shared.open(targetDir)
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
            req.setValue("MarkovAgent/0.16.2 (macOS 27.3; arm64)", forHTTPHeaderField: "User-Agent")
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
