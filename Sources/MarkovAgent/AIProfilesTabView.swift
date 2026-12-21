import SwiftUI
import AppKit

public struct AIProfilesTabView: View {
    @Bindable var supervisor: EngineSupervisor
    @State private var activeModal: ModelsModal? = nil
    @State private var pendingInstallProfile: AgentProfile? = nil

    private enum ModelsModal: Identifiable {
        case oomGuardrail
        case deleteModelsConfirm
        case inspectGroupFiles(DisplayModelGroup)
        case cancelDownloadConfirm

        var id: String {
            switch self {
            case .oomGuardrail: return "oomGuardrail"
            case .deleteModelsConfirm: return "deleteModelsConfirm"
            case .inspectGroupFiles(let g): return "inspect_\(g.id)"
            case .cancelDownloadConfirm: return "cancelDownloadConfirm"
            }
        }
    }

    fileprivate struct DisplayModelGroup: Identifiable {
        let id: String
        let title: String
        let sizeRU: String
        let sizeEN: String
        let specs: [ModelFileSpec]
        let targetProfile: AgentProfile
    }

    public init(supervisor: EngineSupervisor) {
        self.supervisor = supervisor
    }

    private var lang: AppLanguage { supervisor.language }
    private var hw: HardwareSnapshot { supervisor.hardware }
    private var mm: ModelPackManager { supervisor.modelManager }

    private var installedGBDouble: Double {
        Double(mm.installedTotalBytes) / 1_000_000_000.0
    }

    private var installedGBFormatted: String {
        let gb = installedGBDouble
        if gb <= 0.04 { return "0" }
        return L10n.formatDecimal(gb, decimals: 1, lang: lang)
    }

    private var canonicalGroups: [DisplayModelGroup] {
        [
            DisplayModelGroup(
                id: "gemma4",
                title: "Gemma 4 E4B + E2B Vision",
                sizeRU: "10,4 ГБ · 4 файла",
                sizeEN: "10.4 GB · 4 files",
                specs: [
                    ModelPackManager.gemmaWeights,
                    ModelPackManager.gemmaMMProj,
                    ModelPackManager.gemma2BWeights,
                    ModelPackManager.gemma2BMMProj
                ],
                targetProfile: .compactAI
            ),
            DisplayModelGroup(
                id: "ministral3",
                title: "Ministral 3 8B + 3B Vision",
                sizeRU: "9 ГБ · 4 файла",
                sizeEN: "9 GB · 4 files",
                specs: [
                    ModelPackManager.ministral8BWeights,
                    ModelPackManager.ministral8BMMProj,
                    ModelPackManager.ministral3BWeights,
                    ModelPackManager.ministral3BMMProj
                ],
                targetProfile: .fullAI
            ),
            DisplayModelGroup(
                id: "shield_granite",
                title: "Shieldstral 1.0 + Granite 4.1",
                sizeRU: "4,2 ГБ · 2 файла",
                sizeEN: "4.2 GB · 2 files",
                specs: [
                    ModelPackManager.shieldstralWeights,
                    ModelPackManager.graniteWeights
                ],
                targetProfile: .fullAI
            ),
            DisplayModelGroup(
                id: "nomic",
                title: "Nomic Embed Text v2 MoE",
                sizeRU: "0,5 ГБ · 1 файл",
                sizeEN: "0.5 GB · 1 file",
                specs: [ModelPackManager.nomicEmbedWeights],
                targetProfile: .fullAI
            )
        ]
    }

    public var body: some View {
        ZStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    // 1. Mac Memory & SSD Bar Card (`3.01`)
                    memoryResourceCard

                    // 2. 3-Column Mode Cards (`3.01` / `3.02`, 147pt height)
                    threeColumnModeSelector

                    // 3. Active Download Card (`3.08`) OR Install Prompt Card (`3.07`) OR Empty Models Card (`3.20`) OR Local Models List (`3.01`)
                    if mm.activeDownloadProfile != nil {
                        activeDownloadProgressCard
                    } else if let pending = pendingInstallProfile, !mm.isPackReady(pending) {
                        installPackagePromptCard(for: pending)
                    }

                    if mm.installedFilesBySpecID.isEmpty && mm.activeDownloadProfile == nil {
                        emptyModelsCard
                    } else {
                        localModelsSection
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 18)
            }

            if let modal = activeModal {
                modalView(for: modal)
            }
        }
    }

    // MARK: - `3.20` Empty Models Card (`Локальных моделей нет`)

    private var emptyModelsCard: some View {
        MarkovCardSurface(horizontalPadding: 16, verticalPadding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.tr(lang, ru: "Локальных моделей нет", en: "No local models installed"))
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(MarkovPalette.ink)

                    Text(
                        L10n.tr(
                            lang,
                            ru: "Режим «Только ядро» уже доступен. Установка модели не прерывает текущие задачи.",
                            en: "“Core Only” mode is already ready. Installing models does not interrupt running tasks."
                        )
                    )
                    .font(.system(size: 12))
                    .foregroundStyle(MarkovPalette.sub)
                    .fixedSize(horizontal: false, vertical: true)
                }

                HStack(spacing: 8) {
                    MarkovCapsuleButton(
                        L10n.tr(lang, ru: "Скачать 6,1 ГБ", en: "Download 6.1 GB"),
                        role: .primary
                    ) {
                        mm.startOrResumeDownload(for: .compactAI)
                    }

                    if mm.customModelsDirectory != nil {
                        MarkovCapsuleButton(
                            L10n.tr(lang, ru: "Показать в Finder", en: "Show in Finder"),
                            role: .secondary
                        ) {
                            mm.revealModelsFolderInFinder()
                        }
                    }
                }
                .padding(.top, 2)
            }
        }
    }

    // MARK: - 1. Memory Resource Card (`3.01` `Память Mac · 96 ГБ`)

    private var memoryResourceCard: some View {
        let totalMem = max(Double(hw.totalMemoryGB), 1.0)
        let modelsMemGB: Double = {
            switch supervisor.selectedProfile {
            case .coreOnly: return 0.0
            case .compactAI: return mm.isPackReady(.compactAI) ? 6.4 : 0.0
            case .fullAI: return mm.isPackReady(.fullAI) ? 18.4 : 0.0
            }
        }()
        let coreMemGB: Double = 0.28
        let sysMemGB = max(hw.usedMemoryGB - modelsMemGB - coreMemGB, 4.0)
        let freeMemGB = max(0.0, totalMem - (sysMemGB + modelsMemGB + coreMemGB))

        let sysRatio = min(sysMemGB / totalMem, 0.74)
        let modelsRatio = min(modelsMemGB / totalMem, max(0.0, 0.93 - sysRatio))
        let coreRatio = max(0.008, min(coreMemGB / totalMem, 0.05))

        return MarkovCardSurface(horizontalPadding: 16, verticalPadding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Text(
                        L10n.tr(
                            lang,
                            ru: "Память Mac · \(hw.totalMemoryGB) ГБ",
                            en: "Mac Memory · \(hw.totalMemoryGB) GB"
                        )
                    )
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(MarkovPalette.ink)

                    Spacer()

                    Text(
                        L10n.tr(
                            lang,
                            ru: "Свободно \(L10n.formatDecimal(freeMemGB, decimals: 2, lang: .ru)) ГБ    ·    SSD \(Int(hw.freeDiskSpaceGB)) ГБ",
                            en: "Free \(L10n.formatDecimal(freeMemGB, decimals: 2, lang: .en)) GB    ·    SSD \(Int(hw.freeDiskSpaceGB)) GB"
                        )
                    )
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(MarkovPalette.sub)
                }

                // Continuous `9pt` pill progress track (`mac/track`)
                GeometryReader { geo in
                    let w = max(geo.size.width, 20)
                    HStack(spacing: 0) {
                        Rectangle()
                            .fill(MarkovPalette.sysMem)
                            .frame(width: max(12, w * sysRatio), height: 9)

                        if modelsMemGB > 0 {
                            Rectangle()
                                .fill(MarkovPalette.violet)
                                .frame(width: max(10, w * modelsRatio), height: 9)
                        }

                        Rectangle()
                            .fill(MarkovPalette.accent)
                            .frame(width: max(4, w * coreRatio), height: 9)

                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(MarkovPalette.track)
                    .clipShape(Capsule())
                }
                .frame(height: 9)

                // Spaced 3-Dot Legend
                HStack(spacing: 8) {
                    legendItem(
                        color: MarkovPalette.sysMem,
                        text: L10n.tr(
                            lang,
                            ru: "Система и Xcode  \(L10n.formatDecimal(sysMemGB, decimals: 1, lang: .ru)) ГБ",
                            en: "System & Xcode  \(L10n.formatDecimal(sysMemGB, decimals: 1, lang: .en)) GB"
                        )
                    )

                    Spacer(minLength: 8)

                    legendItem(
                        color: MarkovPalette.violet,
                        text: L10n.tr(
                            lang,
                            ru: "Модели  \(modelsMemGB == 0 ? "0" : L10n.formatDecimal(modelsMemGB, decimals: 1, lang: .ru)) ГБ",
                            en: "Models  \(modelsMemGB == 0 ? "0" : L10n.formatDecimal(modelsMemGB, decimals: 1, lang: .en)) GB"
                        )
                    )

                    Spacer(minLength: 8)

                    legendItem(
                        color: MarkovPalette.accent,
                        text: L10n.tr(
                            lang,
                            ru: "Ядро  0,28 ГБ",
                            en: "Core  0.28 GB"
                        )
                    )
                }
            }
        }
    }

    private func legendItem(color: Color, text: String) -> some View {
        HStack(spacing: 7) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
            Text(text)
                .font(.system(size: 12))
                .foregroundStyle(MarkovPalette.sub)
                .lineLimit(1)
        }
    }

    // MARK: - 2. 3-Column Mode Selector (`147pt` height, `r=12`, 1:1 Figma `3.01` & `3.08`)

    private var threeColumnModeSelector: some View {
        let isLockedOOM = hw.totalMemoryGB < 32 && supervisor.selectedProfile != .fullAI

        return HStack(spacing: 10) {
            modeCard(
                profile: .coreOnly,
                isLockedOOM: false
            )

            modeCard(
                profile: .compactAI,
                isLockedOOM: false
            )

            modeCard(
                profile: .fullAI,
                isLockedOOM: isLockedOOM
            )
        }
    }

    private func modeCard(profile: AgentProfile, isLockedOOM: Bool) -> some View {
        let isSelected = (supervisor.selectedProfile == profile)
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)

        let tierSubtitle: String = {
            if isLockedOOM {
                return L10n.tr(lang, ru: "От 36 ГБ · Недоступен", en: "From 36 GB · Locked")
            }
            if isSelected {
                return "\(profile.ramTierSubtitle(lang)) · \(L10n.tr(lang, ru: "Активен", en: "Active"))"
            }
            return profile.ramTierSubtitle(lang)
        }()

        return Button {
            if isLockedOOM {
                activeModal = .oomGuardrail
            } else if profile != .coreOnly && !mm.isPackReady(profile) {
                pendingInstallProfile = profile
            } else {
                pendingInstallProfile = nil
                withAnimation(.interactiveSpring(response: 0.22, dampingFraction: 0.86)) {
                    supervisor.selectedProfile = profile
                }
            }
        } label: {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    Text(profile.title(lang))
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(MarkovPalette.ink)
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    if isLockedOOM {
                        Image(systemName: "lock")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(MarkovPalette.gold)
                    } else if isSelected {
                        Text("✓")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(MarkovPalette.blue)
                            .padding(.horizontal, 10)
                            .frame(height: 20)
                            .background(MarkovPalette.active, in: Capsule())
                    } else {
                        Circle()
                            .strokeBorder(MarkovPalette.sub.opacity(0.85), lineWidth: 1.5)
                            .frame(width: 16, height: 16)
                    }
                }
                .frame(height: 20)

                Text(tierSubtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(
                        isLockedOOM
                            ? MarkovPalette.gold
                            : (isSelected ? MarkovPalette.blue : MarkovPalette.sub)
                    )
                    .lineLimit(1)

                Text(profile.detailDescription(lang))
                    .font(.system(size: 12))
                    .foregroundStyle(MarkovPalette.sub)
                    .fixedSize(horizontal: false, vertical: true)
                    .lineLimit(3)

                Spacer(minLength: 4)

                Text(profile.badgeText(lang))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(MarkovPalette.ink)
                    .lineLimit(1)
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity)
            .frame(height: 147, alignment: .topLeading)
            .background {
                if isSelected {
                    shape.fill(MarkovPalette.active)
                } else {
                    shape.fill(MarkovPalette.card)
                }
            }
            .overlay(
                shape.strokeBorder(
                    isSelected ? MarkovPalette.accent : MarkovPalette.line,
                    lineWidth: isSelected ? 1.6 : 1.0
                )
            )
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .focusEffect(cornerRadius: 12)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // MARK: - 3A. Install Package Card (`3.07 Установка пакета`)

    private func installPackagePromptCard(for profile: AgentProfile) -> some View {
        let neededGB = (profile == .compactAI) ? "6,1" : "24,1"
        let neededGBEN = (profile == .compactAI) ? "6.1" : "24.1"

        return MarkovCardSurface(horizontalPadding: 16, verticalPadding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(
                            L10n.tr(
                                lang,
                                ru: "Установить режим «\(profile.title(.ru))»",
                                en: "Install “\(profile.title(.en))” mode"
                            )
                        )
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(MarkovPalette.ink)

                        Text(
                            L10n.tr(
                                lang,
                                ru: "Нужно \(neededGB) ГБ на SSD · доступно \(Int(hw.freeDiskSpaceGB)) ГБ",
                                en: "Requires \(neededGBEN) GB on SSD · \(Int(hw.freeDiskSpaceGB)) GB available"
                            )
                        )
                        .font(.system(size: 12))
                        .foregroundStyle(MarkovPalette.sub)
                    }

                    Spacer()

                    MarkovCapsuleButton(
                        L10n.tr(lang, ru: "Скачать", en: "Download"),
                        role: .primary
                    ) {
                        mm.startOrResumeDownload(for: profile)
                    }
                }

                MarkovHairlineDivider()

                Text(
                    L10n.tr(
                        lang,
                        ru: "Агент работает в режиме «\(supervisor.selectedProfile.title(.ru))». Новый режим включится после загрузки.",
                        en: "Agent continues running in “\(supervisor.selectedProfile.title(.en))” mode while downloading."
                    )
                )
                .font(.system(size: 12))
                .foregroundStyle(MarkovPalette.sub)
            }
        }
    }

    // MARK: - 3B. Active Download Progress Card (`3.08 Загрузка 62 %`)

    private var activeDownloadProgressCard: some View {
        let pct = Int(mm.downloadProgress * 100)
        let dlGB = L10n.formatDecimal(Double(mm.downloadedBytes) / 1_000_000_000.0, decimals: 1, lang: lang)
        let totGB = L10n.formatDecimal(Double(max(mm.totalBytes, 1)) / 1_000_000_000.0, decimals: 1, lang: lang)
        let speedStr = L10n.formatDecimal(mm.downloadSpeedMBps, decimals: 1, lang: lang)

        return MarkovCardSurface(horizontalPadding: 16, verticalPadding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(
                            L10n.tr(
                                lang,
                                ru: "Загружаем \(mm.currentDownloadingFile ?? "Gemma 4")",
                                en: "Downloading \(mm.currentDownloadingFile ?? "Gemma 4")"
                            )
                        )
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(MarkovPalette.ink)

                        Text(
                            mm.isPaused
                                ? L10n.tr(
                                    lang,
                                    ru: "\(dlGB) из \(totGB) ГБ · \(pct) %  ·  на паузе",
                                    en: "\(dlGB) of \(totGB) GB · \(pct)%  ·  paused"
                                )
                                : L10n.tr(
                                    lang,
                                    ru: "\(dlGB) из \(totGB) ГБ · \(pct) %  ·  \(speedStr) МБ/с",
                                    en: "\(dlGB) of \(totGB) GB · \(pct)%  ·  \(speedStr) MB/s"
                                )
                        )
                        .font(.system(size: 12))
                        .foregroundStyle(MarkovPalette.sub)
                    }

                    Spacer()

                    MarkovCapsuleButton(
                        mm.isPaused
                            ? L10n.tr(lang, ru: "Продолжить", en: "Resume")
                            : L10n.tr(lang, ru: "Пауза", en: "Pause"),
                        role: .primary
                    ) {
                        if mm.isPaused, let prof = mm.activeDownloadProfile {
                            mm.startOrResumeDownload(for: prof)
                        } else {
                            mm.pauseDownload()
                        }
                    }

                    MarkovCapsuleButton(
                        L10n.tr(lang, ru: "Отмена…", en: "Cancel…"),
                        role: .secondary
                    ) {
                        activeModal = .cancelDownloadConfirm
                    }
                }

                GeometryReader { geo in
                    let w = max(geo.size.width, 20)
                    ZStack(alignment: .leading) {
                        Capsule().fill(MarkovPalette.track)
                        Capsule()
                            .fill(MarkovPalette.accent)
                            .frame(width: max(12, w * mm.downloadProgress))
                    }
                }
                .frame(height: 7)

                MarkovHairlineDivider()

                Text(
                    L10n.tr(
                        lang,
                        ru: "Агент работает в режиме «\(supervisor.selectedProfile.title(.ru))». Новый режим включится после вашего подтверждения.",
                        en: "Agent continues in “\(supervisor.selectedProfile.title(.en))” mode until download completes."
                    )
                )
                .font(.system(size: 12))
                .foregroundStyle(MarkovPalette.sub)
            }
        }
    }

    // MARK: - 4. Local Models Section (`3.01` `Локальные модели`)

    private var localModelsSection: some View {
        let installedCount = mm.installedFilesBySpecID.count

        return VStack(alignment: .leading, spacing: 10) {
            MarkovSectionHeader(L10n.tr(lang, ru: "Локальные модели", en: "Local models")) {
                HStack(spacing: 8) {
                    MarkovCapsuleButton(
                        L10n.tr(lang, ru: "Показать в Finder", en: "Show in Finder"),
                        role: .secondary
                    ) {
                        mm.revealModelsFolderInFinder()
                    }

                    MarkovCapsuleButton(
                        L10n.tr(lang, ru: "Удалить модели…", en: "Delete models…"),
                        role: .danger,
                        isDisabled: installedCount == 0
                    ) {
                        activeModal = .deleteModelsConfirm
                    }
                }
            }

            MarkovCardSurface(horizontalPadding: 16, verticalPadding: 6) {
                let groups = canonicalGroups
                ForEach(Array(groups.enumerated()), id: \.element.id) { index, group in
                    let readyCount = group.specs.filter { mm.installedFilesBySpecID[$0.id] != nil }.count
                    let isInstalled = (readyCount == group.specs.count)
                    let isLoadedInRAM: Bool = {
                        guard isInstalled else { return false }
                        switch supervisor.selectedProfile {
                        case .coreOnly:
                            return false
                        case .compactAI:
                            return group.id == "gemma4"
                        case .fullAI:
                            return true
                        }
                    }()

                    Button {
                        activeModal = .inspectGroupFiles(group)
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "cpu")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(MarkovPalette.blue)
                                .frame(width: 16)

                            VStack(alignment: .leading, spacing: 3) {
                                Text(group.title)
                                    .font(.system(size: 13))
                                    .foregroundStyle(MarkovPalette.ink)
                                Text(lang == .ru ? group.sizeRU : group.sizeEN)
                                    .font(.system(size: 12))
                                    .foregroundStyle(MarkovPalette.sub)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)

                            if isLoadedInRAM {
                                MarkovStatusPill(
                                    L10n.tr(lang, ru: "В памяти", en: "In memory"),
                                    tone: .positive
                                )
                            } else if isInstalled {
                                MarkovStatusPill(
                                    L10n.tr(lang, ru: "На диске", en: "On disk"),
                                    tone: .neutral
                                )
                            } else {
                                MarkovStatusPill(
                                    L10n.tr(lang, ru: "Не скачано", en: "Not installed"),
                                    tone: .blue
                                )
                            }

                            Text("›")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(MarkovPalette.sub)
                        }
                        .frame(height: 46)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    if index < groups.count - 1 {
                        MarkovHairlineDivider()
                    }
                }
            }

            Text(
                L10n.tr(
                    lang,
                    ru: "Установлено \(L10n.pluralRU(installedCount, one: "файл", few: "файла", many: "файлов")) · \(installedGBFormatted) ГБ на диске · 13 ролей",
                    en: "\(installedCount) files installed · \(installedGBFormatted) GB on disk · 13 roles"
                )
            )
            .font(.system(size: 12))
            .foregroundStyle(MarkovPalette.sub)
        }
    }

    // MARK: - Modals (`3.03`, `3.11`, `3.18`, `3.22`)

    @ViewBuilder
    private func modalView(for modal: ModelsModal) -> some View {
        switch modal {
        case .oomGuardrail:
            MarkovModalDialog(
                title: L10n.tr(lang, ru: "Недостаточно памяти ОЗУ", en: "Insufficient Mac Memory"),
                width: 396,
                onDismiss: { activeModal = nil }
            ) {
                Text(
                    L10n.tr(
                        lang,
                        ru: "На этом Mac установлено \(hw.totalMemoryGB) ГБ ОЗУ. Режим «Только AI» с 13 ролями требует от 36 ГБ памяти. Используйте «Компактный AI» или «Только ядро».",
                        en: "This Mac has \(hw.totalMemoryGB) GB RAM. “AI Only” with 13 roles requires at least 36 GB. Choose “Compact AI” or “Core Only”."
                    )
                )
                .font(.system(size: 13))
                .foregroundStyle(MarkovPalette.sub)
                .fixedSize(horizontal: false, vertical: true)
            } actionsContent: {
                MarkovCapsuleButton(L10n.tr(lang, ru: "Закрыть", en: "Close"), role: .secondary) {
                    activeModal = nil
                }
                MarkovCapsuleButton(L10n.tr(lang, ru: "Компактный AI", en: "Compact AI"), role: .primary) {
                    supervisor.selectedProfile = .compactAI
                    activeModal = nil
                }
            }

        case .deleteModelsConfirm:
            let count = mm.installedFilesBySpecID.count
            MarkovModalDialog(
                title: L10n.tr(lang, ru: "Удалить модели с Mac?", en: "Delete Models from Mac?"),
                width: 404,
                onDismiss: { activeModal = nil }
            ) {
                Text(
                    L10n.tr(
                        lang,
                        ru: "\(hw.macModelName) · \(hw.totalMemoryGB) ГБ ОЗУ. На удаление выбран набор из \(count) файлов · \(installedGBFormatted) ГБ. Останется режим «Только ядро».",
                        en: "\(hw.macModelName) · \(hw.totalMemoryGB) GB RAM. Managed downloaded model files will be removed and the agent will switch to “Core Only”."
                    )
                )
                .font(.system(size: 13))
                .foregroundStyle(MarkovPalette.sub)
                .fixedSize(horizontal: false, vertical: true)
            } actionsContent: {
                MarkovCapsuleButton(L10n.tr(lang, ru: "Отмена", en: "Cancel"), role: .secondary) {
                    activeModal = nil
                }
                MarkovCapsuleButton(
                    L10n.tr(lang, ru: "Удалить модели", en: "Delete models"),
                    role: .delete
                ) {
                    let res = mm.deleteManagedDownloadedModels()
                    supervisor.selectedProfile = .coreOnly
                    supervisor.appendLog(
                        source: .llama,
                        level: .info,
                        message: "Удалены загруженные файлы моделей (\(res.deletedCount)), включён режим «Только ядро»"
                    )
                    activeModal = nil
                }
            }

        case .inspectGroupFiles(let group):
            MarkovModalDialog(
                title: L10n.tr(lang, ru: "Модели на диске", en: "Models on Disk"),
                width: 416,
                onDismiss: { activeModal = nil }
            ) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(
                        mm.customModelsDirectory
                            ?? L10n.tr(
                                lang,
                                ru: "Библиотека → Application Support → Markov → models",
                                en: "Library → Application Support → Markov → models"
                            )
                    )
                    .font(.system(size: 12))
                    .foregroundStyle(MarkovPalette.sub)
                    .lineLimit(2)

                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(group.specs) { spec in
                            let installedPath = mm.installedFilesBySpecID[spec.id]
                            let filename = installedPath.map { ($0 as NSString).lastPathComponent } ?? spec.canonicalFilename
                            HStack(spacing: 8) {
                                Image(systemName: "folder")
                                    .font(.system(size: 12.5))
                                    .foregroundStyle(installedPath != nil ? MarkovPalette.blue : MarkovPalette.muted)
                                Text(filename)
                                    .font(.system(size: 12.5))
                                    .foregroundStyle(installedPath != nil ? MarkovPalette.ink : MarkovPalette.muted)
                                    .lineLimit(1)
                                Spacer(minLength: 4)
                            }
                        }
                    }
                    .padding(.top, 2)
                }
            } actionsContent: {
                if group.specs.contains(where: { mm.installedFilesBySpecID[$0.id] == nil }) {
                    MarkovCapsuleButton(L10n.tr(lang, ru: "Скачать", en: "Download"), role: .secondary) {
                        mm.startOrResumeDownload(for: group.targetProfile)
                        activeModal = nil
                    }
                } else {
                    MarkovCapsuleButton(
                        L10n.tr(lang, ru: "Показать в Finder", en: "Show in Finder"),
                        role: .secondary
                    ) {
                        mm.revealModelsFolderInFinder()
                    }
                }
                MarkovCapsuleButton(L10n.tr(lang, ru: "Готово", en: "Done"), role: .primary, minWidth: 74) {
                    activeModal = nil
                }
            }

        case .cancelDownloadConfirm:
            MarkovModalDialog(
                title: L10n.tr(lang, ru: "Отменить загрузку пакета?", en: "Cancel Package Download?"),
                width: 384,
                onDismiss: { activeModal = nil }
            ) {
                Text(
                    L10n.tr(
                        lang,
                        ru: "Текущая закачка будет остановлена. Агент продолжит работу в режиме «\(supervisor.selectedProfile.title(.ru))».",
                        en: "The current download will stop. The agent will remain in “\(supervisor.selectedProfile.title(.en))” mode."
                    )
                )
                .font(.system(size: 13))
                .foregroundStyle(MarkovPalette.sub)
                .fixedSize(horizontal: false, vertical: true)
            } actionsContent: {
                MarkovCapsuleButton(L10n.tr(lang, ru: "Продолжить", en: "Keep Downloading"), role: .secondary) {
                    activeModal = nil
                }
                MarkovCapsuleButton(L10n.tr(lang, ru: "Отменить загрузку", en: "Cancel Download"), role: .delete) {
                    mm.cancelDownload()
                    activeModal = nil
                }
            }
        }
    }
}
