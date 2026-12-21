import SwiftUI
import AppKit

public struct AIProfilesTabView: View {
    @Bindable var supervisor: EngineSupervisor
    @State private var showFullAIOOMGuardrail: Bool = false
    @State private var showDeleteModelsConfirmation: Bool = false
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    public init(supervisor: EngineSupervisor) {
        self.supervisor = supervisor
    }

    private var lang: AppLanguage { supervisor.language }
    private var hw: HardwareSnapshot { supervisor.hardware }
    private var mm: ModelPackManager { supervisor.modelManager }

    private var installedGBString: String {
        let bytes = mm.installedTotalBytes
        if bytes <= 0 { return "0" }
        return String(format: "%.1f", Double(bytes) / 1_000_000_000.0)
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                // 1. RAM & SSD Segmented Gauge Card (`r=12`, exact Screen 03 & 04 match)
                ramAndSSDGaugeCard

                // 2. 3-Column Hardware Tier Selector (`r=12`, exact Screen 03 & 04 match)
                threeColumnTierGrid

                // 3. Active Download Flow Card (Screen 04) OR 4-Group Local Western Models Card (Screen 03)
                if mm.activeDownloadProfile != nil {
                    activeDownloadCard
                }

                localModelsSection
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 18)
        }
        .alert(
            L10n.tr(
                lang,
                ru: "Недостаточно объединённой памяти для режима «Только AI»",
                en: "Unified Memory Guardrail for AI Only Mode"
            ),
            isPresented: $showFullAIOOMGuardrail
        ) {
            Button(L10n.tr(lang, ru: "Выбрать «Компактный AI»", en: "Choose 'Compact AI'")) {
                supervisor.selectedProfile = .compactAI
            }
            Button(L10n.tr(lang, ru: "Оставить «Только ядро»", en: "Keep 'Core Only'"), role: .cancel) {
                supervisor.selectedProfile = .coreOnly
            }
            Button(L10n.tr(lang, ru: "Всё равно включить (36+ ГБ)", en: "Enable Anyway (36+ GB)"), role: .destructive) {
                supervisor.selectedProfile = .fullAI
            }
        } message: {
            Text(
                L10n.tr(
                    lang,
                    ru: "На этом Mac установлено \(hw.totalMemoryGB) ГБ ОЗУ. Полный конвейер из 11 моделей рассчитан на 36+ ГБ и заблокирован по умолчанию для защиты macOS от перегрузки.",
                    en: "This Mac has \(hw.totalMemoryGB) GB RAM. The 11-model pipeline requires 36+ GB and is locked by default to protect macOS from memory pressure."
                )
            )
        }
        .alert(
            L10n.tr(lang, ru: "Очистить скачанные модели?", en: "Clean Downloaded Models?"),
            isPresented: $showDeleteModelsConfirmation
        ) {
            Button(L10n.tr(lang, ru: "Очистить кэш моделей", en: "Delete Downloaded Models"), role: .destructive) {
                let res = mm.deleteManagedDownloadedModels()
                supervisor.appendLog(
                    source: .llama,
                    level: .info,
                    message: "Очищена папка управляемых моделей: удалено файлов \(res.deletedCount)"
                )
            }
            Button(L10n.tr(lang, ru: "Отмена", en: "Cancel"), role: .cancel) {}
        } message: {
            Text(
                L10n.tr(
                    lang,
                    ru: "Будут удалены только файлы .gguf, загруженные приложением в ~/Library/Application Support/Markov/models. Внешние папки моделей не затрагиваются.",
                    en: "Only .gguf files downloaded into ~/Library/Application Support/Markov/models will be removed. External model folders are never touched."
                )
            )
        }
    }

    // MARK: - 1. RAM & SSD Gauge Card (1:1 Figma Screen 03 / 04)

    private var ramAndSSDGaugeCard: some View {
        let totalMem = max(Double(hw.totalMemoryGB), 1.0)
        let metalBufferGB: Double = {
            switch supervisor.selectedProfile {
            case .coreOnly: return 0.0
            case .compactAI: return mm.isPackReady(.compactAI) ? 6.4 : 0.0
            case .fullAI: return mm.isPackReady(.fullAI) ? 18.4 : 0.0
            }
        }()
        let coreGB: Double = 0.28
        let sysGB = max(hw.usedMemoryGB - metalBufferGB - coreGB, 4.0)

        let sysRatio = min(sysGB / totalMem, 0.72)
        let metalRatio = min(metalBufferGB / totalMem, max(0.0, 0.92 - sysRatio))
        let coreRatio = max(0.025, min(coreGB / totalMem, 0.08))

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 12) {
                Text(
                    L10n.tr(
                        lang,
                        ru: "Память \(hw.chipName): \(hw.totalMemoryGB) ГБ ОЗУ",
                        en: "\(hw.chipName) Memory: \(hw.totalMemoryGB) GB RAM"
                    )
                )
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.primary)

                Spacer()

                Text(
                    L10n.tr(
                        lang,
                        ru: "Диск SSD: свободно \(Int(hw.freeDiskSpaceGB)) ГБ · модели занимают \(installedGBString) ГБ",
                        en: "SSD: \(Int(hw.freeDiskSpaceGB)) GB free · models use \(installedGBString) GB"
                    )
                )
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(hw.totalMemoryGB < 32 ? MarkovPalette.successText : .secondary)
            }

            // Multi-segment 8pt memory track
            GeometryReader { geo in
                let w = max(geo.size.width, 20)
                HStack(spacing: 2) {
                    Rectangle()
                        .fill(Color.secondary.opacity(0.55))
                        .frame(width: max(16, w * sysRatio), height: 8)

                    if metalBufferGB > 0 {
                        Rectangle()
                            .fill(MarkovPalette.indigoFill)
                            .frame(width: max(14, w * metalRatio), height: 8)
                    }

                    Rectangle()
                        .fill(MarkovPalette.blueFill)
                        .frame(width: max(10, w * coreRatio), height: 8)

                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(MarkovPalette.badgeNeutralFill)
                .clipShape(Capsule())
            }
            .frame(height: 8)

            // 3-Dot Legend Row
            HStack(spacing: 16) {
                legendDotItem(
                    color: Color.secondary.opacity(0.65),
                    text: L10n.tr(
                        lang,
                        ru: "macOS и Xcode · \(String(format: "%.1f", sysGB)) ГБ ОЗУ",
                        en: "macOS & Xcode · \(String(format: "%.1f", sysGB)) GB RAM"
                    )
                )

                if metalBufferGB > 0 {
                    legendDotItem(
                        color: MarkovPalette.indigoFill,
                        text: L10n.tr(
                            lang,
                            ru: "Буфер активных моделей Metal · \(String(format: "%.1f", metalBufferGB)) ГБ ОЗУ",
                            en: "Active Metal models · \(String(format: "%.1f", metalBufferGB)) GB RAM"
                        )
                    )
                }

                legendDotItem(
                    color: MarkovPalette.blueFill,
                    text: L10n.tr(
                        lang,
                        ru: "Ядро агента · 0.28 ГБ ОЗУ",
                        en: "Agent Core · 0.28 GB RAM"
                    )
                )
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(
            reduceTransparency ? Color(nsColor: .controlBackgroundColor) : MarkovPalette.groupedCardFill,
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(MarkovPalette.cardBorder, lineWidth: 0.75)
        )
    }

    private func legendDotItem(color: Color, text: String) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(color)
                .frame(width: 7, height: 7)
            Text(text)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }

    // MARK: - 2. 3-Column Tier Grid (1:1 Figma Screen 03 & 04)

    private var threeColumnTierGrid: some View {
        HStack(spacing: 10) {
            tierCard(
                profile: .coreOnly,
                title: L10n.tr(lang, ru: "Только ядро", en: "Core Only"),
                subtitle: supervisor.selectedProfile == .coreOnly
                    ? L10n.tr(lang, ru: "От 16 ГБ ОЗУ · Активен", en: "16+ GB RAM · Active")
                    : L10n.tr(lang, ru: "От 16 ГБ ОЗУ", en: "16+ GB RAM"),
                bodyText: L10n.tr(
                    lang,
                    ru: "Быстрый алгоритмический движок и автосценарии без нейросетей.",
                    en: "Fast algorithmic engine and automated scenarios with zero neural nets."
                ),
                footerText: L10n.tr(lang, ru: "0 ГБ на SSD · < 300 МБ ОЗУ", en: "0 GB on SSD · < 300 MB RAM"),
                useIndigoAccent: false,
                isLockedOOM: false
            )

            tierCard(
                profile: .compactAI,
                title: L10n.tr(lang, ru: "Компактный AI", en: "Compact AI"),
                subtitle: mm.activeDownloadProfile == .compactAI
                    ? L10n.tr(lang, ru: "16–24 ГБ ОЗУ · Загрузка \(Int(mm.downloadProgress * 100))%", en: "16–24 GB · Downloading \(Int(mm.downloadProgress * 100))%")
                    : L10n.tr(lang, ru: "16–24 ГБ ОЗУ", en: "16–24 GB RAM"),
                bodyText: L10n.tr(
                    lang,
                    ru: "Одна мультимодальная модель Google Gemma 4 на Metal GPU.",
                    en: "Single multimodal Google Gemma 4 model on Apple Metal GPU."
                ),
                footerText: L10n.tr(lang, ru: "6.1 ГБ на SSD · ~6.8 ГБ ОЗУ", en: "6.1 GB on SSD · ~6.8 GB RAM"),
                useIndigoAccent: false,
                isLockedOOM: false
            )

            let isLocked16 = hw.totalMemoryGB < 32 && supervisor.selectedProfile != .fullAI
            tierCard(
                profile: .fullAI,
                title: L10n.tr(lang, ru: "Только AI · 13 ролей", en: "AI Only · 13 Roles"),
                subtitle: isLocked16
                    ? L10n.tr(lang, ru: "Защита ОЗУ · нужно ≥ 36 ГБ", en: "RAM Guardrail · ≥ 36 GB")
                    : L10n.tr(lang, ru: "36–96+ ГБ · Рекомендуется", en: "36–96+ GB · Recommended"),
                bodyText: isLocked16
                    ? L10n.tr(
                        lang,
                        ru: "Заблокировано на \(hw.totalMemoryGB) ГБ для защиты macOS от перегрузки.",
                        en: "Locked on \(hw.totalMemoryGB) GB to protect macOS from memory pressure."
                    )
                    : L10n.tr(
                        lang,
                        ru: "Полный конвейер 13 ролей в памяти для глубокого тестирования.",
                        en: "Complete 13-role pipeline in unified memory for deep exploration."
                    ),
                footerText: L10n.tr(lang, ru: "24.1 ГБ на SSD · 11 моделей", en: "24.1 GB on SSD · 11 models"),
                useIndigoAccent: true,
                isLockedOOM: isLocked16
            )
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func tierCard(
        profile: AgentProfile,
        title: String,
        subtitle: String,
        bodyText: String,
        footerText: String,
        useIndigoAccent: Bool,
        isLockedOOM: Bool
    ) -> some View {
        let isSelected = (supervisor.selectedProfile == profile)
        let accentText = useIndigoAccent ? MarkovPalette.indigo : MarkovPalette.blueText
        let accentFill = useIndigoAccent ? MarkovPalette.indigoFill : MarkovPalette.blueFill
        let accentTint = useIndigoAccent ? MarkovPalette.indigoTint : MarkovPalette.blueTint
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)

        return Button {
            if isLockedOOM {
                showFullAIOOMGuardrail = true
            } else {
                withAnimation(.interactiveSpring(response: 0.25, dampingFraction: 0.86)) {
                    supervisor.selectedProfile = profile
                }
            }
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .center, spacing: 6) {
                    Text(title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    if isLockedOOM {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(MarkovPalette.amber)
                    } else if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(accentText)
                    } else {
                        Image(systemName: "circle")
                            .font(.system(size: 15, weight: .regular))
                            .foregroundStyle(.tertiary)
                    }
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(subtitle)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(
                            isLockedOOM
                                ? MarkovPalette.amber
                                : (isSelected ? accentText : .secondary)
                        )
                        .lineLimit(1)

                    Text(bodyText)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .lineLimit(3)
                }

                Spacer(minLength: 4)

                Text(footerText)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 126, alignment: .topLeading)
            .background {
                if isSelected {
                    shape.fill(accentTint)
                } else if reduceTransparency {
                    shape.fill(Color(nsColor: .controlBackgroundColor))
                } else {
                    shape.fill(MarkovPalette.groupedCardFill)
                }
            }
            .overlay(
                shape.strokeBorder(
                    isSelected ? accentFill : MarkovPalette.cardBorder,
                    lineWidth: isSelected ? 1.5 : 0.75
                )
            )
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .focusable()
        .focusEffect(cornerRadius: 12)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // MARK: - 3. Active Resumable Download Flow Card (1:1 Figma Screen 04)

    private var activeDownloadCard: some View {
        let pct = Int(mm.downloadProgress * 100)
        let dlGB = String(format: "%.1f", Double(mm.downloadedBytes) / 1_000_000_000.0)
        let totGB = String(format: "%.1f", Double(max(mm.totalBytes, 1)) / 1_000_000_000.0)
        let speedStr = String(format: "%.1f", mm.downloadSpeedMBps)

        return MarkovGroupedSection(
            overline: L10n.tr(
                lang,
                ru: "ЗАГРУЗКА ОПЦИОНАЛЬНОГО ПАКЕТА «\(mm.activeDownloadProfile?.shortTitle(.ru).uppercased() ?? "ИИ")»",
                en: "DOWNLOADING OPTIONAL AI PACKAGE"
            )
        ) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(mm.currentDownloadingFile ?? "gemma-4-E4B-it-Q4_K_M.gguf")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.primary)

                        Text(
                            mm.isPaused
                                ? L10n.tr(lang, ru: "На паузе · загружено \(dlGB) из \(totGB) ГБ (\(pct)%)", en: "Paused · \(dlGB) of \(totGB) GB (\(pct)%)")
                                : L10n.tr(lang, ru: "Загружено \(dlGB) из \(totGB) ГБ (\(pct)%) · \(speedStr) МБ/с", en: "Downloaded \(dlGB) of \(totGB) GB (\(pct)%) · \(speedStr) MB/s")
                        )
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(MarkovPalette.blueText)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    HStack(spacing: 8) {
                        MarkovCapsuleButton(
                            mm.isPaused
                                ? L10n.tr(lang, ru: "Продолжить", en: "Resume")
                                : L10n.tr(lang, ru: "Пауза", en: "Pause"),
                            role: .regular
                        ) {
                            if mm.isPaused, let prof = mm.activeDownloadProfile {
                                mm.startOrResumeDownload(for: prof)
                            } else {
                                mm.pauseDownload()
                            }
                        }

                        MarkovCapsuleButton(
                            L10n.tr(lang, ru: "Отмена", en: "Cancel"),
                            role: .subtleDanger
                        ) {
                            mm.cancelDownload()
                        }
                    }
                }

                GeometryReader { geo in
                    let w = max(geo.size.width, 20)
                    ZStack(alignment: .leading) {
                        Capsule().fill(MarkovPalette.badgeNeutralFill)
                        Capsule()
                            .fill(MarkovPalette.blueFill)
                            .frame(width: max(12, w * mm.downloadProgress))
                    }
                }
                .frame(height: 8)

                Text(
                    L10n.tr(
                        lang,
                        ru: "Во время скачивания режим «Только ядро» продолжает работать без ограничений. При обрыве связи закачка продолжится с того же места.",
                        en: "Core Only mode remains fully operational while downloading. Interrupted downloads resume automatically."
                    )
                )
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
        }
    }

    // MARK: - 4. Local Western Models Card (1:1 Figma Screen 03)

    private struct DisplayModelRow: Identifiable {
        let id: String
        let titleRU: String
        let titleEN: String
        let subRU: String
        let subEN: String
        let specs: [ModelFileSpec]
        let downloadTargetProfile: AgentProfile
    }

    private var canonicalFourRows: [DisplayModelRow] {
        [
            DisplayModelRow(
                id: "gemma4",
                titleRU: "Google Gemma 4 E4B + E2B Vision (4 файла)",
                titleEN: "Google Gemma 4 E4B + E2B Vision (4 files)",
                subRU: "Планирование шагов, оценка результата и рефлексия · 10.4 ГБ на SSD",
                subEN: "Step planning, reward critic & reflection · 10.4 GB on SSD",
                specs: [ModelPackManager.gemmaWeights, ModelPackManager.gemmaMMProj, ModelPackManager.gemma2BWeights, ModelPackManager.gemma2BMMProj],
                downloadTargetProfile: .compactAI
            ),
            DisplayModelRow(
                id: "ministral3",
                titleRU: "Mistral Ministral 3 8B + 3B Vision (4 файла)",
                titleEN: "Mistral Ministral 3 8B + 3B Vision (4 files)",
                subRU: "Визуальное наведение на элементы экрана и проверка нажатий · 9.0 ГБ на SSD",
                subEN: "Visual UI element grounding & tap verification · 9.0 GB on SSD",
                specs: [ModelPackManager.ministral8BWeights, ModelPackManager.ministral8BMMProj, ModelPackManager.ministral3BWeights, ModelPackManager.ministral3BMMProj],
                downloadTargetProfile: .fullAI
            ),
            DisplayModelRow(
                id: "shield_granite",
                titleRU: "Mistral Shieldstral 1.0 3B & IBM Granite 4.1 3B (2 файла)",
                titleEN: "Mistral Shieldstral 1.0 3B & IBM Granite 4.1 3B (2 files)",
                subRU: "Контроль безопасности действий и уточнение целей · 4.2 ГБ на SSD",
                subEN: "Action safety guardrails & goal ambiguity resolution · 4.2 GB on SSD",
                specs: [ModelPackManager.shieldstralWeights, ModelPackManager.graniteWeights],
                downloadTargetProfile: .fullAI
            ),
            DisplayModelRow(
                id: "nomic",
                titleRU: "Nomic Embed Text v2 MoE (1 файл)",
                titleEN: "Nomic Embed Text v2 MoE (1 file)",
                subRU: "Векторная память пройденных экранов и сценариев · 0.55 ГБ на SSD",
                subEN: "Vector memory of discovered screens & scenarios · 0.55 GB on SSD",
                specs: [ModelPackManager.nomicEmbedWeights],
                downloadTargetProfile: .fullAI
            )
        ]
    }

    private var localModelsSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Header Overline + Storage Action Capsules (`Папка с моделями…`, `Очистить X ГБ`)
            HStack(alignment: .center, spacing: 10) {
                Text(L10n.tr(lang, ru: "ЛОКАЛЬНЫЕ МОДЕЛИ ИИ (APPLE METAL · GGUF)", en: "LOCAL AI MODELS (APPLE METAL · GGUF)"))
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(0.6)
                    .foregroundStyle(.tertiary)

                Spacer()

                Menu {
                    Button {
                        mm.revealModelsFolderInFinder()
                    } label: {
                        Label(L10n.tr(lang, ru: "Показать в Finder", en: "Show in Finder"), systemImage: "folder")
                    }
                    Button {
                        mm.chooseCustomModelsFolder(language: lang)
                    } label: {
                        Label(L10n.tr(lang, ru: "Выбрать папку с моделями…", en: "Choose Models Folder…"), systemImage: "folder.badge.gearshape")
                    }
                    Button {
                        mm.scanInstalledModels()
                    } label: {
                        Label(L10n.tr(lang, ru: "Пересканировать веса GGUF", en: "Rescan GGUF Weights"), systemImage: "arrow.clockwise")
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "folder")
                            .font(.system(size: 10.5, weight: .medium))
                        Text(L10n.tr(lang, ru: "Папка с моделями…", en: "Models Folder…"))
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 10)
                    .frame(height: 24)
                    .background(MarkovPalette.badgeNeutralFill, in: Capsule())
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()

                Button {
                    showDeleteModelsConfirmation = true
                } label: {
                    Text(
                        L10n.tr(
                            lang,
                            ru: "Очистить \(installedGBString) ГБ",
                            en: "Clean \(installedGBString) GB"
                        )
                    )
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(MarkovPalette.dangerText)
                    .padding(.horizontal, 10)
                    .frame(height: 24)
                    .background(MarkovPalette.badgeNeutralFill, in: Capsule())
                }
                .buttonStyle(.plain)
            }

            // 4-Row Grouped Card
            MarkovGroupedSection {
                let rows = canonicalFourRows
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                    let installedCount = row.specs.filter { mm.installedFilesBySpecID[$0.id] != nil }.count
                    let isAllReady = (installedCount == row.specs.count)

                    MarkovFormRow(
                        title: lang == .ru ? row.titleRU : row.titleEN,
                        subtitle: lang == .ru ? row.subRU : row.subEN,
                        showDivider: index < rows.count - 1
                    ) {
                        if isAllReady {
                            Text(L10n.tr(lang, ru: "Готово · Metal", en: "Ready · Metal"))
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(MarkovPalette.successText)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(MarkovPalette.successTint, in: Capsule())
                        } else {
                            MarkovCapsuleButton(
                                L10n.tr(lang, ru: "Скачать", en: "Download"),
                                icon: "arrow.down.circle",
                                role: .blueAction,
                                isDisabled: mm.activeDownloadProfile != nil
                            ) {
                                mm.startOrResumeDownload(for: row.downloadTargetProfile)
                            }
                        }
                    }
                }
            }
        }
    }
}
