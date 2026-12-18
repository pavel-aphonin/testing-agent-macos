import SwiftUI
import AppKit

public struct MenuBarPopoverView: View {
    @Bindable var supervisor: EngineSupervisor
    @Environment(\.openWindow) private var openWindow
    @State private var showMenuOOMWarning: Bool = false

    public init(supervisor: EngineSupervisor) {
        self.supervisor = supervisor
    }

    private var lang: AppLanguage { supervisor.language }

    private var serverHostSubtitle: String {
        let host = URL(string: supervisor.normalizedServerURL)?.host ?? supervisor.selectedPreset.subtitle
        return "\(supervisor.workspaceName) · \(host)"
    }

    public var body: some View {
        ZStack {
            AmbientAuroraBackground()

            GlassEffectContainer(spacing: 10) {
                VStack(alignment: .leading, spacing: 10) {
                    // 1. Control Center Top Header with Native Toggle Switch
                    headerRow

                    // 2. Active Run Tile (Indigo) OR Idle Readiness Card
                    if let runId = supervisor.activeRunId {
                        activeRunTile(runId: runId)
                    } else {
                        idleReadinessCard
                    }

                    // 3. Inline 3-Row «Режим производительности» Quick Selector
                    performanceModeCard

                    // 4. Compact 2-Tile Telemetry Row («Чип и память», «Трансляция в облако»)
                    telemetryTwoTileRow

                    Divider()

                    // 5. HIG-Compliant Footer Commands («Открыть Марков Агент» ⌘0, «Завершить Марков Агент» ⌘Q)
                    footerCommands
                }
                .padding(14)
            }
        }
        .frame(width: 356)
        .alert(
            L10n.tr(lang, ru: "Рекомендуется Компактный ИИ", en: "Compact AI Recommended"),
            isPresented: $showMenuOOMWarning
        ) {
            Button(L10n.tr(lang, ru: "Выбрать «Компактный ИИ»", en: "Choose 'Compact AI'")) {
                supervisor.selectedProfile = .compactAI
            }
            Button(L10n.tr(lang, ru: "Отмена", en: "Cancel"), role: .cancel) {}
            Button(L10n.tr(lang, ru: "Всё равно включить (36+ ГБ)", en: "Enable Full AI Anyway"), role: .destructive) {
                supervisor.selectedProfile = .fullAI
            }
        } message: {
            Text(
                L10n.tr(
                    lang,
                    ru: "На этом Mac установлено \(supervisor.hardware.totalMemoryGB) ГБ памяти. Полный стек из 11 моделей рассчитан на 36+ ГБ и может замедлить macOS и Xcode. Рекомендуем «Только ядро» или «Компактный ИИ».",
                    en: "This Mac has \(supervisor.hardware.totalMemoryGB) GB memory. The full 11-model stack targets 36+ GB and may slow down macOS and Xcode."
                )
            )
        }
    }

    // MARK: - 1. Top Header

    private var headerRow: some View {
        HStack(spacing: 10) {
            MarkovGlassEmblemView(size: 32)

            VStack(alignment: .leading, spacing: 1) {
                Text(L10n.tr(lang, ru: "Марков Агент", en: "Markov Agent"))
                    .font(.system(size: 13.5, weight: .bold))
                Text(serverHostSubtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }

            Spacer(minLength: 6)

            Toggle(
                "",
                isOn: Binding(
                    get: { supervisor.isEngineRunning },
                    set: { wantRunning in
                        if wantRunning && !supervisor.isEngineRunning {
                            Task { await supervisor.startEngine() }
                        } else if !wantRunning && supervisor.isEngineRunning {
                            supervisor.stopEngine()
                        }
                    }
                )
            )
            .labelsHidden()
            .toggleStyle(.switch)
            .accessibilityLabel(
                L10n.tr(
                    lang,
                    ru: "Включить Марков Агент",
                    en: "Enable Markov Agent"
                )
            )
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 2)
    }

    // MARK: - 2. Active Run Tile (Indigo) / Idle Card

    private func activeRunTile(runId: String) -> some View {
        let totalSteps = Double(max(supervisor.totalEstimatedSteps, max(supervisor.currentStep, 1)))
        let progress = min(max(Double(supervisor.currentStep) / totalSteps, 0.06), 1.0)

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Label(
                    L10n.tr(lang, ru: "Активный прогон", en: "Active Run"),
                    systemImage: "sparkles.tv"
                )
                .font(.system(size: 11.5, weight: .bold))
                .foregroundStyle(MarkovPalette.indigo)

                Spacer()

                Text("#\(runId.prefix(8))")
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(MarkovPalette.indigo)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(MarkovPalette.indigo.opacity(0.16), in: Capsule())
            }

            if let goal = supervisor.activeRunGoal, !goal.isEmpty {
                Text(goal)
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(2)
            }

            ProgressView(value: progress, total: 1.0)
                .tint(MarkovPalette.indigo)

            HStack(spacing: 10) {
                Text(
                    L10n.tr(
                        lang,
                        ru: "Шаг \(supervisor.currentStep) · Экранов: \(supervisor.screensFound)",
                        en: "Step \(supervisor.currentStep) · Screens: \(supervisor.screensFound)"
                    )
                )
                .font(.system(size: 11))
                .foregroundStyle(.secondary)

                Text("· \(supervisor.activeSimulator ?? "iOS")")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                Spacer()
            }

            Button {
                supervisor.stopActiveRun()
            } label: {
                Label(
                    L10n.tr(lang, ru: "Остановить прогон", en: "Stop Run"),
                    systemImage: "stop.circle.fill"
                )
                .font(.system(size: 11.5, weight: .semibold))
                .frame(maxWidth: .infinity, minHeight: 28)
            }
            .buttonStyle(.glass)
            .accessibilityLabel(L10n.tr(lang, ru: "Остановить активный прогон", en: "Stop active test run"))
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .markovGlassCard(cornerRadius: 14, tint: MarkovPalette.indigo.opacity(0.12))
    }

    private var idleReadinessCard: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill((supervisor.isEngineRunning ? MarkovPalette.emerald : Color.secondary).opacity(0.16))
                    .frame(width: 30, height: 30)
                Image(systemName: supervisor.isEngineRunning ? "checkmark.circle.fill" : "power.circle")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(supervisor.isEngineRunning ? MarkovPalette.emerald : .secondary)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(
                    supervisor.isEngineRunning
                        ? L10n.tr(lang, ru: "Готов · Ожидание запусков", en: "Ready · Awaiting Runs")
                        : L10n.tr(lang, ru: "Агент остановлен", en: "Agent Stopped")
                )
                .font(.system(size: 12.5, weight: .semibold))

                Text(
                    supervisor.isEngineRunning
                        ? L10n.tr(
                            lang,
                            ru: "Симуляторов iOS: \(supervisor.deviceDiscovery.iosSimulators.count)\(supervisor.latencyMs != nil ? " · отклик \(supervisor.latencyMs!) мс" : "")",
                            en: "iOS Simulators: \(supervisor.deviceDiscovery.iosSimulators.count)\(supervisor.latencyMs != nil ? " · \(supervisor.latencyMs!) ms" : "")"
                        )
                        : L10n.tr(
                            lang,
                            ru: "Включите тумблер сверху для приёма задач",
                            en: "Turn on the switch above to accept runs"
                        )
                )
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            }

            Spacer()
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .markovGlassCard(cornerRadius: 14)
    }

    // MARK: - 3. Inline 3-Row «Режим производительности» Quick Selector

    private var performanceModeCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(L10n.tr(lang, ru: "Режим производительности", en: "Performance Mode"))
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)

            VStack(spacing: 2) {
                ForEach(AgentProfile.allCases) { profile in
                    let isSelected = supervisor.selectedProfile == profile
                    Button {
                        if profile == .fullAI && supervisor.hardware.totalMemoryGB < 32 && !isSelected {
                            showMenuOOMWarning = true
                        } else {
                            withAnimation(.interactiveSpring(response: 0.24, dampingFraction: 0.86)) {
                                supervisor.selectedProfile = profile
                            }
                        }
                    } label: {
                        HStack(spacing: 9) {
                            Image(systemName: profile.symbolName)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(isSelected ? MarkovPalette.blue : .secondary)
                                .frame(width: 18)

                            Text(profile.shortTitle(lang))
                                .font(.system(size: 12.5, weight: isSelected ? .semibold : .regular))
                                .foregroundStyle(.primary)

                            Spacer()

                            if isSelected {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 11.5, weight: .bold))
                                    .foregroundStyle(MarkovPalette.blue)
                            }
                        }
                        .padding(.horizontal, 8)
                        .frame(minHeight: 28)
                        .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .background {
                        if isSelected {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(MarkovPalette.blue.opacity(0.13))
                        }
                    }
                    .focusable()
                    .focusEffect(cornerRadius: 8)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .padding(5)
            .markovGlassCard(cornerRadius: 13)
        }
    }

    // MARK: - 4. Compact 2-Tile Telemetry Row

    private var telemetryTwoTileRow: some View {
        HStack(spacing: 8) {
            // Tile 1: Chip & Memory
            VStack(alignment: .leading, spacing: 3) {
                Label(
                    L10n.tr(lang, ru: "Чип и память", en: "Chip & Memory"),
                    systemImage: "memorychip"
                )
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(.secondary)

                Text(supervisor.hardware.chipName)
                    .font(.system(size: 11.5, weight: .semibold))
                    .lineLimit(1)

                Text(
                    L10n.tr(
                        lang,
                        ru: "\(String(format: "%.1f", supervisor.hardware.usedMemoryGB)) / \(supervisor.hardware.totalMemoryGB) ГБ ОЗУ",
                        en: "\(String(format: "%.1f", supervisor.hardware.usedMemoryGB)) / \(supervisor.hardware.totalMemoryGB) GB RAM"
                    )
                )
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .markovGlassCard(cornerRadius: 12)

            // Tile 2: Cloud Stream
            Button {
                supervisor.liveMirrorEnabled.toggle()
            } label: {
                VStack(alignment: .leading, spacing: 3) {
                    Label(
                        L10n.tr(lang, ru: "Трансляция в облако", en: "Cloud Stream"),
                        systemImage: supervisor.liveMirrorEnabled ? "video.fill" : "video.slash"
                    )
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(supervisor.liveMirrorEnabled ? MarkovPalette.emerald : .secondary)

                    Text(
                        supervisor.deviceDiscovery.simMirrorActive
                            ? L10n.tr(lang, ru: "В эфире", en: "Streaming Live")
                            : (supervisor.liveMirrorEnabled
                                ? L10n.tr(lang, ru: "Включена", en: "Enabled")
                                : L10n.tr(lang, ru: "Отключена", en: "Off"))
                    )
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.primary)

                    Text(
                        supervisor.deviceDiscovery.screenCaptureGranted
                            ? L10n.tr(lang, ru: "Захват разрешён", en: "Capture ready")
                            : L10n.tr(lang, ru: "Нужен доступ", en: "Permission needed")
                    )
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
            .markovGlassCard(
                cornerRadius: 12,
                tint: supervisor.liveMirrorEnabled ? MarkovPalette.emerald.opacity(0.08) : nil,
                interactive: true
            )
            .focusable()
            .focusEffect(cornerRadius: 12)
            .accessibilityLabel(
                L10n.tr(
                    lang,
                    ru: "Трансляция в облако: \(supervisor.liveMirrorEnabled ? "включена" : "отключена")",
                    en: "Cloud stream: \(supervisor.liveMirrorEnabled ? "enabled" : "disabled")"
                )
            )
        }
    }

    // MARK: - 5. HIG Footer Commands («Открыть Марков Агент» ⌘0, «Завершить Марков Агент» ⌘Q)

    private var footerCommands: some View {
        VStack(spacing: 2) {
            Button {
                openWindow(id: "main")
                NSApp.activate(ignoringOtherApps: true)
            } label: {
                HStack {
                    Text(L10n.tr(lang, ru: "Открыть Марков Агент", en: "Open Markov Agent"))
                        .font(.system(size: 12.5, weight: .medium))
                    Spacer()
                    Text("⌘0")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 8)
                .frame(maxWidth: .infinity, minHeight: 28)
                .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            }
            .buttonStyle(.plain)
            .keyboardShortcut("0", modifiers: .command)
            .focusable()
            .focusEffect(cornerRadius: 7)

            Button {
                supervisor.terminateAllSynchronously()
                NSApp.terminate(nil)
            } label: {
                HStack {
                    Text(L10n.tr(lang, ru: "Завершить Марков Агент", en: "Quit Markov Agent"))
                        .font(.system(size: 12.5, weight: .medium))
                    Spacer()
                    Text("⌘Q")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 8)
                .frame(maxWidth: .infinity, minHeight: 28)
                .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            }
            .buttonStyle(.plain)
            .keyboardShortcut("q", modifiers: .command)
            .focusable()
            .focusEffect(cornerRadius: 7)
        }
    }
}
