import SwiftUI
import AppKit

public struct MenuBarPopoverView: View {
    @Bindable var supervisor: EngineSupervisor
    @Environment(\.openWindow) private var openWindow
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var showMenuOOMWarning: Bool = false
    @State private var pauseAfterCurrentRun: Bool = false

    public init(supervisor: EngineSupervisor) {
        self.supervisor = supervisor
    }

    private var lang: AppLanguage { supervisor.language }

    public var body: some View {
        ZStack {
            // Genuine Behind-Window Liquid Glass Popover Blur (NO opaque gradient!)
            if reduceTransparency {
                Color(nsColor: .windowBackgroundColor)
            } else {
                BehindWindowVisualEffectView(material: .popover, blendingMode: .behindWindow)
                MarkovPalette.popoverTint
            }

            // Concentric Geometry: Outer r=24 window -> pad=12 -> r=12 modules -> pad=6 -> r=6 inner rows
            VStack(alignment: .leading, spacing: 10) {
                // 1. Popover Header (Brand Squircle + Workspace + Status Pill)
                popoverHeader

                // 2. Active Run Module (Indigo) OR Idle Readiness Module (r=12)
                if supervisor.activeRunId != nil {
                    activeRunModule
                } else {
                    idleReadinessModule
                }

                // 3. Concentric Horizontal 3-Tier Switcher Module (r=12, pad=6, inner r=6)
                concentricHorizontalTierModule

                // 4. 2-Tile Telemetry Grid (r=12)
                telemetryTwoTileGrid

                // 5. HIG Menu Commands Module (r=12, pad=6, inner r=6; ZERO ellipsis on ⌘0!)
                higCommandsModule
            }
            .padding(12)
        }
        .frame(width: 384)
        .alert(
            L10n.tr(lang, ru: "Защита памяти macOS", en: "Unified Memory Guardrail"),
            isPresented: $showMenuOOMWarning
        ) {
            Button(L10n.tr(lang, ru: "Компактный ИИ", en: "Compact AI")) {
                supervisor.selectedProfile = .compactAI
            }
            Button(L10n.tr(lang, ru: "Отмена", en: "Cancel"), role: .cancel) {}
            Button(L10n.tr(lang, ru: "Всё равно включить", en: "Enable Anyway"), role: .destructive) {
                supervisor.selectedProfile = .fullAI
            }
        } message: {
            Text(
                L10n.tr(
                    lang,
                    ru: "На этом Mac \(supervisor.hardware.totalMemoryGB) ГБ ОЗУ. Полный конвейер из 11 моделей рассчитан на 36+ ГБ.",
                    en: "This Mac has \(supervisor.hardware.totalMemoryGB) GB RAM. The 11-model pipeline targets 36+ GB."
                )
            )
        }
    }

    // MARK: - 1. Popover Header (1:1 Figma Screens 07 & 08)

    private var popoverHeader: some View {
        let isActiveRun = (supervisor.activeRunId != nil)
        let isReady = supervisor.isPaired

        return HStack(alignment: .center, spacing: 10) {
            MarkovGlassEmblemView(size: 32)

            VStack(alignment: .leading, spacing: 1) {
                Text(L10n.tr(lang, ru: "Марков Агент", en: "Markov Agent"))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.primary)

                Text(supervisor.workspaceName)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 6) {
                Circle()
                    .fill(
                        isActiveRun
                            ? MarkovPalette.indigoFill
                            : (isReady ? MarkovPalette.emerald : Color.secondary)
                    )
                    .frame(width: 7, height: 7)

                Text(
                    isActiveRun
                        ? L10n.tr(lang, ru: "Прогон активен", en: "Run Active")
                        : (isReady
                            ? L10n.tr(lang, ru: "Готов к работе", en: "Ready")
                            : L10n.tr(lang, ru: "Не сопряжён", en: "Unpaired"))
                )
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(
                    isActiveRun
                        ? MarkovPalette.indigo
                        : (isReady ? MarkovPalette.successText : .secondary)
                )
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(
                isActiveRun
                    ? MarkovPalette.indigoTint
                    : (isReady ? MarkovPalette.successTint : MarkovPalette.badgeNeutralFill),
                in: Capsule()
            )
            .fixedSize()
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 2)
    }

    // MARK: - 2A. Active Run Module (`r=12`, Indigo Progress + Stop Pill)

    private var activeRunModule: some View {
        let total = max(supervisor.totalEstimatedSteps, max(supervisor.currentStep, 1))
        let ratio = min(max(Double(supervisor.currentStep) / Double(total), 0.08), 1.0)

        return VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(
                    supervisor.activeRunGoal?.isEmpty == false
                        ? supervisor.activeRunGoal!
                        : L10n.tr(lang, ru: "Активный тестовый прогон", en: "Active Test Run")
                )
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.primary)
                .lineLimit(1)

                Text(
                    L10n.tr(
                        lang,
                        ru: "\(supervisor.activeSimulator ?? "iPhone 18 Pro") · шаг \(supervisor.currentStep) из \(total)",
                        en: "\(supervisor.activeSimulator ?? "iPhone 18 Pro") · step \(supervisor.currentStep) of \(total)"
                    )
                )
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(MarkovPalette.indigo)
            }

            GeometryReader { geo in
                let w = max(geo.size.width, 20)
                ZStack(alignment: .leading) {
                    Capsule().fill(MarkovPalette.badgeNeutralFill)
                    Capsule()
                        .fill(MarkovPalette.indigoFill)
                        .frame(width: max(14, w * ratio))
                }
            }
            .frame(height: 8)

            HStack(alignment: .center, spacing: 8) {
                Text(
                    L10n.tr(
                        lang,
                        ru: "Экранов найдено: \(supervisor.screensFound)",
                        en: "Screens discovered: \(supervisor.screensFound)"
                    )
                )
                .font(.system(size: 11))
                .foregroundStyle(.secondary)

                Spacer()

                MarkovCapsuleButton(
                    L10n.tr(lang, ru: "Остановить", en: "Stop"),
                    icon: "stop.fill",
                    role: .subtleDanger
                ) {
                    supervisor.stopActiveRun()
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            MarkovPalette.popoverModuleFill,
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(MarkovPalette.indigoFill, lineWidth: 1)
        )
    }

    // MARK: - 2B. Idle Readiness Module (`r=12`, inner summary row `r=6`)

    private var idleReadinessModule: some View {
        let modelCount = supervisor.modelManager.installedFilesBySpecID.count

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 10) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(
                        supervisor.isEngineRunning ? MarkovPalette.successText : Color.secondary
                    )

                VStack(alignment: .leading, spacing: 2) {
                    Text(
                        supervisor.isEngineRunning
                            ? L10n.tr(lang, ru: "Ожидание новых запусков", en: "Awaiting New Runs")
                            : L10n.tr(lang, ru: "Готов к запуску службы", en: "Daemon Ready to Start")
                    )
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.primary)

                    Text(
                        L10n.tr(
                            lang,
                            ru: "Очередь пуста · доступно моделей в Metal: \(modelCount)",
                            en: "Queue empty · Metal models ready: \(modelCount)"
                        )
                    )
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                }
            }

            // Concentric inner row (`r=6`)
            HStack {
                Text(
                    supervisor.isEngineRunning
                        ? L10n.tr(lang, ru: "Локальная шина в памяти активна", en: "In-memory local bus active")
                        : L10n.tr(lang, ru: "Фоновый приём задач остановлен", en: "Task polling paused")
                )
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.primary)

                Spacer()

                Button {
                    supervisor.toggleEngine()
                } label: {
                    Text(
                        supervisor.isEngineRunning
                            ? L10n.tr(lang, ru: "В сети · ОК", en: "Online · OK")
                            : L10n.tr(lang, ru: "Запустить", en: "Start")
                    )
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(supervisor.isEngineRunning ? MarkovPalette.successText : MarkovPalette.blueText)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(
                MarkovPalette.inputFieldFill,
                in: RoundedRectangle(cornerRadius: 6, style: .continuous)
            )
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            MarkovPalette.popoverModuleFill,
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(MarkovPalette.cardBorder, lineWidth: 0.75)
        )
    }

    // MARK: - 3. Concentric Horizontal 3-Tier Switcher (`r=12`, `pad=6`, inner `r=6`)

    private var concentricHorizontalTierModule: some View {
        let items: [(AgentProfile, String, String)] = [
            (.coreOnly, "Только ядро", "Core Only"),
            (.compactAI, "Компактный", "Compact"),
            (.fullAI, "Полный ИИ", "Full AI")
        ]

        return HStack(spacing: 4) {
            ForEach(items, id: \.0.id) { profile, ru, en in
                let isSelected = (supervisor.selectedProfile == profile)
                Button {
                    if profile == .fullAI && supervisor.hardware.totalMemoryGB < 32 && !isSelected {
                        showMenuOOMWarning = true
                    } else {
                        withAnimation(.interactiveSpring(response: 0.24, dampingFraction: 0.86)) {
                            supervisor.selectedProfile = profile
                        }
                    }
                } label: {
                    Text(L10n.tr(lang, ru: ru, en: en))
                        .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? MarkovPalette.indigo : .secondary)
                        .frame(maxWidth: .infinity, minHeight: 28)
                        .background {
                            if isSelected {
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(MarkovPalette.indigoTint)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                                            .strokeBorder(MarkovPalette.indigoFill, lineWidth: 1)
                                    )
                            }
                        }
                        .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(6)
        .background(
            MarkovPalette.popoverModuleFill,
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(MarkovPalette.cardBorder, lineWidth: 0.75)
        )
    }

    // MARK: - 4. 2-Tile Telemetry Grid (`r=12`)

    private var telemetryTwoTileGrid: some View {
        HStack(spacing: 8) {
            telemetryTile(
                overline: supervisor.activeRunId != nil
                    ? L10n.tr(lang, ru: "ПАМЯТЬ METAL", en: "METAL MEMORY")
                    : L10n.tr(lang, ru: "КЭШ В ПРОСТОЕ", en: "IDLE CACHE"),
                headline: L10n.tr(
                    lang,
                    ru: "\(String(format: "%.1f", supervisor.hardware.usedMemoryGB)) / \(supervisor.hardware.totalMemoryGB) ГБ",
                    en: "\(String(format: "%.1f", supervisor.hardware.usedMemoryGB)) / \(supervisor.hardware.totalMemoryGB) GB"
                ),
                caption: L10n.tr(
                    lang,
                    ru: "\(supervisor.modelManager.installedFilesBySpecID.count) моделей в пуле",
                    en: "\(supervisor.modelManager.installedFilesBySpecID.count) models in pool"
                )
            )

            telemetryTile(
                overline: supervisor.activeRunId != nil
                    ? L10n.tr(lang, ru: "ТРАНСЛЯЦИЯ", en: "LIVE STREAM")
                    : L10n.tr(lang, ru: "СИМУЛЯТОРЫ", en: "SIMULATORS"),
                headline: supervisor.activeRunId != nil
                    ? L10n.tr(lang, ru: "60 кадров/с", en: "60 fps")
                    : L10n.tr(lang, ru: "\(supervisor.deviceDiscovery.iosSimulators.count) доступно", en: "\(supervisor.deviceDiscovery.iosSimulators.count) ready"),
                caption: supervisor.liveMirrorEnabled
                    ? L10n.tr(lang, ru: "Прямой эфир готов", en: "Live stream ready")
                    : L10n.tr(lang, ru: "Трансляция выкл.", en: "Stream paused")
            )
        }
    }

    private func telemetryTile(overline: String, headline: String, caption: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(overline)
                .font(.system(size: 10, weight: .semibold))
                .tracking(0.5)
                .foregroundStyle(.tertiary)

            Text(headline)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.primary)
                .lineLimit(1)

            Text(caption)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            MarkovPalette.popoverModuleFill,
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(MarkovPalette.cardBorder, lineWidth: 0.75)
        )
    }

    // MARK: - 5. HIG Commands Module (`r=12`, `pad=6`, inner rows `r=6`)

    private var higCommandsModule: some View {
        VStack(spacing: 2) {
            Button {
                openWindow(id: "main")
                NSApp.activate(ignoringOtherApps: true)
            } label: {
                HStack {
                    Text(L10n.tr(lang, ru: "Открыть Марков Агент", en: "Open Markov Agent"))
                        .font(.system(size: 12))
                        .foregroundStyle(.primary)
                    Spacer()
                    Text("⌘0")
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(.tertiary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            .buttonStyle(.plain)
            .keyboardShortcut("0", modifiers: .command)

            HStack {
                Text(
                    supervisor.activeRunId != nil
                        ? L10n.tr(lang, ru: "Пауза после текущего прогона", en: "Pause after current run")
                        : L10n.tr(lang, ru: "Запускать при входе в macOS", en: "Launch at macOS login")
                )
                .font(.system(size: 12))
                .foregroundStyle(.primary)

                Spacer()

                if supervisor.activeRunId != nil {
                    MarkovGlassSwitch(isOn: $pauseAfterCurrentRun)
                } else {
                    MarkovGlassSwitch(
                        isOn: Binding(
                            get: { supervisor.launchAtLoginEnabled },
                            set: { supervisor.setLaunchAtLogin($0) }
                        )
                    )
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)

            Rectangle()
                .fill(MarkovPalette.hairline)
                .frame(height: 1)
                .padding(.vertical, 2)

            Button {
                NSApplication.shared.terminate(nil)
            } label: {
                HStack {
                    Text(L10n.tr(lang, ru: "Завершить Марков Агент", en: "Quit Markov Agent"))
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("⌘Q")
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(.tertiary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            .buttonStyle(.plain)
            .keyboardShortcut("q", modifiers: .command)
        }
        .padding(6)
        .background(
            MarkovPalette.popoverModuleFill,
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(MarkovPalette.cardBorder, lineWidth: 0.75)
        )
    }
}
