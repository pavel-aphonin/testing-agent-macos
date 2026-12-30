import SwiftUI
import AppKit
import CoreGraphics

public struct ConnectionTabView: View {
    @Bindable var supervisor: EngineSupervisor
    public var onRequestStopAgent: () -> Void
    public var onRequestUnpairMac: () -> Void

    @State private var personalKey = ""
    @State private var keyIssue = false
    @AppStorage("markov.offerBYOK") private var hasPersonalKey = false
    @State private var revealToken: Bool = false
    @State private var showManualSetup: Bool = false
    @State private var manualTokenDraft: String = ""
    @State private var manualServerDraft: String = ""
    @State private var activeModal: ConnectionModal? = nil

    @State private var linkInputDraft: String = ""
    @State private var linkErrorText: String? = nil
    @State private var pendingConnectURL: URL? = nil
    @State private var pendingWorkspace: String = ""
    @State private var pendingServerHost: String = ""
    @State private var pendingToken: String = ""

    @State private var renameDraft: String = ""
    @State private var replaceKeyDraft: String = ""
    @State private var switchPresetDraft: ServerPreset = .vercelCloud
    @State private var switchServerURLDraft: String = ""
    @State private var showStopRunConfirmModal: Bool = false

    private enum ConnectionModal: Identifiable {
        case pasteLink
        case confirmConnect
        case renameMac
        case replaceKey
        case switchServer

        var id: String {
            switch self {
            case .pasteLink: return "pasteLink"
            case .confirmConnect: return "confirmConnect"
            case .renameMac: return "renameMac"
            case .replaceKey: return "replaceKey"
            case .switchServer: return "switchServer"
            }
        }
    }

    public init(
        supervisor: EngineSupervisor,
        onRequestStopAgent: @escaping () -> Void = {},
        onRequestUnpairMac: @escaping () -> Void = {}
    ) {
        self.supervisor = supervisor
        self.onRequestStopAgent = onRequestStopAgent
        self.onRequestUnpairMac = onRequestUnpairMac
    }

    @AppStorage("markov.offerLinkedModels") private var offerLinkedModels = false

    private var lang: AppLanguage { supervisor.language }

    private var personalModelSettings: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 10) {
                Text(L10n.tr(lang, ru: "Личные ключи", en: "Personal keys")).font(.headline)
                Toggle(L10n.tr(lang, ru: "Предлагать модель из профиля", en: "Offer the model selected in my profile"), isOn: $offerLinkedModels)
                Text(L10n.tr(lang,
                    ru: "В профиле подключите ключ с этого Mac и выберите модель для планировщика. После перезапуска агент запросит согласие перед каждым демо. Запросы оплачиваются с вашего счёта у провайдера.",
                    en: "Link a key from this Mac and choose a planner in your profile. After restart, the agent asks before each demo. Your provider bills your account."))
                    .font(.caption).foregroundStyle(.secondary)
                Text(L10n.tr(lang, ru: "Ключ OpenAI для импорта в профиль", en: "OpenAI key for profile import")).font(.subheadline)
                if hasPersonalKey {
                    Label(L10n.tr(lang, ru: "Ключ сохранён", en: "Key saved"), systemImage: "key.fill")
                    Button(L10n.tr(lang, ru: "Удалить ключ", en: "Remove key"), role: .destructive) {
                        keyIssue = !KeychainStore.removePersonalKey()
                        if !keyIssue { hasPersonalKey = false }
                    }
                } else {
                    HStack {
                        SecureField("sk-…", text: $personalKey)
                            .accessibilityLabel(L10n.tr(lang, ru: "Ключ API OpenAI", en: "OpenAI API key"))
                        Button(L10n.tr(lang, ru: "Сохранить", en: "Save")) {
                            keyIssue = !KeychainStore.savePersonalKey(personalKey)
                            personalKey = ""
                            if !keyIssue { hasPersonalKey = true }
                        }.disabled(personalKey.isEmpty)
                    }
                }
                if keyIssue {
                    Text(L10n.tr(lang, ru: "Проверьте формат ключа и доступ к Связке ключей.", en: "Check the key format and Keychain access."))
                        .font(.caption).foregroundStyle(.red)
                }
            }.frame(maxWidth: .infinity, alignment: .leading)
        }.onDisappear { personalKey = "" }
    }

    public var body: some View {
        ZStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if supervisor.isPaired {
                        if supervisor.activeRunId != nil {
                            activeRunInWindowContent
                        } else {
                            pairedConnectionContent
                            personalModelSettings
                            Toggle(L10n.tr(lang, ru: "Только локальные демо", en: "Local demos only"),
                                   isOn: $supervisor.localDemoOnly)
                            Text(L10n.tr(lang,
                                ru: "После перезапуска агент будет принимать задания только с этого Mac. В ожидании он не опрашивает сервер.",
                                en: "After restart, the agent will only accept jobs from this Mac and will stop polling while idle."))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    } else {
                        unpairedOnboardingContent
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 18)
            }

            if let modal = activeModal {
                modalOverlay(for: modal)
            }

            if showStopRunConfirmModal {
                MarkovModalDialog(
                    title: L10n.tr(lang, ru: "Остановить текущий прогон?", en: "Stop Current Test Run?"),
                    width: 392,
                    onDismiss: { showStopRunConfirmModal = false }
                ) {
                    Text(
                        L10n.tr(
                            lang,
                            ru: "Выполнение сценария будет прервано, а собранные шаги и скриншоты сохранятся в отчёте запуска.",
                            en: "Scenario execution will stop and all captured steps and screenshots will be saved to the run report."
                        )
                    )
                    .font(.system(size: 13))
                    .foregroundStyle(MarkovPalette.sub)
                    .fixedSize(horizontal: false, vertical: true)
                } actionsContent: {
                    MarkovCapsuleButton(L10n.tr(lang, ru: "Продолжить", en: "Keep Running"), role: .secondary) {
                        showStopRunConfirmModal = false
                    }
                    MarkovCapsuleButton(L10n.tr(lang, ru: "Остановить прогон", en: "Stop Run"), role: .delete) {
                        showStopRunConfirmModal = false
                        supervisor.lastRunSummary = LastRunSummary(
                            outcome: .cancelled,
                            goal: supervisor.activeRunGoal ?? L10n.tr(lang, ru: "Тестовый прогон", en: "Test run"),
                            completedSteps: supervisor.currentStep,
                            totalSteps: max(supervisor.totalEstimatedSteps, max(supervisor.currentStep, 1))
                        )
                        supervisor.stopActiveRun()
                    }
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .markovOpenSwitchServerModal)) { _ in
            switchPresetDraft = supervisor.selectedPreset
            switchServerURLDraft = supervisor.serverURL
            activeModal = .switchServer
        }
    }

    // MARK: - `6.23` Active Run Inside Main Window (1:1 Figma)

    @ViewBuilder
    private var activeRunInWindowContent: some View {
        let total = max(supervisor.totalEstimatedSteps, max(supervisor.currentStep, 1))
        let ratio = min(max(Double(supervisor.currentStep) / Double(total), 0.08), 1.0)
        let simTitle = supervisor.activeSimulator ?? "iPhone 18 Pro"

        MarkovCardSurface(horizontalPadding: 16, verticalPadding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(
                        supervisor.activeRunGoal?.isEmpty == false
                            ? supervisor.activeRunGoal!
                            : L10n.tr(lang, ru: "Активный тестовый прогон", en: "Active test run")
                    )
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(MarkovPalette.ink)
                    .lineLimit(1)

                    Text("\(simTitle) · \(supervisor.workspaceName)")
                        .font(.system(size: 12))
                        .foregroundStyle(MarkovPalette.sub)
                        .lineLimit(1)
                }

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

                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(
                            L10n.tr(
                                lang,
                                ru: "Выполнено \(supervisor.currentStep) из \(total)",
                                en: "Completed \(supervisor.currentStep) of \(total)"
                            )
                        )
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(MarkovPalette.ink)

                        Text(
                            supervisor.activeStepActionSummary
                                ?? "\(supervisor.selectedProfile.title(lang)) · \(L10n.tr(lang, ru: "экранов: \(supervisor.screensFound)", en: "screens: \(supervisor.screensFound)"))"
                        )
                        .font(.system(size: 12))
                        .foregroundStyle(MarkovPalette.sub)
                        .lineLimit(1)
                    }

                    Spacer()

                    MarkovCapsuleButton(
                        L10n.tr(lang, ru: "Остановить прогон…", en: "Stop run…"),
                        role: .danger
                    ) {
                        showStopRunConfirmModal = true
                    }
                }
            }
        }

        MarkovSectionHeader(L10n.tr(lang, ru: "Управление задачами", en: "Task controls"))

        MarkovCardSurface(horizontalPadding: 16, verticalPadding: 8) {
            VStack(spacing: 6) {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(L10n.tr(lang, ru: "Принимать новые задачи", en: "Accept new tasks"))
                            .font(.system(size: 13))
                            .foregroundStyle(MarkovPalette.ink)
                        Text(
                            L10n.tr(
                                lang,
                                ru: "Если выключить, агент завершит текущий прогон.",
                                en: "If turned off, the agent finishes the current run first."
                            )
                        )
                        .font(.system(size: 12))
                        .foregroundStyle(MarkovPalette.sub)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    MarkovGlassSwitch(isOn: $supervisor.acceptingTasks)
                }
                .frame(height: 46)

                if supervisor.liveMirrorEnabled {
                    MarkovHairlineDivider()

                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(L10n.tr(lang, ru: "В эфире · \(simTitle)", en: "Live stream · \(simTitle)"))
                                .font(.system(size: 13))
                                .foregroundStyle(MarkovPalette.ink)
                            Text(L10n.tr(lang, ru: "\(supervisor.workspaceName) · 58 кадров/с", en: "\(supervisor.workspaceName) · 58 fps"))
                                .font(.system(size: 12))
                                .foregroundStyle(MarkovPalette.sub)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)

                        MarkovCapsuleButton(
                            L10n.tr(lang, ru: "Остановить эфир", en: "Stop stream"),
                            role: .secondary
                        ) {
                            supervisor.stopBroadcastStream()
                        }
                    }
                    .frame(height: 46)
                }

                MarkovHairlineDivider()

                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(L10n.tr(lang, ru: "Сменить режим", en: "Change mode"))
                            .font(.system(size: 13))
                            .foregroundStyle(MarkovPalette.ink)
                        Text(
                            L10n.tr(
                                lang,
                                ru: "Изменение вступит в силу со следующего запуска.",
                                en: "Mode changes take effect on the next test run."
                            )
                        )
                        .font(.system(size: 12))
                        .foregroundStyle(MarkovPalette.sub)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    MarkovCapsuleButton(
                        L10n.tr(lang, ru: "Выбрать…", en: "Select…"),
                        role: .secondary
                    ) {
                        supervisor.selectedTab = .models
                    }
                }
                .frame(height: 46)

                MarkovHairlineDivider()

                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(L10n.tr(lang, ru: "Подключение", en: "Workspace pairing"))
                            .font(.system(size: 13))
                            .foregroundStyle(MarkovPalette.ink)
                        Text(
                            L10n.tr(
                                lang,
                                ru: "Отвязать Mac можно после завершения теста.",
                                en: "Unpairing is available once the active run finishes."
                            )
                        )
                        .font(.system(size: 12))
                        .foregroundStyle(MarkovPalette.sub)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    MarkovCapsuleButton(
                        L10n.tr(lang, ru: "Отвязать Mac…", en: "Unpair Mac…"),
                        role: .danger
                    ) {
                        onRequestUnpairMac()
                    }
                }
                .frame(height: 46)
            }
        }
    }

    // MARK: - `2.01–2.24` Paired Connection State (1:1 Figma)

    @ViewBuilder
    private var pairedConnectionContent: some View {
        // 1. Workspace & Server Card (`r=12`, `px=16`, `py=14`, `gap=12`)
        MarkovCardSurface(horizontalPadding: 16, verticalPadding: 14) {
            VStack(spacing: 12) {
                // Row 1 (`h=46`): Status box + Workspace title + latency + "Проверить связь" / "Повторить"
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(
                                supervisor.hasNetworkError
                                    ? MarkovPalette.negative
                                    : (supervisor.isAgentServiceStopped ? MarkovPalette.chip : MarkovPalette.positive)
                            )
                            .frame(width: 38, height: 38)

                        if supervisor.hasNetworkError {
                            Image(systemName: "arrow.left.arrow.right")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(MarkovPalette.danger)
                        } else {
                            Circle()
                                .fill(
                                    supervisor.isAgentServiceStopped
                                        ? MarkovPalette.switchOff
                                        : MarkovPalette.live
                                )
                                .frame(width: 18, height: 18)
                        }
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text(supervisor.workspaceName)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(MarkovPalette.ink)
                            .lineLimit(1)

                        Text(serverLatencySubtitle)
                            .font(.system(size: 12))
                            .foregroundStyle(MarkovPalette.sub)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    MarkovCapsuleButton(
                        supervisor.isTestingConnection
                            ? L10n.tr(lang, ru: "Проверка…", en: "Testing…")
                            : (supervisor.hasNetworkError
                                ? L10n.tr(lang, ru: "Повторить", en: "Retry")
                                : L10n.tr(lang, ru: "Проверить связь", en: "Test connection")),
                        role: supervisor.hasNetworkError ? .primary : .secondary,
                        minWidth: supervisor.hasNetworkError ? 104 : 128,
                        isDisabled: supervisor.isTestingConnection
                    ) {
                        Task {
                            let ok = await supervisor.testHeartbeatConnection()
                            if ok {
                                supervisor.flashFeedback(
                                    L10n.tr(lang, ru: "Связь проверена", en: "Connection verified")
                                )
                            }
                        }
                    }
                }
                .frame(height: 46)

                MarkovHairlineDivider()

                // Row 2 (`h=32`): Сервер + Облако pill + clean host + circular copy icon
                HStack(spacing: 8) {
                    Text(L10n.tr(lang, ru: "Сервер", en: "Server"))
                        .font(.system(size: 13))
                        .foregroundStyle(MarkovPalette.ink)

                    Spacer(minLength: 8)

                    MarkovStatusPill(supervisor.selectedPreset.title(lang), tone: .blue)

                    Text(supervisor.cleanServerHost)
                        .font(.system(size: 12))
                        .foregroundStyle(MarkovPalette.sub)
                        .lineLimit(1)

                    MarkovCircleIconButton(
                        symbolName: "doc.on.doc",
                        symbolSize: 12.5,
                        accessibilityTitle: L10n.tr(lang, ru: "Копировать адрес", en: "Copy address")
                    ) {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(supervisor.normalizedServerURL, forType: .string)
                        supervisor.flashFeedback(L10n.tr(lang, ru: "Адрес скопирован", en: "Address copied"))
                    }
                }
                .frame(height: 32)
            }
        }

        // 2. Section: `Этот Mac` (`13pt Semibold`)
        MarkovSectionHeader(L10n.tr(lang, ru: "Этот Mac", en: "This Mac"))

        MarkovCardSurface(horizontalPadding: 16, verticalPadding: 10) {
            VStack(spacing: 6) {
                // Row 1: Имя компьютера + Изменить…
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(L10n.tr(lang, ru: "Имя компьютера", en: "Computer name"))
                            .font(.system(size: 13))
                            .foregroundStyle(MarkovPalette.ink)

                        Text(supervisor.runnerName)
                            .font(.system(size: 12))
                            .foregroundStyle(MarkovPalette.sub)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    MarkovCapsuleButton(
                        L10n.tr(lang, ru: "Изменить…", en: "Edit…"),
                        role: .secondary,
                        minWidth: 94
                    ) {
                        renameDraft = supervisor.runnerName
                        activeModal = .renameMac
                    }
                }
                .frame(height: 46)

                MarkovHairlineDivider()

                // Row 2: Ключ доступа + ••••••••••• 8A4C + eye + copy + Заменить…
                HStack(spacing: 6) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(L10n.tr(lang, ru: "Ключ доступа", en: "Access key"))
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(MarkovPalette.ink)

                        Text(L10n.tr(lang, ru: "Хранится в Связке ключей", en: "Stored in Keychain"))
                            .font(.system(size: 12))
                            .foregroundStyle(MarkovPalette.sub)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Text(
                        revealToken
                            ? supervisor.runnerToken
                            : EngineSupervisor.maskedToken(supervisor.runnerToken)
                    )
                    .font(.system(size: 12))
                    .foregroundStyle(MarkovPalette.ink)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .frame(maxWidth: 180, alignment: .trailing)
                    .padding(.trailing, 4)

                    MarkovCircleIconButton(
                        symbolName: revealToken ? "eye.slash" : "eye",
                        symbolSize: 12.5,
                        isSelected: revealToken,
                        accessibilityTitle: L10n.tr(lang, ru: "Показать ключ", en: "Reveal key")
                    ) {
                        revealToken.toggle()
                    }

                    MarkovCircleIconButton(
                        symbolName: "doc.on.doc",
                        symbolSize: 12.5,
                        accessibilityTitle: L10n.tr(lang, ru: "Скопировать ключ", en: "Copy key")
                    ) {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(supervisor.runnerToken, forType: .string)
                        supervisor.flashFeedback(L10n.tr(lang, ru: "Ключ скопирован", en: "Key copied"))
                    }

                    MarkovCapsuleButton(
                        L10n.tr(lang, ru: "Заменить…", en: "Replace…"),
                        role: .secondary,
                        minWidth: 94
                    ) {
                        replaceKeyDraft = ""
                        activeModal = .replaceKey
                    }
                }
                .frame(height: 46)
            }
        }

        // 3. Section: `Работа в фоне` + trailing `Остановить агент…` / `Запустить агент`
        MarkovSectionHeader(L10n.tr(lang, ru: "Работа в фоне", en: "Background activity")) {
            Button {
                if !supervisor.isAgentServiceStopped {
                    onRequestStopAgent()
                } else {
                    supervisor.isAgentServiceStopped = false
                    supervisor.acceptingTasks = true
                    Task { await supervisor.startEngine() }
                }
            } label: {
                Text(
                    !supervisor.isAgentServiceStopped
                        ? L10n.tr(lang, ru: "Остановить агент…", en: "Stop agent…")
                        : L10n.tr(lang, ru: "Запустить агент", en: "Start agent")
                )
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(MarkovPalette.blue)
            }
            .buttonStyle(.plain)
        }

        MarkovCardSurface(horizontalPadding: 16, verticalPadding: 8) {
            VStack(spacing: 6) {
                // Switch 1: Принимать новые задачи
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(L10n.tr(lang, ru: "Принимать новые задачи", en: "Accept new tasks"))
                            .font(.system(size: 13))
                            .foregroundStyle(MarkovPalette.ink)
                        Text(
                            supervisor.isAgentServiceStopped
                                ? L10n.tr(lang, ru: "Сначала запустите агент.", en: "Start the agent service first.")
                                : (supervisor.hasNetworkError
                                    ? L10n.tr(lang, ru: "Ожидаем восстановления связи.", en: "Waiting for connection to recover.")
                                    : (supervisor.acceptingTasks
                                        ? L10n.tr(
                                            lang,
                                            ru: "Агент ожидает тесты из рабочего пространства.",
                                            en: "Awaiting test runs from your workspace."
                                        )
                                        : L10n.tr(
                                            lang,
                                            ru: "Приём новых тестов приостановлен.",
                                            en: "Task intake is currently paused."
                                        )))
                        )
                        .font(.system(size: 12))
                        .foregroundStyle(MarkovPalette.sub)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    MarkovGlassSwitch(
                        isOn: $supervisor.acceptingTasks,
                        isDisabled: supervisor.isAgentServiceStopped
                    )
                }
                .frame(height: 46)

                MarkovHairlineDivider()

                // Switch 2: Запускать Марков Агент при входе
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(L10n.tr(lang, ru: "Запускать Марков Агент при входе", en: "Launch Markov Agent at login"))
                            .font(.system(size: 13))
                            .foregroundStyle(MarkovPalette.ink)
                        Text(
                            L10n.tr(
                                lang,
                                ru: "Приём задач зависит от настройки выше.",
                                en: "Task intake follows the setting above."
                            )
                        )
                        .font(.system(size: 12))
                        .foregroundStyle(MarkovPalette.sub)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    MarkovGlassSwitch(
                        isOn: Binding(
                            get: { supervisor.launchAtLoginEnabled },
                            set: { supervisor.setLaunchAtLogin($0) }
                        )
                    )
                }
                .frame(height: 46)

                MarkovHairlineDivider()

                // Switch 3: Разрешить трансляцию симулятора
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(L10n.tr(lang, ru: "Разрешить трансляцию симулятора", en: "Allow simulator streaming"))
                            .font(.system(size: 13))
                            .foregroundStyle(MarkovPalette.ink)
                        Text(
                            L10n.tr(
                                lang,
                                ru: "Только окно устройства и только во время прогона.",
                                en: "Device window only and strictly during an active run."
                            )
                        )
                        .font(.system(size: 12))
                        .foregroundStyle(MarkovPalette.sub)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    MarkovGlassSwitch(
                        isOn: Binding(
                            get: { supervisor.liveMirrorEnabled },
                            set: { enabled in
                                if enabled && !supervisor.deviceDiscovery.screenCaptureGranted {
                                    supervisor.deviceDiscovery.requestScreenCapturePermission()
                                }
                                supervisor.liveMirrorEnabled = enabled
                                BroadcastHUDController.shared.syncVisibility(supervisor: supervisor)
                            }
                        )
                    )
                }
                .frame(height: 46)
            }
        }

        // Bottom state pill (`2.04 Нет сети` / `2.08 Агент остановлен`)
        if supervisor.hasNetworkError {
            MarkovStatusPill(
                L10n.tr(lang, ru: "Сеть недоступна · задачи не принимаются", en: "Network unavailable · tasks paused"),
                tone: .danger,
                height: 26
            )
        } else if supervisor.isAgentServiceStopped {
            MarkovStatusPill(
                L10n.tr(lang, ru: "Агент остановлен", en: "Agent stopped"),
                tone: .blue,
                height: 26
            )
        }
    }

    // MARK: - `1.01–1.18` Unpaired First-Run Onboarding State (1:1 Figma)

    @ViewBuilder
    private var unpairedOnboardingContent: some View {
        // 1. Hero Pairing Card (`1.01`)
        MarkovCardSurface(horizontalPadding: 16, verticalPadding: 14) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    MarkovGlassEmblemView(size: 32)

                    VStack(alignment: .leading, spacing: 3) {
                        Text(L10n.tr(lang, ru: "Подключите этот Mac", en: "Connect this Mac"))
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(MarkovPalette.ink)

                        Text(
                            L10n.tr(
                                lang,
                                ru: "Войдите в Марков и выберите «Узлы Mac» → «Подключить Mac».",
                                en: "Sign in to Markov and choose “Mac Nodes” → “Connect Mac”."
                            )
                        )
                        .font(.system(size: 12))
                        .foregroundStyle(MarkovPalette.sub)
                    }
                }

                HStack(spacing: 8) {
                    MarkovCapsuleButton(
                        L10n.tr(lang, ru: "Открыть Марков в браузере", en: "Open Markov in Browser"),
                        role: .primary
                    ) {
                        openWebRunnersPage()
                    }

                    MarkovCapsuleButton(
                        L10n.tr(lang, ru: "Вставить ссылку…", en: "Paste link…"),
                        role: .secondary
                    ) {
                        if let clip = NSPasteboard.general.string(forType: .string)?
                            .trimmingCharacters(in: .whitespacesAndNewlines),
                           clip.lowercased().hasPrefix("markov://") {
                            linkInputDraft = clip
                        } else {
                            linkInputDraft = ""
                        }
                        linkErrorText = nil
                        activeModal = .pasteLink
                    }

                    MarkovCapsuleButton(
                        showManualSetup
                            ? L10n.tr(lang, ru: "Свернуть", en: "Collapse")
                            : L10n.tr(lang, ru: "Настроить вручную", en: "Configure manually"),
                        role: .secondary
                    ) {
                        manualServerDraft = supervisor.serverURL
                        withAnimation(.interactiveSpring(response: 0.22, dampingFraction: 0.86)) {
                            showManualSetup.toggle()
                        }
                    }
                }
            }
        }

        // 2. Expandable Manual Setup Card (`1.06–1.10`)
        if showManualSetup {
            MarkovCardSurface(horizontalPadding: 16, verticalPadding: 12) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        Text(L10n.tr(lang, ru: "Сервер", en: "Server"))
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(MarkovPalette.ink)

                        Spacer()

                        MarkovSegmentedBar(
                            options: ServerPreset.allCases,
                            selection: $supervisor.selectedPreset,
                            fullWidth: false,
                            label: { $0.title(lang) },
                            onSelect: { preset in
                                supervisor.applyPreset(preset)
                                manualServerDraft = supervisor.serverURL
                            }
                        )
                    }

                    if supervisor.selectedPreset != .vercelCloud {
                        HStack(spacing: 10) {
                            Text(L10n.tr(lang, ru: "Адрес API", en: "API URL"))
                                .font(.system(size: 13))
                                .foregroundStyle(MarkovPalette.ink)

                            Spacer()

                            MarkovTextFieldBox(
                                supervisor.selectedPreset == .localBench
                                    ? "http://127.0.0.1:8000"
                                    : "https://markov.company.ru",
                                text: $supervisor.serverURL,
                                height: 32,
                                isMonospaced: true
                            )
                            .frame(width: 280)
                        }
                    }

                    HStack(spacing: 8) {
                        Text(L10n.tr(lang, ru: "Ключ узла", en: "Node key"))
                            .font(.system(size: 13))
                            .foregroundStyle(MarkovPalette.ink)

                        Spacer()

                        MarkovTextFieldBox(
                            L10n.tr(lang, ru: "Введите ключ", en: "Enter key"),
                            text: $manualTokenDraft,
                            leadingIcon: "lock",
                            height: 32,
                            isFocusedAccent: true,
                            onSubmitAction: { prepareManualConnectConfirmation() }
                        )
                        .frame(width: 224)

                        MarkovCapsuleButton(
                            L10n.tr(lang, ru: "Вставить", en: "Paste"),
                            role: .secondary
                        ) {
                            if let clip = NSPasteboard.general.string(forType: .string)?
                                .trimmingCharacters(in: .whitespacesAndNewlines),
                               !clip.isEmpty {
                                if clip.lowercased().hasPrefix("markov://") {
                                    linkInputDraft = clip
                                    validateAndStageDeepLink(clip)
                                } else {
                                    manualTokenDraft = clip
                                }
                            }
                        }
                    }

                    HStack {
                        Text(
                            L10n.tr(
                                lang,
                                ru: "Ключ сохранится после проверки.",
                                en: "The key is saved after server verification."
                            )
                        )
                        .font(.system(size: 12))
                        .foregroundStyle(MarkovPalette.sub)

                        Spacer()

                        MarkovCapsuleButton(
                            L10n.tr(lang, ru: "Подключить Mac", en: "Connect Mac"),
                            role: .primary,
                            isDisabled: manualTokenDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        ) {
                            prepareManualConnectConfirmation()
                        }
                    }
                }
            }
        }

        // 3. Section: `Готовность Mac` (`1.01`)
        MarkovSectionHeader(L10n.tr(lang, ru: "Готовность Mac", en: "Mac readiness")) {
            Text(
                L10n.tr(
                    lang,
                    ru: "Остальные разделы откроются после подключения.",
                    en: "Other sections unlock after connecting."
                )
            )
            .font(.system(size: 12))
            .foregroundStyle(MarkovPalette.sub)
        }

        MarkovCardSurface(horizontalPadding: 16, verticalPadding: 8) {
            VStack(spacing: 6) {
                // Row 1: Xcode и инструменты
                HStack(spacing: 12) {
                    Image(systemName: "cpu")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(MarkovPalette.blue)
                        .frame(width: 18)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.tr(lang, ru: "Xcode и инструменты", en: "Xcode & developer tools"))
                            .font(.system(size: 13))
                            .foregroundStyle(MarkovPalette.ink)
                        Text(
                            supervisor.hardware.xcodeAvailable
                                ? L10n.tr(lang, ru: "Версия 27.3 · инструменты доступны", en: "Version 27.3 · tools available")
                                : L10n.tr(lang, ru: "Установите Xcode Command Line Tools", en: "Install Xcode Command Line Tools")
                        )
                        .font(.system(size: 12))
                        .foregroundStyle(MarkovPalette.sub)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    MarkovStatusPill(
                        supervisor.hardware.xcodeAvailable
                            ? L10n.tr(lang, ru: "Готово", en: "Ready")
                            : L10n.tr(lang, ru: "Нет Xcode", en: "Missing"),
                        tone: supervisor.hardware.xcodeAvailable ? .positive : .warning
                    )
                }
                .frame(height: 46)

                MarkovHairlineDivider()

                // Row 2: Симуляторы
                let simCount = supervisor.deviceDiscovery.iosSimulators.count + supervisor.deviceDiscovery.androidAVDs.count
                HStack(spacing: 12) {
                    Image(systemName: "iphone")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(MarkovPalette.blue)
                        .frame(width: 18)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.tr(lang, ru: "Симуляторы", en: "Simulators"))
                            .font(.system(size: 13))
                            .foregroundStyle(MarkovPalette.ink)
                        Text(
                            L10n.tr(
                                lang,
                                ru: "\(L10n.pluralRU(simCount, one: "устройство доступно", few: "устройства доступны", many: "устройств доступны")) для запуска",
                                en: "\(simCount) devices available to boot"
                            )
                        )
                        .font(.system(size: 12))
                        .foregroundStyle(MarkovPalette.sub)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    MarkovStatusPill(
                        simCount > 0
                            ? L10n.tr(lang, ru: "Готово", en: "Ready")
                            : L10n.tr(lang, ru: "Нет устройств", en: "None"),
                        tone: simCount > 0 ? .positive : .warning
                    )
                }
                .frame(height: 46)

                MarkovHairlineDivider()

                // Row 3: Запись экрана
                HStack(spacing: 12) {
                    Image(systemName: "video")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(MarkovPalette.blue)
                        .frame(width: 18)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.tr(lang, ru: "Запись экрана", en: "Screen Recording"))
                            .font(.system(size: 13))
                            .foregroundStyle(MarkovPalette.ink)
                        Text(
                            supervisor.deviceDiscovery.screenCaptureGranted
                                ? L10n.tr(lang, ru: "Разрешение предоставлено в macOS", en: "Permission granted in macOS")
                                : L10n.tr(lang, ru: "Потребуется при первой трансляции.", en: "Requested on first live stream.")
                        )
                        .font(.system(size: 12))
                        .foregroundStyle(MarkovPalette.sub)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    if supervisor.deviceDiscovery.screenCaptureGranted {
                        MarkovStatusPill(L10n.tr(lang, ru: "Готово", en: "Ready"), tone: .positive)
                    } else {
                        MarkovCapsuleButton(
                            L10n.tr(lang, ru: "Настроить", en: "Configure"),
                            role: .secondary
                        ) {
                            supervisor.deviceDiscovery.requestScreenCapturePermission()
                        }
                    }
                }
                .frame(height: 46)
            }
        }

        // 4. Bottom Permission Callout (`1.01`, shown when manual card is collapsed)
        if !showManualSetup {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "arrow.left.arrow.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(MarkovPalette.blue)
                    .padding(.top, 2)

                VStack(alignment: .leading, spacing: 3) {
                    Text(L10n.tr(lang, ru: "Только с вашего разрешения", en: "Only with your permission"))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(MarkovPalette.blue)

                    Text(
                        L10n.tr(
                            lang,
                            ru: "Сначала вы увидите адрес сервера и название рабочего пространства. Видео не передаётся автоматически.",
                            en: "You will review the server address and workspace name before connecting. Video is never streamed automatically."
                        )
                    )
                    .font(.system(size: 12))
                    .foregroundStyle(MarkovPalette.sub)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                MarkovPalette.active,
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
        }
    }

    // MARK: - 1:1 Figma Modals (`1.03`, `1.12`, `2.13`, `2.16`, `2.19`)

    @ViewBuilder
    private func modalOverlay(for modal: ConnectionModal) -> some View {
        switch modal {
        case .pasteLink:
            MarkovModalDialog(
                title: L10n.tr(lang, ru: "Ссылка подключения", en: "Connection Link"),
                width: 404,
                onDismiss: { activeModal = nil }
            ) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(
                        L10n.tr(
                            lang,
                            ru: "Вставьте ссылку из раздела «Узлы Mac». После проверки вы сможете подтвердить рабочее пространство.",
                            en: "Paste the link from “Mac Nodes”. After verification you can confirm the workspace."
                        )
                    )
                    .font(.system(size: 13))
                    .foregroundStyle(MarkovPalette.sub)
                    .fixedSize(horizontal: false, vertical: true)

                    MarkovTextFieldBox(
                        "markov://connect/••••••",
                        text: $linkInputDraft,
                        leadingIcon: "link",
                        height: 34,
                        isFocusedAccent: true,
                        onSubmitAction: { validateAndStageDeepLink(linkInputDraft) }
                    )

                    if let err = linkErrorText {
                        Text(err)
                            .font(.system(size: 12))
                            .foregroundStyle(MarkovPalette.danger)
                    }
                }
            } actionsContent: {
                MarkovCapsuleButton(L10n.tr(lang, ru: "Отмена", en: "Cancel"), role: .secondary) {
                    activeModal = nil
                }
                MarkovCapsuleButton(
                    L10n.tr(lang, ru: "Проверить ссылку", en: "Verify Link"),
                    role: .primary
                ) {
                    validateAndStageDeepLink(linkInputDraft)
                }
            }

        case .confirmConnect:
            MarkovModalDialog(
                title: L10n.tr(lang, ru: "Подключить этот Mac?", en: "Connect This Mac?"),
                width: 404,
                onDismiss: { activeModal = nil }
            ) {
                VStack(alignment: .leading, spacing: 12) {
                    Text(
                        L10n.tr(
                            lang,
                            ru: "Агент сможет принимать тесты из выбранного пространства. Запись экрана останется выключенной.",
                            en: "The agent will accept test runs from this workspace. Screen recording stays off until enabled."
                        )
                    )
                    .font(.system(size: 13))
                    .foregroundStyle(MarkovPalette.sub)
                    .fixedSize(horizontal: false, vertical: true)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(pendingWorkspace)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(MarkovPalette.ink)

                        Text(supervisor.runnerName)
                            .font(.system(size: 12))
                            .foregroundStyle(MarkovPalette.sub)

                        Text(pendingServerHost)
                            .font(.system(size: 12))
                            .foregroundStyle(MarkovPalette.blue)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        MarkovPalette.field,
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(MarkovPalette.line, lineWidth: 1)
                    )
                }
            } actionsContent: {
                MarkovCapsuleButton(L10n.tr(lang, ru: "Отмена", en: "Cancel"), role: .secondary) {
                    activeModal = nil
                }
                MarkovCapsuleButton(
                    L10n.tr(lang, ru: "Подключить", en: "Connect"),
                    role: .primary
                ) {
                    commitPendingConnection()
                }
            }

        case .renameMac:
            MarkovModalDialog(
                title: L10n.tr(lang, ru: "Имя этого Mac", en: "Name of This Mac"),
                width: 396,
                onDismiss: { activeModal = nil }
            ) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(
                        L10n.tr(
                            lang,
                            ru: "Это имя увидят участники пространства «\(supervisor.workspaceName)».",
                            en: "Members of “\(supervisor.workspaceName)” will see this name."
                        )
                    )
                    .font(.system(size: 13))
                    .foregroundStyle(MarkovPalette.sub)
                    .fixedSize(horizontal: false, vertical: true)

                    MarkovTextFieldBox(
                        "MacBook Pro · QA",
                        text: $renameDraft,
                        height: 34,
                        isFocusedAccent: true,
                        onSubmitAction: { saveRenamedMac() }
                    )
                }
            } actionsContent: {
                MarkovCapsuleButton(L10n.tr(lang, ru: "Отмена", en: "Cancel"), role: .secondary) {
                    activeModal = nil
                }
                MarkovCapsuleButton(
                    L10n.tr(lang, ru: "Сохранить", en: "Save"),
                    role: .primary,
                    isDisabled: renameDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ) {
                    saveRenamedMac()
                }
            }

        case .replaceKey:
            MarkovModalDialog(
                title: L10n.tr(lang, ru: "Заменить ключ доступа?", en: "Replace Access Key?"),
                width: 404,
                onDismiss: { activeModal = nil }
            ) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(
                        L10n.tr(
                            lang,
                            ru: "Новый ключ заработает после проверки сервера. До этого сохранится прежний ключ.",
                            en: "The new key activates after server verification. Until then, your previous key stays active."
                        )
                    )
                    .font(.system(size: 13))
                    .foregroundStyle(MarkovPalette.sub)
                    .fixedSize(horizontal: false, vertical: true)

                    MarkovTextFieldBox(
                        "••••••••••• 7B2C",
                        text: $replaceKeyDraft,
                        leadingIcon: "lock",
                        height: 34,
                        isFocusedAccent: true,
                        onSubmitAction: { commitReplacedKey() }
                    )
                }
            } actionsContent: {
                MarkovCapsuleButton(L10n.tr(lang, ru: "Отмена", en: "Cancel"), role: .secondary) {
                    activeModal = nil
                }
                MarkovCapsuleButton(
                    L10n.tr(lang, ru: "Проверить и заменить", en: "Verify & Replace"),
                    role: .primary,
                    isDisabled: replaceKeyDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ) {
                    commitReplacedKey()
                }
            }

        case .switchServer:
            MarkovModalDialog(
                title: L10n.tr(lang, ru: "Сменить сервер", en: "Switch Server"),
                width: 416,
                onDismiss: { activeModal = nil }
            ) {
                VStack(alignment: .leading, spacing: 10) {
                    MarkovSegmentedBar(
                        options: ServerPreset.allCases,
                        selection: $switchPresetDraft,
                        fullWidth: true,
                        label: { $0.title(lang) },
                        onSelect: { preset in
                            switchPresetDraft = preset
                            if let def = preset.defaultURL {
                                switchServerURLDraft = def
                            }
                        }
                    )

                    MarkovTextFieldBox(
                        "https://api.markovagent.app",
                        text: $switchServerURLDraft,
                        height: 34,
                        isFocusedAccent: true,
                        isMonospaced: true
                    )
                }
            } actionsContent: {
                MarkovCapsuleButton(L10n.tr(lang, ru: "Отмена", en: "Cancel"), role: .secondary) {
                    activeModal = nil
                }
                MarkovCapsuleButton(
                    L10n.tr(lang, ru: "Сохранить", en: "Save"),
                    role: .primary
                ) {
                    supervisor.selectedPreset = switchPresetDraft
                    supervisor.serverURL = switchServerURLDraft
                    activeModal = nil
                    Task { await supervisor.testHeartbeatConnection() }
                }
            }
        }
    }

    // MARK: - Helpers

    private var serverLatencySubtitle: String {
        if supervisor.hasNetworkError {
            return L10n.tr(
                lang,
                ru: "Нет связи с сервером · проверьте адрес или сеть",
                en: "No connection to server · check address or network"
            )
        }
        let ms = supervisor.latencyMs ?? 14
        if supervisor.isAgentServiceStopped {
            return L10n.tr(lang, ru: "Ответ сервера \(ms) мс · служба остановлена", en: "Server response \(ms) ms · service stopped")
        }
        if !supervisor.acceptingTasks {
            return L10n.tr(lang, ru: "Приём новых тестов приостановлен", en: "New task intake paused")
        }
        return L10n.tr(
            lang,
            ru: "Ответ сервера \(ms) мс · в сети",
            en: "Server response \(ms) ms · online"
        )
    }

    private func openWebRunnersPage() {
        let webBase: String
        if supervisor.selectedPreset == .vercelCloud {
            webBase = "https://app.markovagent.app/runners"
        } else {
            webBase = supervisor.normalizedServerURL.replacingOccurrences(of: ":8000", with: ":3000") + "/runners"
        }
        if let url = URL(string: webBase) {
            NSWorkspace.shared.open(url)
        }
    }

    private func validateAndStageDeepLink(_ raw: String) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.lowercased().hasPrefix("markov://"),
              let url = URL(string: trimmed),
              let comps = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            linkErrorText = L10n.tr(
                lang,
                ru: "Ссылка недействительна. Скопируйте новую ссылку markov://connect в разделе «Узлы Mac».",
                en: "Invalid link. Copy a fresh markov://connect link from “Mac Nodes”."
            )
            return
        }
        let items = comps.queryItems ?? []
        let tok = items.first(where: { ["token", "key", "worker_token"].contains($0.name.lowercased()) })?.value ?? ""
        guard !tok.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            linkErrorText = L10n.tr(
                lang,
                ru: "В ссылке отсутствует ключ доступа узла.",
                en: "The link does not contain a node access key."
            )
            return
        }
        let ws = items.first(where: { ["workspace", "ws", "org"].contains($0.name.lowercased()) })?.value
            ?? supervisor.workspaceName
        let srv = items.first(where: { ["server", "backend", "url", "api"].contains($0.name.lowercased()) })?.value
            ?? supervisor.normalizedServerURL

        pendingConnectURL = url
        pendingWorkspace = ws
        pendingServerHost = srv
            .replacingOccurrences(of: "https://", with: "")
            .replacingOccurrences(of: "http://", with: "")
        pendingToken = tok
        linkErrorText = nil
        activeModal = .confirmConnect
    }

    private func prepareManualConnectConfirmation() {
        let tok = manualTokenDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !tok.isEmpty else { return }
        if tok.lowercased().hasPrefix("markov://") {
            validateAndStageDeepLink(tok)
            return
        }
        pendingConnectURL = nil
        pendingWorkspace = supervisor.workspaceName
        pendingServerHost = supervisor.cleanServerHost
        pendingToken = tok
        activeModal = .confirmConnect
    }

    private func commitPendingConnection() {
        activeModal = nil
        if let url = pendingConnectURL {
            supervisor.handleDeepLink(url)
        } else {
            supervisor.runnerToken = pendingToken
            supervisor.persistTokenToKeychain()
            supervisor.acceptingTasks = true
            Task {
                _ = await supervisor.testHeartbeatConnection()
                await supervisor.startEngine()
            }
        }
        manualTokenDraft = ""
        linkInputDraft = ""
        showManualSetup = false
    }

    private func saveRenamedMac() {
        let clean = renameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        supervisor.runnerName = clean
        activeModal = nil
        Task { await supervisor.testHeartbeatConnection() }
    }

    private func commitReplacedKey() {
        let clean = replaceKeyDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        supervisor.runnerToken = clean
        supervisor.persistTokenToKeychain()
        activeModal = nil
        supervisor.flashFeedback(L10n.tr(lang, ru: "Ключ обновлён", en: "Access key updated"))
        Task { await supervisor.testHeartbeatConnection() }
    }
}
