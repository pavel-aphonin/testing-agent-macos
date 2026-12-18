import SwiftUI
import AppKit

public struct ConnectionTabView: View {
    @Bindable var supervisor: EngineSupervisor
    @State private var revealToken: Bool = false
    @State private var deepLinkInput: String = ""
    @State private var showDeepLinkField: Bool = false
    @State private var showUnpairConfirmation: Bool = false
    @State private var tokenClipboardFeedback: Bool = false

    public init(supervisor: EngineSupervisor) {
        self.supervisor = supervisor
    }

    private var lang: AppLanguage { supervisor.language }

    private var isURLReadOnly: Bool {
        supervisor.selectedPreset != .customEnterprise
    }

    public var body: some View {
        ScrollView {
            GlassEffectContainer(spacing: 16) {
                VStack(alignment: .leading, spacing: 16) {
                    // 1. Onboarding Card (First-Run Unpaired) OR Paired Hero Card
                    if supervisor.isPaired {
                        pairedHeroCard
                    } else {
                        unpairedOnboardingCard
                    }

                    // 2. HIG Grouped Connection Settings Card
                    groupedConnectionForm

                    // 3. Background & Cloud Streaming Section («Фоновая работа и трансляция»)
                    backgroundAndStreamingSection

                    // 4. Connection Status & Start/Stop Footer Bar
                    liveStatusControlCard
                }
                .padding(20)
            }
        }
        .alert(
            L10n.tr(lang, ru: "Отвязать этот Mac?", en: "Unpair this Mac?"),
            isPresented: $showUnpairConfirmation
        ) {
            Button(L10n.tr(lang, ru: "Отвязать Mac", en: "Unpair Mac"), role: .destructive) {
                withAnimation(.interactiveSpring(response: 0.28, dampingFraction: 0.85)) {
                    supervisor.unpairNode()
                }
            }
            Button(L10n.tr(lang, ru: "Отмена", en: "Cancel"), role: .cancel) {}
        } message: {
            Text(
                L10n.tr(
                    lang,
                    ru: "Марков Агент остановит выполнение задач и удалит сохранённый ключ доступа из Связки ключей macOS. Вы сможете подключить Mac заново в любой момент.",
                    en: "Markov Agent will stop running tasks and remove the stored access token from macOS Keychain. You can reconnect this Mac at any time."
                )
            )
        }
    }

    // MARK: - Unpaired First-Run Onboarding Card

    private var unpairedOnboardingCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(MarkovPalette.blue.opacity(0.15))
                        .frame(width: 42, height: 42)
                    Image(systemName: "sparkles.tv")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(MarkovPalette.blue)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(
                        L10n.tr(
                            lang,
                            ru: "Добро пожаловать в Марков Агент",
                            en: "Welcome to Markov Agent"
                        )
                    )
                    .font(.system(size: 15, weight: .bold))

                    Text(
                        L10n.tr(
                            lang,
                            ru: "Откройте веб-интерфейс Марков и нажмите «Подключить Mac» — ссылка markov://connect автоматически настроит сервер и сохранит ключ доступа в Связку ключей macOS. Либо вставьте ссылку или ключ вручную ниже.",
                            en: "Open the Markov web interface and click 'Connect Mac' — the markov://connect link automatically configures your server and saves your access key in macOS Keychain. Or paste a link or key manually below."
                        )
                    )
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 8)
            }

            HStack(spacing: 8) {
                readinessPill(
                    title: L10n.tr(lang, ru: "Xcode", en: "Xcode"),
                    detail: supervisor.hardware.xcodeAvailable
                        ? L10n.tr(lang, ru: "Готов", en: "Ready")
                        : L10n.tr(lang, ru: "Не найден", en: "Missing"),
                    isReady: supervisor.hardware.xcodeAvailable,
                    icon: "hammer.fill"
                )

                readinessPill(
                    title: L10n.tr(lang, ru: "Симуляторы", en: "Simulators"),
                    detail: "\(supervisor.deviceDiscovery.iosSimulators.count)",
                    isReady: !supervisor.deviceDiscovery.iosSimulators.isEmpty,
                    icon: "iphone.gen3"
                )

                Spacer()

                pasteMarkovLinkButton
            }

            if showDeepLinkField {
                deepLinkManualBar
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .markovGlassCard(cornerRadius: 16, tint: MarkovPalette.blue.opacity(0.06))
    }

    // MARK: - Paired Hero Card

    private var pairedHeroCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(MarkovPalette.emerald.opacity(0.16))
                        .frame(width: 40, height: 40)
                    Image(systemName: "checkmark.shield.fill")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(MarkovPalette.emerald)
                }

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 8) {
                        Text(
                            L10n.tr(
                                lang,
                                ru: "Этот Mac подключён к Марков",
                                en: "This Mac is Paired with Markov"
                            )
                        )
                        .font(.system(size: 14.5, weight: .bold))

                        Text(EngineSupervisor.maskedToken(supervisor.runnerToken))
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .markovGlassCapsule()
                    }

                    Text("\(supervisor.workspaceName) · \(supervisor.runnerName)")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }

                Spacer()

                HStack(spacing: 8) {
                    pasteMarkovLinkButton

                    Button {
                        Task { await supervisor.testHeartbeatConnection() }
                    } label: {
                        Label(
                            L10n.tr(lang, ru: "Проверить связь", en: "Test Connection"),
                            systemImage: "waveform.path.ecg"
                        )
                        .font(.system(size: 12, weight: .medium))
                        .frame(minHeight: 28)
                    }
                    .buttonStyle(.glass)
                    .disabled(supervisor.isTestingConnection)
                    .accessibilityLabel(L10n.tr(lang, ru: "Проверить связь с сервером", en: "Test server connection"))

                    Button(role: .destructive) {
                        showUnpairConfirmation = true
                    } label: {
                        Label(
                            L10n.tr(lang, ru: "Отвязать Mac", en: "Unpair"),
                            systemImage: "link.badge.minus"
                        )
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(MarkovPalette.red)
                        .frame(minHeight: 28)
                    }
                    .buttonStyle(.glass)
                    .accessibilityLabel(L10n.tr(lang, ru: "Отвязать этот Mac", en: "Unpair this Mac"))
                }
            }

            if showDeepLinkField {
                deepLinkManualBar
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .markovGlassCard(cornerRadius: 16, tint: MarkovPalette.emerald.opacity(0.06))
    }

    private var pasteMarkovLinkButton: some View {
        Button {
            if let clip = NSPasteboard.general.string(forType: .string)?
                .trimmingCharacters(in: .whitespacesAndNewlines),
               clip.lowercased().hasPrefix("markov://"),
               let url = URL(string: clip) {
                supervisor.handleDeepLink(url)
            } else {
                withAnimation(.interactiveSpring(response: 0.28, dampingFraction: 0.84)) {
                    showDeepLinkField.toggle()
                }
            }
        } label: {
            Label(
                L10n.tr(lang, ru: "Вставить markov://", en: "Paste markov://"),
                systemImage: "link.badge.plus"
            )
            .font(.system(size: 12, weight: .medium))
            .frame(minHeight: 28)
        }
        .buttonStyle(.glass)
        .accessibilityLabel(L10n.tr(lang, ru: "Вставить ссылку сопряжения markov://", en: "Paste markov:// pairing link"))
    }

    private var deepLinkManualBar: some View {
        HStack(spacing: 8) {
            TextField("markov://connect?server=...&token=mkv_live_...&workspace=...", text: $deepLinkInput)
                .font(.system(size: 12, design: .monospaced))
                .markovInsetField()

            Button {
                let raw = deepLinkInput.trimmingCharacters(in: .whitespacesAndNewlines)
                if raw.lowercased().hasPrefix("markov://"), let url = URL(string: raw) {
                    supervisor.handleDeepLink(url)
                    deepLinkInput = ""
                    showDeepLinkField = false
                } else if !raw.isEmpty {
                    supervisor.runnerToken = raw
                    supervisor.persistTokenToKeychain()
                    deepLinkInput = ""
                    showDeepLinkField = false
                }
            } label: {
                Text(L10n.tr(lang, ru: "Подключить", en: "Connect"))
                    .font(.system(size: 12, weight: .semibold))
                    .frame(minHeight: 28)
            }
            .buttonStyle(.glassProminent)
            .tint(MarkovPalette.blue)
        }
    }

    private func readinessPill(title: String, detail: String, isReady: Bool, icon: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: isReady ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(isReady ? MarkovPalette.emerald : MarkovPalette.amber)
            Image(systemName: icon)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            Text("\(title): \(detail)")
                .font(.system(size: 11.5, weight: .medium))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .frame(minHeight: 28)
        .markovGlassCapsule()
        .accessibilityElement(children: .combine)
    }

    // MARK: - HIG Grouped Connection Form

    private var groupedConnectionForm: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Capsule Segmented Control for Environment Preset
            HStack(spacing: 12) {
                Text(L10n.tr(lang, ru: "Среда подключения", en: "Environment"))
                    .font(.system(size: 13, weight: .semibold))

                Spacer()

                HStack(spacing: 4) {
                    ForEach(ServerPreset.allCases) { preset in
                        let selected = supervisor.selectedPreset == preset
                        Button {
                            withAnimation(.interactiveSpring(response: 0.25, dampingFraction: 0.86)) {
                                supervisor.applyPreset(preset)
                            }
                        } label: {
                            Text(preset.title(lang))
                                .font(.system(size: 12, weight: selected ? .semibold : .medium))
                                .foregroundStyle(selected ? .primary : .secondary)
                                .padding(.horizontal, 12)
                                .frame(minHeight: 28)
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .background {
                            if selected {
                                Capsule()
                                    .fill(MarkovPalette.blue.opacity(0.18))
                                    .overlay(
                                        Capsule().strokeBorder(MarkovPalette.blue.opacity(0.35), lineWidth: 0.8)
                                    )
                            }
                        }
                        .focusable()
                        .focusEffect(cornerRadius: 14)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
                .padding(3)
                .markovGlassCapsule()
            }

            Divider()

            // Server URL Row (Read-only locked on Vercel Cloud & Локальный; Editable on Корпоративный)
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(L10n.tr(lang, ru: "Адрес сервера", en: "Server Address"))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.secondary)

                    Spacer()

                    if isURLReadOnly {
                        Label(
                            L10n.tr(lang, ru: "Фиксированный адрес пресета", en: "Preset address locked"),
                            systemImage: "lock.fill"
                        )
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    } else {
                        Label(
                            L10n.tr(lang, ru: "Произвольный корпоративный адрес", en: "Custom enterprise URL"),
                            systemImage: "pencil"
                        )
                        .font(.system(size: 11))
                        .foregroundStyle(MarkovPalette.blue)
                    }
                }

                HStack(spacing: 8) {
                    TextField("https://markov.company.internal", text: $supervisor.serverURL)
                        .font(.system(size: 13, design: .monospaced))
                        .disabled(isURLReadOnly)
                        .foregroundStyle(isURLReadOnly ? .secondary : .primary)
                        .markovInsetField(isReadOnly: isURLReadOnly)

                    Button {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(supervisor.normalizedServerURL, forType: .string)
                    } label: {
                        Image(systemName: "doc.on.doc")
                            .frame(width: 28, height: 28)
                    }
                    .buttonStyle(.glass)
                    .help(L10n.tr(lang, ru: "Скопировать адрес сервера", en: "Copy server address"))
                    .accessibilityLabel(L10n.tr(lang, ru: "Скопировать адрес сервера", en: "Copy server address"))
                }
            }

            // Workspace & Node Name
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(L10n.tr(lang, ru: "Рабочее пространство", en: "Workspace"))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.secondary)
                    TextField(L10n.tr(lang, ru: "Основное пространство", en: "Primary Workspace"), text: $supervisor.workspaceName)
                        .font(.system(size: 13))
                        .markovInsetField()
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text(L10n.tr(lang, ru: "Имя этого Mac", en: "Mac Node Name"))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.secondary)
                    TextField("Mac Studio", text: $supervisor.runnerName)
                        .font(.system(size: 13))
                        .markovInsetField()
                }
            }

            // Keychain Access Token Row
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(L10n.tr(lang, ru: "Ключ доступа", en: "Access Key"))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.secondary)

                    Spacer()

                    Label(
                        L10n.tr(lang, ru: "Защищено в Связке ключей macOS", en: "Protected in macOS Keychain"),
                        systemImage: "lock.shield.fill"
                    )
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(MarkovPalette.emerald)
                }

                HStack(spacing: 8) {
                    Group {
                        if revealToken {
                            TextField("mkv_live_...", text: $supervisor.runnerToken)
                        } else {
                            SecureField("mkv_live_...", text: $supervisor.runnerToken)
                        }
                    }
                    .font(.system(size: 13, design: .monospaced))
                    .markovInsetField()
                    .onSubmit {
                        supervisor.persistTokenToKeychain()
                    }

                    Button {
                        revealToken.toggle()
                    } label: {
                        Image(systemName: revealToken ? "eye.slash" : "eye")
                            .frame(width: 28, height: 28)
                    }
                    .buttonStyle(.glass)
                    .help(
                        revealToken
                            ? L10n.tr(lang, ru: "Скрыть ключ доступа", en: "Hide access key")
                            : L10n.tr(lang, ru: "Показать ключ доступа", en: "Reveal access key")
                    )
                    .accessibilityLabel(
                        revealToken
                            ? L10n.tr(lang, ru: "Скрыть ключ доступа", en: "Hide access key")
                            : L10n.tr(lang, ru: "Показать ключ доступа", en: "Reveal access key")
                    )

                    Button {
                        if supervisor.runnerToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            if let clip = NSPasteboard.general.string(forType: .string)?
                                .trimmingCharacters(in: .whitespacesAndNewlines),
                               !clip.isEmpty {
                                if clip.lowercased().hasPrefix("markov://"), let url = URL(string: clip) {
                                    supervisor.handleDeepLink(url)
                                } else {
                                    supervisor.runnerToken = clip
                                    supervisor.persistTokenToKeychain()
                                }
                            }
                        } else {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(supervisor.runnerToken, forType: .string)
                        }
                        tokenClipboardFeedback = true
                        Task {
                            try? await Task.sleep(for: .seconds(1.4))
                            tokenClipboardFeedback = false
                        }
                    } label: {
                        Image(systemName: tokenClipboardFeedback ? "checkmark" : "doc.on.doc")
                            .frame(width: 28, height: 28)
                    }
                    .buttonStyle(.glass)
                    .help(
                        supervisor.isPaired
                            ? L10n.tr(lang, ru: "Скопировать ключ", en: "Copy access key")
                            : L10n.tr(lang, ru: "Вставить ключ из буфера обмена", en: "Paste access key from clipboard")
                    )
                    .accessibilityLabel(
                        supervisor.isPaired
                            ? L10n.tr(lang, ru: "Скопировать ключ доступа", en: "Copy access key")
                            : L10n.tr(lang, ru: "Вставить ключ доступа из буфера обмена", en: "Paste access key from clipboard")
                    )

                    Button {
                        supervisor.persistTokenToKeychain()
                    } label: {
                        Text(L10n.tr(lang, ru: "Сохранить", en: "Save"))
                            .font(.system(size: 12, weight: .medium))
                            .frame(minHeight: 28)
                    }
                    .buttonStyle(.glass)
                }
            }
        }
        .padding(16)
        .markovGlassCard(cornerRadius: 16)
    }

    // MARK: - Background & Streaming Section

    private var backgroundAndStreamingSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L10n.tr(lang, ru: "Фоновая работа и трансляция", en: "Background Operation & Streaming"))
                .font(.system(size: 13, weight: .semibold))

            Divider()

            HStack(spacing: 12) {
                Image(systemName: "menubar.rectangle")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(MarkovPalette.blue)
                    .frame(width: 22)

                VStack(alignment: .leading, spacing: 2) {
                    Text(
                        L10n.tr(
                            lang,
                            ru: "Запускать в строке меню при входе в macOS",
                            en: "Launch in menu bar at macOS login"
                        )
                    )
                    .font(.system(size: 13, weight: .medium))

                    Text(
                        supervisor.launchAtLoginStatusNote
                            ?? L10n.tr(
                                lang,
                                ru: "Агент остаётся готовым к приёму прогонов сразу после входа в систему",
                                en: "Keeps Markov Agent ready for incoming runs right after signing in"
                            )
                    )
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                }

                Spacer()

                Toggle(
                    "",
                    isOn: Binding(
                        get: { supervisor.launchAtLoginEnabled },
                        set: { supervisor.setLaunchAtLogin($0) }
                    )
                )
                .labelsHidden()
                .toggleStyle(.switch)
                .frame(minHeight: 28)
                .accessibilityLabel(
                    L10n.tr(
                        lang,
                        ru: "Запускать в строке меню при входе в macOS",
                        en: "Launch in menu bar at macOS login"
                    )
                )
            }
            .frame(minHeight: 32)

            Divider()

            HStack(spacing: 12) {
                Image(systemName: "video.badge.waveform")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(MarkovPalette.emerald)
                    .frame(width: 22)

                VStack(alignment: .leading, spacing: 2) {
                    Text(
                        L10n.tr(
                            lang,
                            ru: "Прямая видео-трансляция симулятора в облако",
                            en: "Live simulator video streaming to cloud"
                        )
                    )
                    .font(.system(size: 13, weight: .medium))

                    Text(
                        L10n.tr(
                            lang,
                            ru: "Позволяет наблюдать за экраном iOS Simulator в веб-интерфейсе во время прогона",
                            en: "Streams the iOS Simulator display to the web dashboard in real time during runs"
                        )
                    )
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                }

                Spacer()

                Toggle("", isOn: $supervisor.liveMirrorEnabled)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .frame(minHeight: 28)
                    .accessibilityLabel(
                        L10n.tr(
                            lang,
                            ru: "Прямая видео-трансляция симулятора в облако",
                            en: "Live simulator video streaming to cloud"
                        )
                    )
            }
            .frame(minHeight: 32)
        }
        .padding(16)
        .markovGlassCard(cornerRadius: 16)
    }

    // MARK: - Live Status & Control Card (Clean Human Copy)

    private var liveStatusControlCard: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(supervisor.isConnected ? MarkovPalette.emerald : Color.secondary.opacity(0.55))
                        .frame(width: 9, height: 9)

                    Text(
                        supervisor.connectionStatusDetail
                            ?? (supervisor.isConnected
                                ? L10n.tr(lang, ru: "Связь с сервером активна", en: "Server connection active")
                                : L10n.tr(lang, ru: "Готов к подключению", en: "Ready to connect"))
                    )
                    .font(.system(size: 13, weight: .semibold))
                }

                Text(humanTransportSummary)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button {
                Task { await supervisor.testHeartbeatConnection() }
            } label: {
                HStack(spacing: 6) {
                    if supervisor.isTestingConnection {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Image(systemName: "waveform.path.ecg")
                    }
                    Text(L10n.tr(lang, ru: "Проверить связь", en: "Test Connection"))
                }
                .font(.system(size: 12, weight: .medium))
                .frame(minHeight: 28)
            }
            .buttonStyle(.glass)
            .disabled(supervisor.isTestingConnection)

            Button {
                withAnimation(.interactiveSpring(response: 0.3, dampingFraction: 0.82)) {
                    supervisor.toggleEngine()
                }
            } label: {
                Label(
                    supervisor.isEngineRunning
                        ? L10n.tr(lang, ru: "Остановить агент", en: "Stop Agent")
                        : L10n.tr(lang, ru: "Запустить агент", en: "Start Agent"),
                    systemImage: supervisor.isEngineRunning ? "stop.fill" : "play.fill"
                )
                .font(.system(size: 12.5, weight: .semibold))
                .padding(.horizontal, 6)
                .frame(minHeight: 28)
            }
            .buttonStyle(.glassProminent)
            .tint(supervisor.isEngineRunning ? .secondary : MarkovPalette.red)
        }
        .padding(16)
        .markovGlassCard(cornerRadius: 16)
    }

    private var humanTransportSummary: String {
        if let ms = supervisor.latencyMs {
            if let hb = supervisor.lastHeartbeat {
                let timeStr = hb.formatted(date: .omitted, time: .standard)
                return L10n.tr(
                    lang,
                    ru: "Локальная шина в памяти · отклик \(ms) мс · обновлено в \(timeStr)",
                    en: "In-memory local bus · latency \(ms) ms · updated at \(timeStr)"
                )
            }
            return L10n.tr(
                lang,
                ru: "Локальная шина в памяти · отклик \(ms) мс",
                en: "In-memory local bus · latency \(ms) ms"
            )
        }
        return L10n.tr(
            lang,
            ru: "Локальная шина в памяти · автономная работа без дополнительных служб",
            en: "In-memory local bus · self-contained execution with zero external services"
        )
    }
}
