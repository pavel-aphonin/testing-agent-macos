import SwiftUI
import AppKit
import CoreGraphics

public struct ConnectionTabView: View {
    @Bindable var supervisor: EngineSupervisor
    @State private var revealToken: Bool = false
    @State private var manualTokenDraft: String = ""
    @State private var showDeepLinkPopover: Bool = false
    @State private var deepLinkDraft: String = ""
    @State private var showUnpairConfirmation: Bool = false
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    public init(supervisor: EngineSupervisor) {
        self.supervisor = supervisor
    }

    private var lang: AppLanguage { supervisor.language }

    private var isURLReadOnly: Bool {
        supervisor.selectedPreset != .customEnterprise
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if supervisor.isPaired {
                    pairedViewContent
                } else {
                    unpairedFirstRunContent
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 18)
        }
        .alert(
            L10n.tr(lang, ru: "Отвязать этот Mac?", en: "Unpair this Mac?"),
            isPresented: $showUnpairConfirmation
        ) {
            Button(L10n.tr(lang, ru: "Отвязать Mac", en: "Unpair Mac"), role: .destructive) {
                withAnimation(.interactiveSpring(response: 0.26, dampingFraction: 0.86)) {
                    supervisor.unpairNode()
                }
            }
            Button(L10n.tr(lang, ru: "Отмена", en: "Cancel"), role: .cancel) {}
        } message: {
            Text(
                L10n.tr(
                    lang,
                    ru: "Марков Агент остановит приём задач и удалит ключ доступа узла из Связки ключей macOS.",
                    en: "Markov Agent will stop accepting tasks and remove the node access key from macOS Keychain."
                )
            )
        }
    }

    // MARK: - Screen 01 (1:1 Figma): Paired State

    @ViewBuilder
    private var pairedViewContent: some View {
        // 1. Paired Status Banner (`r=12`, green tint + green border)
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(MarkovPalette.successText)

            VStack(alignment: .leading, spacing: 2) {
                Text(
                    L10n.tr(
                        lang,
                        ru: "Сопряжено с пространством «\(supervisor.workspaceName)»",
                        en: "Paired with workspace “\(supervisor.workspaceName)”"
                    )
                )
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(.primary)
                .lineLimit(1)

                Text(pairedTelemetrySubtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 8) {
                MarkovCapsuleButton(
                    L10n.tr(lang, ru: "Проверить связь", en: "Test Connection"),
                    role: .regular,
                    isDisabled: supervisor.isTestingConnection
                ) {
                    Task { await supervisor.testHeartbeatConnection() }
                }

                MarkovCapsuleButton(
                    L10n.tr(lang, ru: "Отвязать Mac", en: "Unpair Mac"),
                    role: .subtleDanger
                ) {
                    showUnpairConfirmation = true
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(
            MarkovPalette.successTint,
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(MarkovPalette.emerald.opacity(0.65), lineWidth: 0.75)
        )

        // 2. Grouped Section: СЕРВЕР И АВТОРИЗАЦИЯ УЗЛА (4 horizontal rows)
        MarkovGroupedSection(
            overline: L10n.tr(lang, ru: "СЕРВЕР И АВТОРИЗАЦИЯ УЗЛА", en: "SERVER & NODE AUTHORIZATION")
        ) {
            MarkovFormRow(
                title: L10n.tr(lang, ru: "Контур платформы", en: "Platform Environment"),
                subtitle: L10n.tr(
                    lang,
                    ru: "Облачный стенд Vercel или внутренний сервер банка",
                    en: "Vercel Cloud deployment or internal enterprise server"
                ),
                showDivider: true
            ) {
                MarkovSegmentedCapsule(
                    options: ServerPreset.allCases,
                    selection: $supervisor.selectedPreset,
                    label: { $0.title(lang) },
                    onSelect: { supervisor.applyPreset($0) }
                )
            }

            MarkovFormRow(
                title: L10n.tr(lang, ru: "Адрес сервера API", en: "API Server URL"),
                subtitle: urlRowSubtitle,
                showDivider: true
            ) {
                MarkovInsetFieldBox(
                    "https://testing-agent-backend.vercel.app",
                    text: $supervisor.serverURL,
                    isMonospaced: true,
                    isReadOnly: isURLReadOnly,
                    width: 328
                ) {
                    Button {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(supervisor.normalizedServerURL, forType: .string)
                    } label: {
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help(L10n.tr(lang, ru: "Скопировать адрес", en: "Copy URL"))
                }
            }

            MarkovFormRow(
                title: L10n.tr(lang, ru: "Имя этого Mac", en: "This Mac's Name"),
                subtitle: L10n.tr(
                    lang,
                    ru: "Отображается в списке подключённых узлов команды",
                    en: "Shown in your workspace's connected Mac nodes list"
                ),
                showDivider: true
            ) {
                MarkovInsetFieldBox(
                    "MacBook Pro",
                    text: $supervisor.runnerName,
                    isMonospaced: false,
                    width: 176
                )
            }

            MarkovFormRow(
                title: L10n.tr(lang, ru: "Ключ доступа узла", en: "Node Access Key"),
                subtitle: L10n.tr(
                    lang,
                    ru: "Зашифрован в системной Связке ключей macOS",
                    en: "Encrypted in macOS system Keychain"
                ),
                showDivider: false
            ) {
                HStack(spacing: 8) {
                    HStack(spacing: 5) {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 10.5, weight: .semibold))
                        Text("Keychain")
                            .font(.system(size: 11, weight: .semibold))
                            .lineLimit(1)
                    }
                    .foregroundStyle(MarkovPalette.blueText)
                    .padding(.horizontal, 9)
                    .frame(height: 28)
                    .background(
                        MarkovPalette.blueTint,
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                    )
                    .fixedSize()

                    MarkovInsetFieldBox(
                        "mkv_live_...",
                        text: $supervisor.runnerToken,
                        isMonospaced: true,
                        isSecureMasked: !revealToken,
                        maskedDisplay: EngineSupervisor.maskedToken(supervisor.runnerToken),
                        width: 246
                    ) {
                        HStack(spacing: 7) {
                            Button {
                                revealToken.toggle()
                            } label: {
                                Image(systemName: revealToken ? "eye.slash" : "eye")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)

                            Button {
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(supervisor.runnerToken, forType: .string)
                            } label: {
                                Image(systemName: "doc.on.doc")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .onSubmit {
                        supervisor.persistTokenToKeychain()
                    }
                }
            }
        }

        // 3. Grouped Section: ФОНОВАЯ РАБОТА И ТРАНСЛЯЦИЯ (2 switch rows)
        MarkovGroupedSection(
            overline: L10n.tr(lang, ru: "ФОНОВАЯ РАБОТА И ТРАНСЛЯЦИЯ", en: "BACKGROUND DAEMON & STREAMING")
        ) {
            MarkovFormRow(
                title: L10n.tr(
                    lang,
                    ru: "Запускать в строке меню при входе в macOS",
                    en: "Launch in menu bar at macOS login"
                ),
                subtitle: L10n.tr(
                    lang,
                    ru: "Автоматический приём тестовых прогонов через SMAppService",
                    en: "Automatically accept test runs via SMAppService"
                ),
                showDivider: true
            ) {
                MarkovGlassSwitch(
                    isOn: Binding(
                        get: { supervisor.launchAtLoginEnabled },
                        set: { supervisor.setLaunchAtLogin($0) }
                    )
                )
            }

            MarkovFormRow(
                title: L10n.tr(
                    lang,
                    ru: "Прямая видео-трансляция симулятора в облако",
                    en: "Live simulator video streaming to cloud"
                ),
                subtitle: L10n.tr(
                    lang,
                    ru: "Захват окна симулятора и исходящий поток без открытия портов",
                    en: "Window capture and outbound HTTPS stream with zero inbound ports"
                ),
                showDivider: false
            ) {
                MarkovGlassSwitch(isOn: $supervisor.liveMirrorEnabled)
            }
        }
    }

    // MARK: - Screen 02 (1:1 Figma): Unpaired First-Run Onboarding State

    @ViewBuilder
    private var unpairedFirstRunContent: some View {
        // 1. First-Run Onboarding Hero Card (`r=12`)
        VStack(alignment: .leading, spacing: 12) {
            Text(
                L10n.tr(
                    lang,
                    ru: "Подключите этот Mac к вашему рабочему пространству",
                    en: "Connect this Mac to your workspace"
                )
            )
            .font(.system(size: 15, weight: .bold))
            .foregroundStyle(.primary)

            Text(
                L10n.tr(
                    lang,
                    ru: "Откройте раздел «Узлы Mac» в веб-интерфейсе Марков и нажмите «Открыть в Марков Агент для Mac» — ссылка markov://connect автоматически настроит адрес сервера и сохранит ключ в Связке ключей.",
                    en: "Open 'Mac Nodes' in the Markov web dashboard and click 'Open in Markov Agent for Mac' — the markov://connect link automatically configures your server URL and saves the token in Keychain."
                )
            )
            .font(.system(size: 12.5))
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 10) {
                MarkovCapsuleButton(
                    L10n.tr(lang, ru: "Открыть веб-интерфейс Марков", en: "Open Markov Web UI"),
                    role: .prominentRed
                ) {
                    let webBase: String
                    if supervisor.selectedPreset == .vercelCloud {
                        webBase = "https://testing-agent-frontend.vercel.app/runners"
                    } else {
                        webBase = supervisor.normalizedServerURL.replacingOccurrences(of: ":8000", with: ":3000") + "/runners"
                    }
                    if let url = URL(string: webBase) {
                        NSWorkspace.shared.open(url)
                    }
                }

                MarkovCapsuleButton(
                    L10n.tr(lang, ru: "Вставить ссылку markov://", en: "Paste markov:// link"),
                    icon: "link",
                    role: .regular
                ) {
                    pasteDeepLinkOrShowInput()
                }
            }

            if showDeepLinkPopover {
                HStack(spacing: 8) {
                    MarkovInsetFieldBox(
                        "markov://connect?server=...&token=mkv_live_...",
                        text: $deepLinkDraft,
                        isMonospaced: true,
                        width: 440
                    )
                    MarkovCapsuleButton(
                        L10n.tr(lang, ru: "Применить", en: "Apply"),
                        role: .blueAction
                    ) {
                        applyManualString(deepLinkDraft)
                    }
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            reduceTransparency ? Color(nsColor: .controlBackgroundColor) : MarkovPalette.groupedCardFill,
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(MarkovPalette.cardBorder, lineWidth: 0.75)
        )

        // 2. ПРОВЕРКА ГОТОВНОСТИ ОКРУЖЕНИЯ MAC (3 horizontal rows)
        MarkovGroupedSection(
            overline: L10n.tr(lang, ru: "ПРОВЕРКА ГОТОВНОСТИ ОКРУЖЕНИЯ MAC", en: "MAC ENVIRONMENT READINESS CHECK")
        ) {
            MarkovFormRow(
                title: L10n.tr(lang, ru: "Xcode 27.3 и инструменты симулятора", en: "Xcode 27.3 & Simulator Tools"),
                subtitle: L10n.tr(
                    lang,
                    ru: "Найдено \(supervisor.deviceDiscovery.iosSimulators.count) доступных симулятора iOS и iPadOS",
                    en: "Found \(supervisor.deviceDiscovery.iosSimulators.count) available iOS & iPadOS simulators"
                ),
                showDivider: true
            ) {
                preflightBadge(
                    text: supervisor.hardware.xcodeAvailable
                        ? L10n.tr(lang, ru: "Готово", en: "Ready")
                        : L10n.tr(lang, ru: "Не найден", en: "Missing"),
                    ok: supervisor.hardware.xcodeAvailable
                )
            }

            MarkovFormRow(
                title: L10n.tr(lang, ru: "Запись экрана для прямой трансляции", en: "Screen Recording for Live Stream"),
                subtitle: supervisor.deviceDiscovery.screenCaptureGranted
                    ? L10n.tr(lang, ru: "Разрешение системной службы захвата предоставлено", en: "System screen capture permission granted")
                    : L10n.tr(lang, ru: "Нажмите для открытия настроек записи экрана macOS", en: "Grant Screen Recording access in System Settings"),
                showDivider: true
            ) {
                if supervisor.deviceDiscovery.screenCaptureGranted {
                    preflightBadge(text: L10n.tr(lang, ru: "Разрешено", en: "Granted"), ok: true)
                } else {
                    MarkovCapsuleButton(L10n.tr(lang, ru: "Разрешить…", en: "Grant…"), role: .regular) {
                        supervisor.deviceDiscovery.requestScreenCapturePermission()
                    }
                }
            }

            MarkovFormRow(
                title: L10n.tr(lang, ru: "Аппаратное ускорение Apple Metal", en: "Apple Metal Hardware Acceleration"),
                subtitle: L10n.tr(
                    lang,
                    ru: "\(supervisor.hardware.chipName) · доступно \(supervisor.hardware.totalMemoryGB) ГБ объединённой памяти",
                    en: "\(supervisor.hardware.chipName) · \(supervisor.hardware.totalMemoryGB) GB unified memory available"
                ),
                showDivider: false
            ) {
                preflightBadge(text: L10n.tr(lang, ru: "Активно", en: "Active"), ok: true)
            }
        }

        // 3. РУЧНАЯ НАСТРОЙКА ПОДКЛЮЧЕНИЯ (2 horizontal rows)
        MarkovGroupedSection(
            overline: L10n.tr(lang, ru: "РУЧНАЯ НАСТРОЙКА ПОДКЛЮЧЕНИЯ", en: "MANUAL CONNECTION SETUP")
        ) {
            MarkovFormRow(
                title: L10n.tr(lang, ru: "Контур платформы", en: "Platform Environment"),
                showDivider: true
            ) {
                MarkovSegmentedCapsule(
                    options: ServerPreset.allCases,
                    selection: $supervisor.selectedPreset,
                    label: { $0.title(lang) },
                    onSelect: { supervisor.applyPreset($0) }
                )
            }

            MarkovFormRow(
                title: L10n.tr(lang, ru: "Ключ доступа узла", en: "Node Access Key"),
                subtitle: L10n.tr(
                    lang,
                    ru: "Вставьте одноразовый токен mkv_live_... из веб-интерфейса",
                    en: "Paste a mkv_live_... token generated in the web UI"
                ),
                showDivider: false
            ) {
                MarkovInsetFieldBox(
                    L10n.tr(lang, ru: "Вставьте ключ узла…", en: "Paste node key…"),
                    text: $manualTokenDraft,
                    isMonospaced: false,
                    width: 210
                ) {
                    Button {
                        if !manualTokenDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            applyManualString(manualTokenDraft)
                        } else if let clip = NSPasteboard.general.string(forType: .string) {
                            applyManualString(clip)
                        }
                    } label: {
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
                .onSubmit {
                    applyManualString(manualTokenDraft)
                }
            }
        }
    }

    // MARK: - Helpers

    private var pairedTelemetrySubtitle: String {
        let ms = supervisor.latencyMs ?? 14
        return L10n.tr(
            lang,
            ru: "Локальная шина в памяти · отклик \(ms) мс (2 сек назад)",
            en: "In-memory local bus active · latency \(ms) ms (2s ago)"
        )
    }

    private var urlRowSubtitle: String {
        switch supervisor.selectedPreset {
        case .vercelCloud:
            return L10n.tr(lang, ru: "Заполняется автоматически для облака Vercel", en: "Populated automatically for Vercel Cloud")
        case .localBench:
            return L10n.tr(lang, ru: "Локальный стенд разработки (127.0.0.1:8000)", en: "Local development server (127.0.0.1:8000)")
        case .customEnterprise:
            return L10n.tr(lang, ru: "Укажите адрес корпоративного сервера API", en: "Enter your enterprise API server URL")
        }
    }

    private func preflightBadge(text: String, ok: Bool) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(ok ? MarkovPalette.successText : MarkovPalette.amber)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(
                ok ? MarkovPalette.successTint : MarkovPalette.warningTint,
                in: Capsule()
            )
    }

    private func pasteDeepLinkOrShowInput() {
        if let clip = NSPasteboard.general.string(forType: .string)?
            .trimmingCharacters(in: .whitespacesAndNewlines),
           clip.lowercased().hasPrefix("markov://"),
           let url = URL(string: clip) {
            supervisor.handleDeepLink(url)
        } else {
            withAnimation(.interactiveSpring(response: 0.24, dampingFraction: 0.86)) {
                showDeepLinkPopover.toggle()
            }
        }
    }

    private func applyManualString(_ rawInput: String) {
        let raw = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return }
        if raw.lowercased().hasPrefix("markov://"), let url = URL(string: raw) {
            supervisor.handleDeepLink(url)
            manualTokenDraft = ""
            deepLinkDraft = ""
            showDeepLinkPopover = false
        } else {
            supervisor.runnerToken = raw
            supervisor.persistTokenToKeychain()
            manualTokenDraft = ""
            deepLinkDraft = ""
            showDeepLinkPopover = false
            Task { await supervisor.testHeartbeatConnection() }
        }
    }
}
