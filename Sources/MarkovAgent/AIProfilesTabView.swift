import SwiftUI

public struct AIProfilesTabView: View {
    @Bindable var supervisor: EngineSupervisor
    @State private var showFullAIOOMGuardrail: Bool = false
    @State private var showDeleteModelsConfirmation: Bool = false
    @State private var deletionFeedbackMessage: String?

    public init(supervisor: EngineSupervisor) {
        self.supervisor = supervisor
    }

    private var lang: AppLanguage { supervisor.language }
    private var hw: HardwareSnapshot { supervisor.hardware }
    private var mm: ModelPackManager { supervisor.modelManager }

    public var body: some View {
        ScrollView {
            GlassEffectContainer(spacing: 16) {
                VStack(alignment: .leading, spacing: 16) {
                    // 1. Apple System Settings Storage-style Unified Memory Bar + Free SSD Space Pill
                    unifiedMemoryAndSSDBanner

                    // 2. 3-Column Equal-Height Hardware Tier Grid
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text(
                                L10n.tr(
                                    lang,
                                    ru: "Режим производительности",
                                    en: "Performance Mode"
                                )
                            )
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.secondary)

                            Spacer()

                            Text(
                                L10n.tr(
                                    lang,
                                    ru: "Рекомендуется: \(hw.recommendedProfile.shortTitle(.ru))",
                                    en: "Recommended: \(hw.recommendedProfile.shortTitle(.en))"
                                )
                            )
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(MarkovPalette.emerald)
                        }

                        HStack(alignment: .top, spacing: 10) {
                            ForEach(AgentProfile.allCases) { profile in
                                profileColumnCard(profile)
                            }
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    }

                    // 3. Local AI Models (Apple Metal) Manager
                    modelPackSection
                }
                .padding(20)
            }
        }
        .alert(
            L10n.tr(
                lang,
                ru: "Недостаточно объединённой памяти для Полного ИИ",
                en: "Unified Memory Warning for Full AI"
            ),
            isPresented: $showFullAIOOMGuardrail
        ) {
            Button(L10n.tr(lang, ru: "Выбрать «Компактный ИИ»", en: "Choose 'Compact AI'")) {
                withAnimation(.interactiveSpring(response: 0.28, dampingFraction: 0.85)) {
                    supervisor.selectedProfile = .compactAI
                }
            }
            Button(L10n.tr(lang, ru: "Оставить «Только ядро»", en: "Use 'Core Only'"), role: .cancel) {
                withAnimation(.interactiveSpring(response: 0.28, dampingFraction: 0.85)) {
                    supervisor.selectedProfile = .coreOnly
                }
            }
            Button(L10n.tr(lang, ru: "Всё равно выбрать (36+ ГБ)", en: "Select Full AI Anyway"), role: .destructive) {
                withAnimation(.interactiveSpring(response: 0.28, dampingFraction: 0.85)) {
                    supervisor.selectedProfile = .fullAI
                }
            }
        } message: {
            Text(
                L10n.tr(
                    lang,
                    ru: "На этом Mac установлено \(hw.totalMemoryGB) ГБ памяти. Полный стек из 11 моделей рассчитан на 36+ ГБ и может замедлить macOS и Xcode. Рекомендуем «Только ядро» или «Компактный ИИ».",
                    en: "This Mac has \(hw.totalMemoryGB) GB of unified memory. The full 11-model stack is designed for 36+ GB and may slow down macOS and Xcode. We recommend 'Core Only' or 'Compact AI'."
                )
            )
        }
        .alert(
            L10n.tr(
                lang,
                ru: "Удалить скачанные модели ИИ?",
                en: "Delete Downloaded AI Models?"
            ),
            isPresented: $showDeleteModelsConfirmation
        ) {
            Button(L10n.tr(lang, ru: "Удалить модели", en: "Delete Models"), role: .destructive) {
                let result = mm.deleteManagedDownloadedModels()
                let freedStr = formatBytes(result.freedBytes)
                deletionFeedbackMessage = L10n.tr(
                    lang,
                    ru: "Удалено файлов: \(result.deletedCount) · Освобождено на SSD: \(freedStr)",
                    en: "Deleted \(result.deletedCount) files · Freed on SSD: \(freedStr)"
                )
                supervisor.appendLog(
                    source: .llama,
                    level: .info,
                    message: deletionFeedbackMessage ?? "Скачанные модели удалены"
                )
            }
            Button(L10n.tr(lang, ru: "Отмена", en: "Cancel"), role: .cancel) {}
        } message: {
            Text(
                L10n.tr(
                    lang,
                    ru: "Будут удалены только файлы моделей (.gguf), загруженные Марков Агент в папку ~/Library/Application Support/Markov/models (\(formatBytes(mm.managedDownloadedBytes))). Внешние папки затронуты не будут.",
                    en: "Only model files (.gguf) downloaded by Markov Agent inside ~/Library/Application Support/Markov/models (\(formatBytes(mm.managedDownloadedBytes))) will be removed. External model folders are never touched."
                )
            )
        }
    }

    // MARK: - 1. Unified Memory Gauge + Free SSD Pill

    private var memoryBarColor: Color {
        switch hw.memoryPressure {
        case .normal: return MarkovPalette.blue
        case .moderate: return MarkovPalette.amber
        case .high: return MarkovPalette.red
        }
    }

    private var unifiedMemoryAndSSDBanner: some View {
        let totalMem = max(Double(hw.totalMemoryGB), 1.0)
        let usedRatio = min(max(hw.usedMemoryGB / totalMem, 0.04), 1.0)
        let freeRAM = max(totalMem - hw.usedMemoryGB, 0.0)

        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "memorychip")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(MarkovPalette.blue)

                Text("\(hw.chipName) · \(hw.totalMemoryGB) \(L10n.tr(lang, ru: "ГБ объединённой памяти", en: "GB Unified Memory"))")
                    .font(.system(size: 14, weight: .bold))

                Spacer()

                // Free SSD Space Pill
                HStack(spacing: 6) {
                    Image(systemName: "internaldrive")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(hw.freeDiskSpaceGB > 15 ? MarkovPalette.emerald : MarkovPalette.amber)
                    Text(
                        L10n.tr(
                            lang,
                            ru: "Свободно на SSD: \(String(format: "%.1f", hw.freeDiskSpaceGB)) ГБ",
                            en: "Free on SSD: \(String(format: "%.1f", hw.freeDiskSpaceGB)) GB"
                        )
                    )
                    .font(.system(size: 11.5, weight: .semibold))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .markovGlassCapsule()
            }

            // Apple System Settings Storage-style Segmented Gauge
            GeometryReader { geo in
                let width = max(geo.size.width, 10)
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.secondary.opacity(0.16))
                        .frame(height: 10)

                    Capsule()
                        .fill(memoryBarColor.gradient)
                        .frame(width: max(12, width * usedRatio), height: 10)
                }
            }
            .frame(height: 10)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(
                L10n.tr(
                    lang,
                    ru: "Память ОЗУ: занято \(String(format: "%.1f", hw.usedMemoryGB)) из \(hw.totalMemoryGB) гигабайт",
                    en: "Unified Memory: \(String(format: "%.1f", hw.usedMemoryGB)) of \(hw.totalMemoryGB) gigabytes used"
                )
            )

            HStack(spacing: 16) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(memoryBarColor)
                        .frame(width: 7, height: 7)
                    Text(
                        L10n.tr(
                            lang,
                            ru: "ОЗУ занято: \(String(format: "%.1f", hw.usedMemoryGB)) ГБ (\(hw.memoryPressure.label(lang).lowercased()))",
                            en: "RAM Used: \(String(format: "%.1f", hw.usedMemoryGB)) GB (\(hw.memoryPressure.label(lang)))"
                        )
                    )
                }

                HStack(spacing: 6) {
                    Circle()
                        .fill(Color.secondary.opacity(0.4))
                        .frame(width: 7, height: 7)
                    Text(
                        L10n.tr(
                            lang,
                            ru: "Доступно: \(String(format: "%.1f", freeRAM)) ГБ",
                            en: "Available: \(String(format: "%.1f", freeRAM)) GB"
                        )
                    )
                }

                Spacer()

                Label(
                    hw.llamaServerListening
                        ? L10n.tr(lang, ru: "Metal ИИ-сервер активен", en: "Metal AI Server Active")
                        : (hw.llamaServerPath != nil
                            ? L10n.tr(lang, ru: "Apple Metal готов", en: "Apple Metal Ready")
                            : L10n.tr(lang, ru: "Встроенное ядро", en: "Built-in Core")),
                    systemImage: "sparkles"
                )
                .foregroundStyle(hw.llamaServerListening ? MarkovPalette.emerald : .secondary)
            }
            .font(.system(size: 11.5))
            .foregroundStyle(.secondary)
        }
        .padding(16)
        .markovGlassCard(cornerRadius: 16)
    }

    // MARK: - 2. 3-Column Equal-Height Tier Card

    private func selectProfileWithGuardrail(_ profile: AgentProfile) {
        if profile == .fullAI && hw.totalMemoryGB < 32 && supervisor.selectedProfile != .fullAI {
            showFullAIOOMGuardrail = true
            return
        }
        withAnimation(.interactiveSpring(response: 0.28, dampingFraction: 0.85)) {
            supervisor.selectedProfile = profile
        }
    }

    private func profileColumnCard(_ profile: AgentProfile) -> some View {
        let isSelected = supervisor.selectedProfile == profile
        let isRecommended = hw.recommendedProfile == profile
        let packReady = mm.isPackReady(profile)
        let isMemoryConstrained = (profile == .fullAI && hw.totalMemoryGB < 32)

        return Button {
            selectProfileWithGuardrail(profile)
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center) {
                    Image(systemName: profile.symbolName)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(isSelected ? MarkovPalette.blue : .secondary)

                    Spacer()

                    if isRecommended {
                        Text(L10n.tr(lang, ru: "Рекомендуем", en: "Recommended"))
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(MarkovPalette.emerald)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(MarkovPalette.emerald.opacity(0.14), in: Capsule())
                    }

                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(isSelected ? MarkovPalette.blue : .secondary.opacity(0.7))
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(profile.shortTitle(lang))
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.primary)

                    HStack(spacing: 5) {
                        if isMemoryConstrained {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(.system(size: 10.5))
                                .foregroundStyle(MarkovPalette.amber)
                        }
                        Text(profile.ramTierSubtitle(lang))
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(isMemoryConstrained ? MarkovPalette.amber : .secondary)
                    }
                }

                Text(profile.badgeText(lang))
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(isSelected ? MarkovPalette.blue : .primary.opacity(0.85))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .markovGlassCapsule()

                Text(profile.detailDescription(lang))
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 4)

                Divider()

                HStack(spacing: 5) {
                    Image(systemName: packReady ? "checkmark.circle.fill" : "arrow.down.circle")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(packReady ? MarkovPalette.emerald : .secondary)

                    Text(
                        packReady
                            ? (profile == .coreOnly
                                ? L10n.tr(lang, ru: "Готово сразу", en: "Instant Ready")
                                : L10n.tr(lang, ru: "Модели установлены", en: "Models Installed"))
                            : L10n.tr(lang, ru: "Загрузка по запросу", en: "On-Demand Download")
                    )
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(packReady ? MarkovPalette.emerald : .secondary)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .markovGlassCard(
            cornerRadius: 16,
            tint: isSelected ? MarkovPalette.blue.opacity(0.13) : nil,
            interactive: true
        )
        .overlay {
            if isSelected {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(MarkovPalette.blue.opacity(0.45), lineWidth: 1.2)
            }
        }
        .focusable()
        .focusEffect(cornerRadius: 16)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(profile.shortTitle(lang)), \(profile.ramTierSubtitle(lang)), \(profile.badgeText(lang))")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // MARK: - 3. Local AI Models (Apple Metal) Manager

    @ViewBuilder
    private var modelPackSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Section Header & Folder Action Bar
            HStack(spacing: 8) {
                Label(
                    L10n.tr(lang, ru: "Локальные модели ИИ (Apple Metal)", en: "Local AI Models (Apple Metal)"),
                    systemImage: "square.stack.3d.up.fill"
                )
                .font(.system(size: 13.5, weight: .bold))

                Spacer()

                Button {
                    mm.scanInstalledModels()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(.glass)
                .help(L10n.tr(lang, ru: "Пересканировать модели", en: "Rescan models"))
                .accessibilityLabel(L10n.tr(lang, ru: "Пересканировать установленные модели", en: "Rescan installed models"))

                Button {
                    mm.chooseCustomModelsFolder(language: lang)
                } label: {
                    Label(
                        L10n.tr(lang, ru: "Указать папку…", en: "Choose Folder…"),
                        systemImage: "folder.badge.gearshape"
                    )
                    .font(.system(size: 11.5, weight: .medium))
                    .frame(minHeight: 28)
                }
                .buttonStyle(.glass)

                Button {
                    mm.revealModelsFolderInFinder()
                } label: {
                    Label(
                        L10n.tr(lang, ru: "Показать в Finder", en: "Show in Finder"),
                        systemImage: "folder"
                    )
                    .font(.system(size: 11.5, weight: .medium))
                    .frame(minHeight: 28)
                }
                .buttonStyle(.glass)

                if mm.managedDownloadedCount > 0 {
                    Button(role: .destructive) {
                        showDeleteModelsConfirmation = true
                    } label: {
                        Label(
                            L10n.tr(lang, ru: "Удалить скачанные модели", en: "Delete Downloaded Models"),
                            systemImage: "trash"
                        )
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(MarkovPalette.red)
                        .frame(minHeight: 28)
                    }
                    .buttonStyle(.glass)
                }
            }

            if let customDir = mm.customModelsDirectory {
                HStack(spacing: 8) {
                    Image(systemName: "folder.fill")
                        .foregroundStyle(MarkovPalette.blue)
                    Text("\(L10n.tr(lang, ru: "Папка моделей:", en: "Models folder:")) \(customDir)")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer()
                    Button(L10n.tr(lang, ru: "Сбросить", en: "Reset")) {
                        mm.customModelsDirectory = nil
                    }
                    .font(.system(size: 11, weight: .medium))
                    .buttonStyle(.plain)
                    .foregroundStyle(MarkovPalette.red)
                }
            }

            if let feedback = deletionFeedbackMessage {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(MarkovPalette.emerald)
                    Text(feedback)
                        .font(.system(size: 11.5, weight: .medium))
                    Spacer()
                    Button {
                        deletionFeedbackMessage = nil
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
                .padding(10)
                .markovGlassCard(cornerRadius: 10, tint: MarkovPalette.emerald.opacity(0.08))
            }

            // Active Download Progress Bar (shown across all modes if a download is running)
            if mm.activeDownloadProfile != nil {
                activeDownloadProgressCard
            }

            if supervisor.selectedProfile == .coreOnly {
                // Zero-download Core Only confirmation + Optional 1-Click Compact AI Card
                HStack(spacing: 12) {
                    Image(systemName: "checkmark.shield.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(MarkovPalette.emerald)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(
                            L10n.tr(
                                lang,
                                ru: "В режиме «Только ядро» скачивание моделей не требуется (0 ГБ)",
                                en: "No model downloads required in 'Core Only' mode (0 GB)"
                            )
                        )
                        .font(.system(size: 12.5, weight: .semibold))

                        Text(
                            L10n.tr(
                                lang,
                                ru: "Быстрый алгоритмический движок и автосценарии без загрузки нейросетей — старт за доли секунды и расход менее 300 МБ памяти.",
                                en: "Fast algorithmic engine and automated scenarios without loading neural networks — instant startup using under 300 MB of memory."
                            )
                        )
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .padding(12)
                .markovGlassCard(cornerRadius: 12, tint: MarkovPalette.emerald.opacity(0.08))

                // Optional 1-click Compact AI download card
                optionalOneClickCompactAICard
            } else {
                // 4 Logical Model Groups (or 1 Group for Compact AI)
                let groups = mm.logicalGroups(for: supervisor.selectedProfile)
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(groups) { group in
                        logicalGroupCard(group)
                    }
                }

                // Download CTA if missing files and no active download
                if mm.activeDownloadProfile == nil && !mm.isPackFullyCompleteWithVision(supervisor.selectedProfile) {
                    HStack(spacing: 12) {
                        let hasResume = mm.hasSavedResumeData(for: supervisor.selectedProfile)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(
                                L10n.tr(
                                    lang,
                                    ru: "Прямая загрузка GGUF с автоматической докачкой при обрыве связи",
                                    en: "Direct GGUF download with automatic resume on interruption"
                                )
                            )
                            .font(.system(size: 12, weight: .medium))

                            Text(mm.primaryManagedModelsDirectory.path)
                                .font(.system(size: 10.5, design: .monospaced))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }

                        Spacer()

                        Button {
                            mm.startOrResumeDownload(for: supervisor.selectedProfile)
                        } label: {
                            Label(
                                hasResume
                                    ? L10n.tr(lang, ru: "Продолжить загрузку", en: "Resume Download")
                                    : L10n.tr(lang, ru: "Скачать недостающие модели", en: "Download Missing Models"),
                                systemImage: "arrow.down.circle.fill"
                            )
                            .font(.system(size: 12, weight: .semibold))
                            .frame(minHeight: 28)
                        }
                        .buttonStyle(.glassProminent)
                        .tint(MarkovPalette.blue)
                    }
                    .padding(.top, 4)
                }

                if let err = mm.lastError {
                    Text(err)
                        .font(.system(size: 11.5))
                        .foregroundStyle(MarkovPalette.red)
                }
            }
        }
        .padding(16)
        .markovGlassCard(cornerRadius: 16)
    }

    private var optionalOneClickCompactAICard: some View {
        let compactComplete = mm.isPackFullyCompleteWithVision(.compactAI)

        return HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(MarkovPalette.blue.opacity(0.14))
                    .frame(width: 36, height: 36)
                Image(systemName: "sparkles")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(MarkovPalette.blue)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(
                    compactComplete
                        ? L10n.tr(
                            lang,
                            ru: "Компактный ИИ уже загружен (Gemma 4 E4B · 6.1 ГБ)",
                            en: "Compact AI Already Downloaded (Gemma 4 E4B · 6.1 GB)"
                        )
                        : L10n.tr(
                            lang,
                            ru: "Опционально: Компактный ИИ для визуального понимания экранов",
                            en: "Optional: Compact AI for visual screen understanding"
                        )
                )
                .font(.system(size: 12.5, weight: .semibold))

                Text(
                    L10n.tr(
                        lang,
                        ru: "Мультимодальная модель Google Gemma 4 E4B на Apple Metal для Mac с 16–24 ГБ памяти",
                        en: "Multimodal Google Gemma 4 E4B on Apple Metal for Macs with 16–24 GB memory"
                    )
                )
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
            }

            Spacer()

            Button {
                withAnimation(.interactiveSpring(response: 0.28, dampingFraction: 0.85)) {
                    supervisor.selectedProfile = .compactAI
                }
                if !compactComplete {
                    mm.startOrResumeDownload(for: .compactAI)
                }
            } label: {
                Label(
                    compactComplete
                        ? L10n.tr(lang, ru: "Включить Компактный ИИ", en: "Activate Compact AI")
                        : L10n.tr(lang, ru: "Скачать Компактный ИИ (Gemma 4 E4B · 6.1 ГБ)", en: "Download Compact AI (Gemma 4 E4B · 6.1 GB)"),
                    systemImage: compactComplete ? "checkmark.circle.fill" : "arrow.down.circle.fill"
                )
                .font(.system(size: 11.5, weight: .semibold))
                .frame(minHeight: 28)
            }
            .buttonStyle(.glassProminent)
            .tint(MarkovPalette.blue)
        }
        .padding(12)
        .markovGlassCard(cornerRadius: 12, tint: MarkovPalette.blue.opacity(0.06))
    }

    private func logicalGroupCard(_ group: ModelLogicalGroup) -> some View {
        let installedCount = group.specs.filter { mm.installedFilesBySpecID[$0.id] != nil }.count
        let allReady = installedCount == group.specs.count

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: group.symbolName)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(allReady ? MarkovPalette.emerald : MarkovPalette.blue)

                VStack(alignment: .leading, spacing: 1) {
                    Text(group.title(lang))
                        .font(.system(size: 13, weight: .bold))
                    Text(group.subtitle(lang))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Text("\(installedCount)/\(group.specs.count) · \(formatBytes(group.totalApproximateBytes))")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(allReady ? MarkovPalette.emerald : .secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .markovGlassCapsule()
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                ForEach(group.specs) { spec in
                    let installedPath = mm.installedFilesBySpecID[spec.id]
                    HStack(spacing: 10) {
                        Image(systemName: installedPath != nil ? "checkmark.circle.fill" : "circle.dashed")
                            .font(.system(size: 13))
                            .foregroundStyle(installedPath != nil ? MarkovPalette.emerald : .secondary)

                        VStack(alignment: .leading, spacing: 1) {
                            Text(spec.localizedDisplayName(lang))
                                .font(.system(size: 12, weight: .semibold))
                            Text(installedPath ?? spec.canonicalFilename)
                                .font(.system(size: 10.5, design: .monospaced))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }

                        Spacer()

                        Text(formatBytes(spec.approximateBytes))
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)
                }
            }
        }
        .padding(12)
        .markovGlassCard(cornerRadius: 12)
    }

    private var activeDownloadProgressCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(mm.currentDownloadingFile ?? "GGUF")
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                Spacer()
                if mm.isPaused {
                    Text(L10n.tr(lang, ru: "Приостановлено", en: "Paused"))
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(MarkovPalette.amber)
                } else {
                    Text(
                        L10n.tr(
                            lang,
                            ru: String(format: "%.1f МБ/с", mm.downloadSpeedMBps),
                            en: String(format: "%.1f MB/s", mm.downloadSpeedMBps)
                        )
                    )
                    .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(MarkovPalette.blue)
                }
            }

            ProgressView(value: mm.downloadProgress, total: 1.0)
                .tint(MarkovPalette.indigo)

            HStack {
                Text("\(formatBytes(mm.downloadedBytes)) / \(formatBytes(mm.totalBytes)) (\(Int(mm.downloadProgress * 100))%)")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)

                Spacer()

                if mm.isPaused {
                    Button {
                        if let prof = mm.activeDownloadProfile {
                            mm.startOrResumeDownload(for: prof)
                        }
                    } label: {
                        Text(L10n.tr(lang, ru: "Продолжить", en: "Resume"))
                            .frame(minHeight: 28)
                    }
                    .buttonStyle(.glassProminent)
                    .tint(MarkovPalette.blue)
                } else {
                    Button {
                        mm.pauseDownload()
                    } label: {
                        Text(L10n.tr(lang, ru: "Пауза", en: "Pause"))
                            .frame(minHeight: 28)
                    }
                    .buttonStyle(.glass)
                }

                Button {
                    mm.cancelDownload()
                } label: {
                    Text(L10n.tr(lang, ru: "Отмена", en: "Cancel"))
                        .frame(minHeight: 28)
                }
                .buttonStyle(.glass)
            }
        }
        .padding(12)
        .markovGlassCard(cornerRadius: 12, tint: MarkovPalette.indigo.opacity(0.08))
    }

    private func formatBytes(_ bytes: Int64) -> String {
        let unitGB = L10n.tr(lang, ru: "ГБ", en: "GB")
        let unitMB = L10n.tr(lang, ru: "МБ", en: "MB")
        let gb = Double(bytes) / 1_000_000_000.0
        if gb >= 1.0 {
            return String(format: "%.1f %@", gb, unitGB)
        }
        let mb = Double(bytes) / 1_000_000.0
        return String(format: "%.0f %@", mb, unitMB)
    }
}
