import SwiftUI
import AppKit

public struct MenuBarPopoverView: View {
    @Bindable var supervisor: EngineSupervisor
    @Environment(\.openWindow) private var openWindow
    @Environment(\.accessibilityReduceTransparency) private var sysReduceTransparency
    @State private var showMenuOOMWarning: Bool = false
    @State private var showStopRunConfirm: Bool = false
    @State private var showQuitDuringRunConfirm: Bool = false

    public init(supervisor: EngineSupervisor) {
        self.supervisor = supervisor
    }

    private var lang: AppLanguage { supervisor.language }

    private var effectiveReduceTransparency: Bool {
        sysReduceTransparency || supervisor.previewReduceTransparency
    }

    private var preferredScheme: ColorScheme? {
        switch supervisor.appearanceMode {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    public var body: some View {
        ZStack {
            if effectiveReduceTransparency {
                MarkovPalette.windowShellSolid
            } else {
                BehindWindowVisualEffectView(material: .popover, blendingMode: .behindWindow)
                MarkovPalette.pop
            }

            VStack(alignment: .leading, spacing: 10) {
                // 1. Header (`6.01` / `6.07`, `h=42pt`)
                popoverHeader

                // 2. Active Run Card (`6.07`) OR Idle Queue Card (`6.01`)
                if supervisor.activeRunId != nil {
                    activeRunCard
                } else {
                    idleQueueCard
                }

                // 3. Mode Switcher Card (`Ядро` | `Компактный` | `Только AI`)
                modeSwitcherCard

                // 4. 2-Tile Telemetry Row (`ОЗУ Mac` + `Симуляторы` / `Трансляция`)
                telemetryTwoTileRow

                // 5. Commands Card (`Открыть Марков Агент ⌘0` | `Принимать новые задачи` | `Завершить Марков Агент ⌘Q`)
                commandsCard
            }
            .padding(12)
        }
        .environment(\.markovReduceTransparency, effectiveReduceTransparency)
        .environment(\.markovIncreaseContrast, supervisor.previewIncreaseContrast)
        .environment(\.markovReduceMotion, supervisor.previewReduceMotion)
        .environment(\.markovShowBorders, supervisor.previewShowBorders)
        .preferredColorScheme(preferredScheme)
        .frame(width: 384)
        .fixedSize(horizontal: false, vertical: true)
        .alert(
            L10n.tr(lang, ru: "Недостаточно памяти ОЗУ", en: "Insufficient Mac Memory"),
            isPresented: $showMenuOOMWarning
        ) {
            Button(L10n.tr(lang, ru: "Компактный AI", en: "Compact AI")) {
                supervisor.selectedProfile = .compactAI
            }
            Button(L10n.tr(lang, ru: "Отмена", en: "Cancel"), role: .cancel) {}
        } message: {
            Text(
                L10n.tr(
                    lang,
                    ru: "На этом Mac \(supervisor.hardware.totalMemoryGB) ГБ ОЗУ. Режим «Только AI» с 13 ролями требует от 36 ГБ.",
                    en: "This Mac has \(supervisor.hardware.totalMemoryGB) GB RAM. “AI Only” requires 36+ GB."
                )
            )
        }
    }

    // MARK: - 1. Header (`h=42pt`, `px=4pt`)

    private var popoverHeader: some View {
        let isActiveRun = (supervisor.activeRunId != nil)
        let isPaired = supervisor.isPaired

        let pillTitle: String
        let pillTone: MarkovStatusTone
        if isActiveRun {
            pillTitle = L10n.tr(lang, ru: "Прогон", en: "Running")
            pillTone = .purple
        } else if !isPaired {
            pillTitle = L10n.tr(lang, ru: "Не подключён", en: "Unpaired")
            pillTone = .neutral
        } else if supervisor.hasNetworkError {
            pillTitle = L10n.tr(lang, ru: "Нет связи", en: "Offline")
            pillTone = .danger
        } else if supervisor.isAgentServiceStopped {
            pillTitle = L10n.tr(lang, ru: "Остановлен", en: "Stopped")
            pillTone = .neutral
        } else if !supervisor.acceptingTasks {
            pillTitle = L10n.tr(lang, ru: "Пауза", en: "Paused")
            pillTone = .warning
        } else {
            pillTitle = L10n.tr(lang, ru: "В сети", en: "Online")
            pillTone = .positive
        }

        return HStack(spacing: 10) {
            MarkovGlassEmblemView(size: 32)

            VStack(alignment: .leading, spacing: 3) {
                Text(L10n.tr(lang, ru: "Марков Агент", en: "Markov Agent"))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(MarkovPalette.ink)
                    .lineLimit(1)

                Text(
                    isPaired
                        ? supervisor.workspaceName
                        : L10n.tr(lang, ru: "Этот Mac", en: "This Mac")
                )
                .font(.system(size: 12))
                .foregroundStyle(MarkovPalette.sub)
                .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            MarkovStatusPill(pillTitle, tone: pillTone)
        }
        .padding(.horizontal, 4)
        .frame(height: 42)
    }

    // MARK: - 2A. Idle Queue Card (`6.01 Ожидание` / `6.13 Тест пройден` / `6.14 Прогон не пройден`)

    private var idleQueueCard: some View {
        let filesCount = supervisor.modelManager.installedFilesBySpecID.count

        return MarkovCardSurface(horizontalPadding: 14, verticalPadding: 12) {
            VStack(alignment: .leading, spacing: 9) {
                if let last = supervisor.lastRunSummary, supervisor.isPaired {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(lastOutcomeHeadline(last.outcome))
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(lastOutcomeColor(last.outcome))

                        Text(last.goal)
                            .font(.system(size: 12))
                            .foregroundStyle(MarkovPalette.sub)
                            .lineLimit(1)
                    }

                    Text(
                        L10n.tr(
                            lang,
                            ru: "Выполнено \(last.completedSteps) из \(last.totalSteps)",
                            en: "Completed \(last.completedSteps) of \(last.totalSteps)"
                        )
                    )
                    .font(.system(size: 12))
                    .foregroundStyle(MarkovPalette.sub)
                } else {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(
                            !supervisor.isPaired
                                ? L10n.tr(lang, ru: "Требуется подключение", en: "Connection required")
                                : (supervisor.hasNetworkError
                                    ? L10n.tr(lang, ru: "Связь потеряна", en: "Connection lost")
                                    : (supervisor.isAgentServiceStopped
                                        ? L10n.tr(lang, ru: "Агент остановлен", en: "Agent stopped")
                                        : (supervisor.acceptingTasks
                                            ? L10n.tr(lang, ru: "Ожидание задач", en: "Awaiting tasks")
                                            : L10n.tr(lang, ru: "Приём приостановлен", en: "Intake paused"))))
                        )
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(supervisor.hasNetworkError ? MarkovPalette.danger : MarkovPalette.ink)

                        Text(
                            L10n.tr(
                                lang,
                                ru: "Очередь пуста · \(L10n.pluralRU(filesCount, one: "файл установлен", few: "файла установлено", many: "файлов установлено"))",
                                en: "Queue empty · \(filesCount) model files installed"
                            )
                        )
                        .font(.system(size: 12))
                        .foregroundStyle(MarkovPalette.sub)
                    }

                    Text(
                        supervisor.isPaired
                            ? (supervisor.hasNetworkError
                                ? L10n.tr(lang, ru: "Проверьте интернет или адрес сервера", en: "Check network or server URL")
                                : L10n.tr(lang, ru: "Готов к приёму прогонов", en: "Ready for incoming test runs"))
                            : L10n.tr(lang, ru: "Откройте главное окно для сопряжения Mac", en: "Open main window to pair this Mac")
                    )
                    .font(.system(size: 12))
                    .foregroundStyle(MarkovPalette.sub)
                }

                HStack {
                    MarkovCapsuleButton(
                        L10n.tr(lang, ru: "Журнал", en: "Log"),
                        role: .secondary
                    ) {
                        supervisor.showInlineSettings = false
                        supervisor.selectedTab = .console
                        openWindow(id: "main")
                        NSApp.activate(ignoringOtherApps: true)
                    }

                    Spacer()

                    MarkovCapsuleButton(
                        supervisor.isPaired
                            ? L10n.tr(lang, ru: "К устройствам", en: "Simulators")
                            : L10n.tr(lang, ru: "Подключить…", en: "Connect…"),
                        role: .primary
                    ) {
                        supervisor.showInlineSettings = false
                        supervisor.selectedTab = supervisor.isPaired ? .devices : .connection
                        openWindow(id: "main")
                        NSApp.activate(ignoringOtherApps: true)
                    }
                }
                .padding(.top, 2)
            }
        }
    }

    // MARK: - 2B. Active Run Card (`6.07 Прогон · 14 / 30`)

    private var activeRunCard: some View {
        let total = max(supervisor.totalEstimatedSteps, max(supervisor.currentStep, 1))
        let ratio = min(max(Double(supervisor.currentStep) / Double(total), 0.08), 1.0)
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)

        return VStack(alignment: .leading, spacing: 9) {
            Text(
                supervisor.activeRunGoal?.isEmpty == false
                    ? supervisor.activeRunGoal!
                    : L10n.tr(lang, ru: "Активный тестовый прогон", en: "Active test run")
            )
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(MarkovPalette.ink)
            .lineLimit(1)

            Text(
                L10n.tr(
                    lang,
                    ru: "\(supervisor.activeSimulator ?? "iPhone 18 Pro")  ·  выполнено \(supervisor.currentStep) из \(total)",
                    en: "\(supervisor.activeSimulator ?? "iPhone 18 Pro")  ·  completed \(supervisor.currentStep) of \(total)"
                )
            )
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(MarkovPalette.indigo)

            GeometryReader { geo in
                let w = max(geo.size.width, 20)
                ZStack(alignment: .leading) {
                    Capsule().fill(MarkovPalette.track)
                    Capsule()
                        .fill(MarkovPalette.violet)
                        .frame(width: max(14, w * ratio))
                }
            }
            .frame(height: 7)

            if showStopRunConfirm {
                HStack(spacing: 8) {
                    Text(L10n.tr(lang, ru: "Остановить тест?", en: "Stop test?"))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(MarkovPalette.ink)
                    Spacer()
                    MarkovCapsuleButton(L10n.tr(lang, ru: "Нет", en: "No"), role: .secondary) {
                        showStopRunConfirm = false
                    }
                    MarkovCapsuleButton(L10n.tr(lang, ru: "Остановить", en: "Stop"), role: .delete) {
                        showStopRunConfirm = false
                        supervisor.lastRunSummary = LastRunSummary(
                            outcome: .cancelled,
                            goal: supervisor.activeRunGoal ?? L10n.tr(lang, ru: "Тестовый прогон", en: "Test run"),
                            completedSteps: supervisor.currentStep,
                            totalSteps: max(supervisor.totalEstimatedSteps, max(supervisor.currentStep, 1))
                        )
                        supervisor.stopActiveRun()
                    }
                }
                .padding(.top, 2)
            } else {
                HStack(alignment: .center, spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(
                            L10n.tr(
                                lang,
                                ru: "Экранов: \(supervisor.screensFound)",
                                en: "Screens: \(supervisor.screensFound)"
                            )
                        )
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(MarkovPalette.ink)

                        Text(supervisor.selectedProfile.shortTitle(lang))
                            .font(.system(size: 12))
                            .foregroundStyle(MarkovPalette.sub)
                    }

                    Spacer()

                    MarkovCapsuleButton(
                        L10n.tr(lang, ru: "Остановить прогон…", en: "Stop run…"),
                        role: .danger
                    ) {
                        showStopRunConfirm = true
                    }
                }
                .padding(.top, 2)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(MarkovPalette.purple, in: shape)
        .overlay(shape.strokeBorder(MarkovPalette.line, lineWidth: 1))
    }

    // MARK: - 3. Mode Switcher Card (`Ядро` | `Компактный` | `Только AI`)

    private var modeSwitcherCard: some View {
        MarkovCardSurface(horizontalPadding: 10, verticalPadding: 10) {
            VStack(alignment: .leading, spacing: 7) {
                MarkovSegmentedBar(
                    options: AgentProfile.allCases,
                    selection: $supervisor.selectedProfile,
                    fullWidth: true,
                    label: { $0.compactSegmentTitle(lang) },
                    onSelect: { profile in
                        if profile == .fullAI && supervisor.hardware.totalMemoryGB < 32 && supervisor.selectedProfile != .fullAI {
                            showMenuOOMWarning = true
                        } else {
                            supervisor.selectedProfile = profile
                        }
                    }
                )

                Text(
                    supervisor.activeRunId != nil
                        ? L10n.tr(
                            lang,
                            ru: "Смена режима — со следующего прогона.",
                            en: "Mode change applies starting next run."
                        )
                        : supervisor.selectedProfile.title(lang)
                )
                .font(.system(size: 12))
                .foregroundStyle(MarkovPalette.sub)
            }
        }
    }

    // MARK: - 4. 2-Tile Telemetry Row (`h=73pt`, `gap=8pt`)

    private var telemetryTwoTileRow: some View {
        let usedStr = L10n.formatDecimal(supervisor.hardware.usedMemoryGB, decimals: 2, lang: lang)
        let freeStr = L10n.formatDecimal(supervisor.hardware.freeMemoryGB, decimals: 2, lang: lang)
        let sims = supervisor.deviceDiscovery.iosSimulators
        let totalSims = sims.count + supervisor.deviceDiscovery.androidAVDs.count
        let bootedSims = sims.filter(\.isBooted).count

        return HStack(spacing: 8) {
            telemetryTile(
                label: L10n.tr(lang, ru: "ОЗУ Mac", en: "Mac RAM"),
                value: L10n.tr(
                    lang,
                    ru: "\(usedStr) из \(supervisor.hardware.totalMemoryGB) ГБ",
                    en: "\(usedStr) of \(supervisor.hardware.totalMemoryGB) GB"
                ),
                sub: L10n.tr(
                    lang,
                    ru: "\(freeStr) ГБ свободно",
                    en: "\(freeStr) GB free"
                )
            )

            if supervisor.activeRunId != nil && supervisor.liveMirrorEnabled {
                telemetryTile(
                    label: L10n.tr(lang, ru: "Трансляция", en: "Stream"),
                    value: L10n.tr(lang, ru: "58 кадров/с", en: "58 fps"),
                    sub: L10n.tr(lang, ru: "Задержка \(supervisor.latencyMs ?? 16) мс", en: "Latency \(supervisor.latencyMs ?? 16) ms")
                )
            } else {
                telemetryTile(
                    label: L10n.tr(lang, ru: "Симуляторы", en: "Simulators"),
                    value: L10n.tr(lang, ru: "\(totalSims) доступны", en: "\(totalSims) available"),
                    sub: L10n.tr(lang, ru: "\(bootedSims) запущен", en: "\(bootedSims) booted")
                )
            }
        }
    }

    private func telemetryTile(label: String, value: String, sub: String) -> some View {
        MarkovCardSurface(horizontalPadding: 11, verticalPadding: 9) {
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.system(size: 12))
                    .foregroundStyle(MarkovPalette.sub)
                    .lineLimit(1)

                Text(value)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(MarkovPalette.ink)
                    .lineLimit(1)

                Text(sub)
                    .font(.system(size: 12))
                    .foregroundStyle(MarkovPalette.sub)
                    .lineLimit(1)
            }
        }
        .frame(height: 73)
    }

    // MARK: - 5. Commands Card (`⌘0` | `Принимать новые задачи` | `⌘Q`)

    private var commandsCard: some View {
        MarkovCardSurface(horizontalPadding: 10, verticalPadding: 6) {
            VStack(spacing: 4) {
                Button {
                    openWindow(id: "main")
                    NSApp.activate(ignoringOtherApps: true)
                } label: {
                    HStack {
                        Text(L10n.tr(lang, ru: "Открыть Марков Агент", en: "Open Markov Agent"))
                            .font(.system(size: 13))
                            .foregroundStyle(MarkovPalette.ink)
                        Spacer()
                        Text("⌘0")
                            .font(.system(size: 12))
                            .foregroundStyle(MarkovPalette.sub)
                    }
                    .frame(height: 32)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .keyboardShortcut("0", modifiers: .command)

                MarkovHairlineDivider()

                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.tr(lang, ru: "Принимать новые задачи", en: "Accept new tasks"))
                            .font(.system(size: 13))
                            .foregroundStyle(MarkovPalette.ink)

                        Text(
                            supervisor.activeRunId != nil
                                ? L10n.tr(lang, ru: "Текущий тест продолжится", en: "Current run will finish")
                                : (supervisor.acceptingTasks
                                    ? L10n.tr(lang, ru: "Приём включён", en: "Intake active")
                                    : L10n.tr(lang, ru: "Приём на паузе", en: "Intake paused"))
                        )
                        .font(.system(size: 12))
                        .foregroundStyle(MarkovPalette.sub)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    MarkovGlassSwitch(
                        isOn: $supervisor.acceptingTasks,
                        isDisabled: !supervisor.isPaired
                    )
                }
                .frame(height: 42)

                MarkovHairlineDivider()

                if showQuitDuringRunConfirm {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(L10n.tr(lang, ru: "Завершить Марков Агент?", en: "Quit Markov Agent?"))
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(MarkovPalette.ink)

                        Text(
                            L10n.tr(
                                lang,
                                ru: "Активный прогон будет отменён. Трансляция и приём новых задач прекратятся.",
                                en: "The active run will be cancelled. Streaming and task intake will stop."
                            )
                        )
                        .font(.system(size: 12))
                        .foregroundStyle(MarkovPalette.sub)
                        .fixedSize(horizontal: false, vertical: true)

                        HStack {
                            Spacer()
                            MarkovCapsuleButton(L10n.tr(lang, ru: "Отмена", en: "Cancel"), role: .secondary) {
                                showQuitDuringRunConfirm = false
                            }
                            MarkovCapsuleButton(L10n.tr(lang, ru: "Завершить агент", en: "Quit Agent"), role: .delete) {
                                NSApplication.shared.terminate(nil)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                } else {
                    Button {
                        if supervisor.activeRunId != nil {
                            showQuitDuringRunConfirm = true
                        } else {
                            NSApplication.shared.terminate(nil)
                        }
                    } label: {
                        HStack {
                            Text(L10n.tr(lang, ru: "Завершить Марков Агент", en: "Quit Markov Agent"))
                                .font(.system(size: 13))
                                .foregroundStyle(MarkovPalette.ink)
                            Spacer()
                            Text("⌘Q")
                                .font(.system(size: 12))
                                .foregroundStyle(MarkovPalette.sub)
                        }
                        .frame(height: 32)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .keyboardShortcut("q", modifiers: .command)
                }
            }
        }
    }

    private func lastOutcomeHeadline(_ outcome: LastRunSummary.Outcome) -> String {
        switch outcome {
        case .passed:
            return L10n.tr(lang, ru: "Тест пройден", en: "Test passed")
        case .failed:
            return L10n.tr(lang, ru: "Прогон не пройден", en: "Run failed")
        case .cancelled:
            return L10n.tr(lang, ru: "Прогон отменён", en: "Run cancelled")
        }
    }

    private func lastOutcomeColor(_ outcome: LastRunSummary.Outcome) -> Color {
        switch outcome {
        case .passed: return MarkovPalette.green
        case .failed: return MarkovPalette.danger
        case .cancelled: return MarkovPalette.sub
        }
    }
}
