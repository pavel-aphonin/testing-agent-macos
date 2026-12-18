import SwiftUI

public struct AIProfilesTabView: View {
    @Bindable var supervisor: EngineSupervisor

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
                    // 1. Hardware Inspector Banner
                    hardwareBanner

                    // 2. Three Selectable Liquid Glass Tier Cards
                    VStack(alignment: .leading, spacing: 10) {
                        Text(
                            L10n.tr(
                                lang,
                                ru: "Профиль выполнения (от 16 ГБ без моделей до полного ИИ-конвейера)",
                                en: "Execution Tier (16 GB Zero-Model Core up to Full 13-Agent AI)"
                            )
                        )
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.secondary)

                        ForEach(AgentProfile.allCases) { profile in
                            profileCard(profile)
                        }
                    }

                    // 3. Optional AI Model Pack Downloader
                    modelPackSection
                }
                .padding(20)
            }
        }
    }

    private var hardwareBanner: some View {
        HStack(spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(MarkovPalette.red.opacity(0.16))
                    .frame(width: 46, height: 46)
                Image(systemName: "memorychip.fill")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(MarkovPalette.red)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text("\(hw.chipName) · \(hw.totalMemoryGB) \(L10n.tr(lang, ru: "ГБ объединённой памяти", en: "GB Unified Memory"))")
                        .font(.system(size: 14, weight: .bold))

                    Text(hw.osVersionString)
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .glassEffect(.regular, in: Capsule())
                }

                HStack(spacing: 14) {
                    Label(
                        L10n.tr(
                            lang,
                            ru: "Нагрузка ОЗУ: \(hw.memoryPressure.label(lang)) (\(String(format: "%.1f", hw.usedMemoryGB)) ГБ)",
                            en: "Memory Pressure: \(hw.memoryPressure.label(lang)) (\(String(format: "%.1f", hw.usedMemoryGB)) GB)"
                        ),
                        systemImage: "gauge.with.dots.needle.33percent"
                    )

                    Label(
                        hw.xcodeAvailable
                            ? "Xcode / simctl ✓"
                            : L10n.tr(lang, ru: "Xcode не найден", en: "Xcode missing"),
                        systemImage: hw.xcodeAvailable ? "checkmark.seal.fill" : "exclamationmark.triangle.fill"
                    )
                    .foregroundStyle(hw.xcodeAvailable ? MarkovPalette.emerald : MarkovPalette.amber)

                    Label(
                        hw.llamaServerListening
                            ? "llama-server :8080 ●"
                            : (hw.llamaServerPath != nil ? "llama.cpp Metal ✓" : "llama-server —"),
                        systemImage: "sparkles"
                    )
                    .foregroundStyle(hw.llamaServerListening ? MarkovPalette.emerald : .secondary)
                }
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
            }

            Spacer()
        }
        .padding(16)
        .glassEffect(
            .regular,
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
    }

    private func profileCard(_ profile: AgentProfile) -> some View {
        let isSelected = supervisor.selectedProfile == profile
        let isRecommended = hw.recommendedProfile == profile
        let packReady = mm.isPackReady(profile)

        return Button {
            withAnimation(.interactiveSpring(response: 0.32, dampingFraction: 0.82)) {
                supervisor.selectedProfile = profile
            }
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .center, spacing: 10) {
                    Image(systemName: profile.symbolName)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(isSelected ? MarkovPalette.red : .primary)

                    Text(profile.title(lang))
                        .font(.system(size: 14.5, weight: .bold))

                    Text(profile.ramTierSubtitle(lang))
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)

                    if isRecommended {
                        Text(L10n.tr(lang, ru: "Рекомендуется для вашего Mac", en: "Recommended for this Mac"))
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(MarkovPalette.emerald)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .glassEffect(.regular.tint(MarkovPalette.emerald.opacity(0.16)), in: Capsule())
                    }

                    Spacer()

                    if packReady {
                        Label(
                            profile == .coreOnly
                                ? L10n.tr(lang, ru: "Встроено", en: "Built-in")
                                : L10n.tr(lang, ru: "Модели готовы", en: "Models Ready"),
                            systemImage: "checkmark.circle.fill"
                        )
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(MarkovPalette.emerald)
                    } else {
                        Label(
                            L10n.tr(lang, ru: "Доступно к загрузке", en: "On-Demand Download"),
                            systemImage: "arrow.down.circle"
                        )
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                    }

                    Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(isSelected ? MarkovPalette.red : .secondary)
                }

                // Key capability badge
                Text(profile.badgeText(lang))
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(isSelected ? MarkovPalette.red : .primary.opacity(0.85))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .glassEffect(.regular, in: Capsule())

                Text(profile.detailDescription(lang))
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(.plain)
        .glassEffect(
            isSelected
                ? .regular.tint(MarkovPalette.red.opacity(0.13)).interactive()
                : .regular.interactive(),
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
    }

    @ViewBuilder
    private var modelPackSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(
                    L10n.tr(lang, ru: "Управление пакетами ИИ-моделей (GGUF)", en: "Optional AI Model Packs (GGUF)"),
                    systemImage: "shippingbox.and.arrow.backward.fill"
                )
                .font(.system(size: 13.5, weight: .bold))

                Spacer()

                Button {
                    mm.scanInstalledModels()
                } label: {
                    Label(
                        L10n.tr(lang, ru: "Обновить", en: "Rescan"),
                        systemImage: "arrow.clockwise"
                    )
                    .font(.system(size: 11.5))
                }
                .buttonStyle(.glass)

                Button {
                    mm.chooseCustomModelsFolder()
                } label: {
                    Label(
                        L10n.tr(lang, ru: "Указать папку с моделями", en: "Choose Models Folder"),
                        systemImage: "folder.badge.gearshape"
                    )
                    .font(.system(size: 11.5, weight: .medium))
                }
                .buttonStyle(.glass)
            }

            if let customDir = mm.customModelsDirectory {
                HStack(spacing: 6) {
                    Image(systemName: "folder.fill")
                        .foregroundStyle(MarkovPalette.cyan)
                    Text("\(L10n.tr(lang, ru: "Пользовательская папка:", en: "Custom folder:")) \(customDir)")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer()
                    Button(L10n.tr(lang, ru: "Сбросить", en: "Reset")) {
                        mm.customModelsDirectory = nil
                    }
                    .font(.system(size: 11))
                    .buttonStyle(.plain)
                    .foregroundStyle(MarkovPalette.red)
                }
            }

            if supervisor.selectedProfile == .coreOnly {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.shield.fill")
                        .font(.system(size: 18))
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
                                ru: "Агент запускается мгновенно и расходует менее 300 МБ ОЗУ. Локальные пакеты западных моделей (Gemma 4, Ministral 3, Granite 4.1) остаются полностью опциональными.",
                                en: "Agent starts instantaneously using under 300 MB RAM. Local Western model packs (Gemma 4, Ministral 3, Granite 4.1) remain strictly optional."
                            )
                        )
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .padding(12)
                .glassEffect(.regular.tint(MarkovPalette.emerald.opacity(0.12)), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            } else {
                let specs = mm.specs(for: supervisor.selectedProfile)
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(specs) { spec in
                        let installedPath = mm.installedFilesBySpecID[spec.id]
                        HStack(spacing: 10) {
                            Image(systemName: installedPath != nil ? "checkmark.circle.fill" : "circle.dashed")
                                .foregroundStyle(installedPath != nil ? MarkovPalette.emerald : .secondary)

                            VStack(alignment: .leading, spacing: 1) {
                                Text(spec.displayName)
                                    .font(.system(size: 12.5, weight: .semibold))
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
                        .padding(.vertical, 3)
                    }
                }

                // Active Download Progress Bar OR Download Action
                if mm.activeDownloadProfile != nil {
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
                                Text(String(format: "%.1f MB/s", mm.downloadSpeedMBps))
                                    .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(MarkovPalette.cyan)
                            }
                        }

                        ProgressView(value: mm.downloadProgress, total: 1.0)
                            .tint(MarkovPalette.red)

                        HStack {
                            Text("\(formatBytes(mm.downloadedBytes)) / \(formatBytes(mm.totalBytes)) (\(Int(mm.downloadProgress * 100))%)")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(.secondary)

                            Spacer()

                            if mm.isPaused {
                                Button(L10n.tr(lang, ru: "Продолжить", en: "Resume")) {
                                    if let prof = mm.activeDownloadProfile {
                                        mm.startOrResumeDownload(for: prof)
                                    }
                                }
                                .buttonStyle(.glassProminent)
                                .tint(MarkovPalette.red)
                            } else {
                                Button(L10n.tr(lang, ru: "Пауза", en: "Pause")) {
                                    mm.pauseDownload()
                                }
                                .buttonStyle(.glass)
                            }

                            Button(L10n.tr(lang, ru: "Отмена", en: "Cancel")) {
                                mm.cancelDownload()
                            }
                            .buttonStyle(.glass)
                        }
                    }
                    .padding(12)
                    .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                } else if !mm.isPackFullyCompleteWithVision(supervisor.selectedProfile) {
                    HStack {
                        let hasResume = mm.hasSavedResumeData(for: supervisor.selectedProfile)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(
                                L10n.tr(
                                    lang,
                                    ru: "Загрузка напрямую из HuggingFace с докачкой при обрыве",
                                    en: "Resumable direct HuggingFace GGUF download"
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
                                    ? L10n.tr(lang, ru: "Продолжить загрузку пакета", en: "Resume Pack Download")
                                    : L10n.tr(lang, ru: "Скачать недостающие модели", en: "Download Missing Models"),
                                systemImage: "arrow.down.circle.fill"
                            )
                            .fontWeight(.semibold)
                        }
                        .buttonStyle(.glassProminent)
                        .tint(MarkovPalette.red)
                    }
                }

                if let err = mm.lastError {
                    Text(err)
                        .font(.system(size: 11.5))
                        .foregroundStyle(MarkovPalette.red)
                }
            }
        }
        .padding(16)
        .glassEffect(
            .regular,
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
    }

    private func formatBytes(_ bytes: Int64) -> String {
        let gb = Double(bytes) / 1_000_000_000.0
        if gb >= 1.0 {
            return String(format: "%.1f GB", gb)
        }
        let mb = Double(bytes) / 1_000_000.0
        return String(format: "%.0f MB", mb)
    }
}
