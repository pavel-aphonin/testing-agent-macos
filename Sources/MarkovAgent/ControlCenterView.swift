import SwiftUI
import AppKit

public struct ControlCenterView: View {
    @Bindable var supervisor: EngineSupervisor
    @Environment(\.accessibilityReduceTransparency) private var sysReduceTransparency
    @Environment(\.accessibilityReduceMotion) private var sysReduceMotion
    @Environment(\.colorScheme) private var colorScheme

    @State private var showWorkspaceActionsMenu: Bool = false
    @State private var showStopAgentConfirm: Bool = false
    @State private var showUnpairConfirm: Bool = false
    @State private var settingsModal: SettingsSubModal? = nil

    private enum SettingsSubModal: Identifiable {
        case language
        case about
        case shortcuts
        case voiceOver

        var id: String {
            switch self {
            case .language: return "language"
            case .about: return "about"
            case .shortcuts: return "shortcuts"
            case .voiceOver: return "voiceOver"
            }
        }
    }

    public init(supervisor: EngineSupervisor) {
        self.supervisor = supervisor
    }

    private var lang: AppLanguage { supervisor.language }

    private var effectiveReduceTransparency: Bool {
        sysReduceTransparency || supervisor.previewReduceTransparency
    }

    private var effectiveReduceMotion: Bool {
        sysReduceMotion || supervisor.previewReduceMotion
    }

    private var simulatorBadgeText: String? {
        guard supervisor.isPaired else { return nil }
        let count = supervisor.deviceDiscovery.iosSimulators.count + supervisor.deviceDiscovery.androidAVDs.count
        return count > 0 ? "\(count)" : nil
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
            TransparentLiquidGlassWindowBridge(reduceTransparency: effectiveReduceTransparency)
                .frame(width: 0, height: 0)

            // Window background (`mac/window` + real macOS behind-window Gaussian blur, or solid `Плотный материал`)
            if effectiveReduceTransparency {
                MarkovPalette.windowShellSolid
                    .ignoresSafeArea()
            } else {
                ZStack {
                    BehindWindowVisualEffectView(
                        material: colorScheme == .dark ? .hudWindow : .popover,
                        blendingMode: .behindWindow
                    )
                    MarkovPalette.windowShell
                }
                .ignoresSafeArea()
            }

            // 1:1 Figma Two-Pane Flush Architecture (`228pt` full-height sidebar + `1pt` line + workspace)
            HStack(spacing: 0) {
                flushSidebar
                    .frame(width: 228)
                    .frame(maxHeight: .infinity)

                Rectangle()
                    .fill(supervisor.previewIncreaseContrast ? MarkovPalette.lineHighContrast : MarkovPalette.line)
                    .frame(width: 1)
                    .frame(maxHeight: .infinity)

                rightWorkspace
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            // Transient Toast Pill (`Ключ скопирован`, `Адрес скопирован`, `ID скопирован`, `Запись скопирована`)
            if let toast = supervisor.transientFeedbackMessage {
                VStack {
                    Spacer()
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(MarkovPalette.live)
                        Text(toast)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(MarkovPalette.ink)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(MarkovPalette.sheet, in: Capsule())
                    .overlay(Capsule().strokeBorder(MarkovPalette.line, lineWidth: 1))
                    .shadow(color: Color.black.opacity(0.16), radius: 10, x: 0, y: 4)
                    .padding(.bottom, 18)
                }
                .transition(.opacity)
            }

            // Top-level confirmation modals (`Остановить агент?`, `Отвязать этот Mac?`, Settings sub-modals)
            if showStopAgentConfirm {
                stopAgentModal
            }
            if showUnpairConfirm {
                unpairMacModal
            }
            if let modal = settingsModal {
                settingsSubModalView(modal)
            }
        }
        .environment(\.markovReduceTransparency, effectiveReduceTransparency)
        .environment(\.markovIncreaseContrast, supervisor.previewIncreaseContrast)
        .environment(\.markovReduceMotion, effectiveReduceMotion)
        .environment(\.markovShowBorders, supervisor.previewShowBorders)
        .preferredColorScheme(preferredScheme)
        .ignoresSafeArea()
        .frame(minWidth: 900, idealWidth: 960, minHeight: 620, idealHeight: 656)
        .onOpenURL { url in
            supervisor.handleDeepLink(url)
        }
    }

    // MARK: - 1:1 Figma Left Flush Sidebar (`228pt`, `px=12pt`, `bg: mac/side`)

    private var flushSidebar: some View {
        VStack(alignment: .leading, spacing: 5) {
            // Top `56pt` traffic-lights clearance (`Управление окном`)
            Spacer()
                .frame(height: 56)

            // Workspace Lockup (`h=52pt`, `px=8pt`, `gap=10pt`)
            HStack(spacing: 10) {
                MarkovGlassEmblemView(size: 32)

                VStack(alignment: .leading, spacing: 3) {
                    Text(L10n.tr(lang, ru: "Марков Агент", en: "Markov Agent"))
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(MarkovPalette.ink)
                        .lineLimit(1)

                    Text(
                        supervisor.isPaired
                            ? supervisor.workspaceName
                            : L10n.tr(lang, ru: "Этот Mac", en: "This Mac")
                    )
                    .font(.system(size: 12))
                    .foregroundStyle(MarkovPalette.sub)
                    .lineLimit(1)
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            .frame(height: 52)

            Spacer()
                .frame(height: 8)

            // 4 Navigation Items (`h=36pt`, `px=10pt`, `r=8pt`, `gap=5pt`)
            ForEach(ControlTab.allCases) { tab in
                sidebarNavRow(tab)
            }

            Spacer(minLength: 8)

            // Bottom Divider + Hardware Footer (`h=67pt`, `px=6pt`)
            MarkovHairlineDivider()

            HStack(alignment: .center, spacing: 6) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(supervisor.hardware.macModelName)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(MarkovPalette.ink)
                        .lineLimit(1)

                    Text("\(supervisor.hardware.chipName) · \(supervisor.hardware.totalMemoryGB) \(L10n.tr(lang, ru: "ГБ", en: "GB"))")
                        .font(.system(size: 12))
                        .foregroundStyle(MarkovPalette.sub)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if supervisor.isPaired || supervisor.showInlineSettings {
                    MarkovCircleIconButton(
                        symbolName: "gearshape",
                        symbolSize: 13.5,
                        isSelected: supervisor.showInlineSettings,
                        accessibilityTitle: L10n.tr(lang, ru: "Параметры и язык", en: "Settings and language")
                    ) {
                        if effectiveReduceMotion {
                            supervisor.showInlineSettings.toggle()
                        } else {
                            withAnimation(.interactiveSpring(response: 0.22, dampingFraction: 0.86)) {
                                supervisor.showInlineSettings.toggle()
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 6)
            .frame(height: 67)
        }
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(effectiveReduceTransparency ? MarkovPalette.sideSolid : MarkovPalette.side)
    }

    private func sidebarNavRow(_ tab: ControlTab) -> some View {
        let isSelected = (!supervisor.showInlineSettings && supervisor.selectedTab == tab)
        let isUnpairedSecondary = (!supervisor.isPaired && tab != .connection)
        let badge = (tab == .devices) ? simulatorBadgeText : nil

        return Button {
            let selectAction = {
                supervisor.showInlineSettings = false
                supervisor.selectedTab = tab
            }
            if effectiveReduceMotion {
                selectAction()
            } else {
                withAnimation(.interactiveSpring(response: 0.22, dampingFraction: 0.86)) {
                    selectAction()
                }
            }
        } label: {
            HStack(spacing: 9) {
                Image(systemName: tab.symbolName)
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(
                        isSelected
                            ? MarkovPalette.blue
                            : (isUnpairedSecondary ? MarkovPalette.muted.opacity(0.75) : MarkovPalette.sub)
                    )
                    .frame(width: 16, alignment: .center)

                Text(tab.title(lang))
                    .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(isUnpairedSecondary ? MarkovPalette.muted.opacity(0.82) : MarkovPalette.ink)
                    .lineLimit(1)

                Spacer(minLength: 4)

                if let badge {
                    Text(badge)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(MarkovPalette.ink)
                        .padding(.horizontal, 10)
                        .frame(height: 21)
                        .background(
                            effectiveReduceTransparency ? MarkovPalette.chipSolid : MarkovPalette.chip,
                            in: Capsule()
                        )
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 36)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(effectiveReduceTransparency ? MarkovPalette.activeSolid : MarkovPalette.active)
                }
            }
            .overlay {
                if isSelected && supervisor.previewShowBorders {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(MarkovPalette.accent, lineWidth: 1)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
        .focusEffect(cornerRadius: 8)
        .accessibilityLabel(badge != nil ? "\(tab.title(lang)), \(badge!)" : tab.title(lang))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // MARK: - 1:1 Figma Right Workspace (`bg: mac/content`, `px=24pt`, `h=56pt` toolbar)

    private var rightWorkspace: some View {
        ZStack(alignment: .topTrailing) {
            VStack(alignment: .leading, spacing: 0) {
                // Top Toolbar (`h=56pt`, `px=24pt`)
                HStack(alignment: .center, spacing: 10) {
                    Text(
                        supervisor.showInlineSettings
                            ? L10n.tr(lang, ru: "Параметры · Марков Агент", en: "Settings · Markov Agent")
                            : supervisor.selectedTab.windowTitle(lang)
                    )
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(MarkovPalette.ink)
                    .lineLimit(1)

                    Spacer(minLength: 8)

                    if !supervisor.showInlineSettings {
                        MarkovToolbarStatusCapsule(supervisor: supervisor)

                        if supervisor.selectedTab == .connection && supervisor.isPaired {
                            MarkovCircleIconButton(
                                symbolName: "slider.horizontal.2.square",
                                symbolSize: 14,
                                isSelected: showWorkspaceActionsMenu,
                                accessibilityTitle: L10n.tr(
                                    lang,
                                    ru: "Действия с рабочим пространством",
                                    en: "Workspace actions"
                                )
                            ) {
                                showWorkspaceActionsMenu.toggle()
                            }
                        }
                    }
                }
                .padding(.horizontal, 24)
                .frame(height: 56)

                // Main Content Body
                Group {
                    if supervisor.showInlineSettings {
                        inlineSettingsContent
                    } else {
                        switch supervisor.selectedTab {
                        case .connection:
                            ConnectionTabView(
                                supervisor: supervisor,
                                onRequestStopAgent: { showStopAgentConfirm = true },
                                onRequestUnpairMac: { showUnpairConfirm = true }
                            )
                        case .models:
                            AIProfilesTabView(supervisor: supervisor)
                        case .devices:
                            DevicesTabView(supervisor: supervisor)
                        case .console:
                            ConsoleTabView(supervisor: supervisor)
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }

            // `2.10 Меню пространства` Floating Dropdown (`Сменить сервер…`, `Параметры…`, `Остановить агент…`, `Отвязать Mac…`, `Закрыть`)
            if showWorkspaceActionsMenu && !supervisor.showInlineSettings {
                Color.black.opacity(0.001)
                    .ignoresSafeArea()
                    .onTapGesture {
                        showWorkspaceActionsMenu = false
                    }

                workspaceDropdownMenu
                    .padding(.top, 52)
                    .padding(.trailing, 24)
            }
        }
        .background(effectiveReduceTransparency ? MarkovPalette.contentSolid : MarkovPalette.content)
    }

    // MARK: - `2.10 Меню пространства` (1:1 Figma Dropdown)

    private var workspaceDropdownMenu: some View {
        VStack(alignment: .leading, spacing: 2) {
            dropdownRow(
                title: L10n.tr(lang, ru: "Сменить сервер…", en: "Switch server…"),
                isHighlightedFirst: true
            ) {
                showWorkspaceActionsMenu = false
                NotificationCenter.default.post(name: .markovOpenSwitchServerModal, object: nil)
            }

            dropdownRow(title: L10n.tr(lang, ru: "Параметры…", en: "Settings…")) {
                showWorkspaceActionsMenu = false
                supervisor.showInlineSettings = true
            }

            dropdownRow(
                title: !supervisor.isAgentServiceStopped
                    ? L10n.tr(lang, ru: "Остановить агент…", en: "Stop agent…")
                    : L10n.tr(lang, ru: "Запустить агент", en: "Start agent")
            ) {
                showWorkspaceActionsMenu = false
                if !supervisor.isAgentServiceStopped {
                    showStopAgentConfirm = true
                } else {
                    supervisor.isAgentServiceStopped = false
                    supervisor.acceptingTasks = true
                    Task { await supervisor.startEngine() }
                }
            }

            dropdownRow(
                title: L10n.tr(lang, ru: "Отвязать Mac…", en: "Unpair Mac…"),
                isDanger: true
            ) {
                showWorkspaceActionsMenu = false
                showUnpairConfirm = true
            }

            dropdownRow(title: L10n.tr(lang, ru: "Закрыть", en: "Close")) {
                showWorkspaceActionsMenu = false
            }
        }
        .padding(6)
        .frame(width: 214)
        .background(
            MarkovPalette.sheet,
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(MarkovPalette.line, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.18), radius: 18, x: 0, y: 10)
    }

    private func dropdownRow(
        title: String,
        isHighlightedFirst: Bool = false,
        isDanger: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        DropdownMenuRowView(
            title: title,
            defaultHighlight: isHighlightedFirst,
            isDanger: isDanger,
            action: action
        )
    }

    // MARK: - `7.01–7.20 Параметры · Марков Агент` (1:1 Figma Inline Screen)

    private var inlineSettingsContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                // Card 1: Основные параметры
                MarkovCardSurface(horizontalPadding: 16, verticalPadding: 10) {
                    VStack(spacing: 7) {
                        // Row 1: Язык интерфейса
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(L10n.tr(lang, ru: "Язык интерфейса", en: "Interface language"))
                                    .font(.system(size: 13))
                                    .foregroundStyle(MarkovPalette.ink)
                                Text(supervisor.language.displayTitle)
                                    .font(.system(size: 12))
                                    .foregroundStyle(MarkovPalette.sub)
                            }
                            Spacer()
                            MarkovCapsuleButton(
                                L10n.tr(lang, ru: "Изменить…", en: "Change…"),
                                role: .secondary,
                                minWidth: 94
                            ) {
                                settingsModal = .language
                            }
                        }
                        .frame(height: 46)

                        MarkovHairlineDivider()

                        // Row 2: Оформление
                        HStack(spacing: 8) {
                            Text(L10n.tr(lang, ru: "Оформление", en: "Appearance"))
                                .font(.system(size: 13))
                                .foregroundStyle(MarkovPalette.ink)
                            Spacer()
                            MarkovCapsuleButton(
                                supervisor.appearanceMode.title(lang),
                                role: .secondary,
                                minWidth: 76
                            ) {
                                supervisor.appearanceMode = supervisor.appearanceMode.next
                            }
                        }
                        .frame(height: 42)

                        MarkovHairlineDivider()

                        // Row 3: Автозапуск
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(L10n.tr(lang, ru: "Автозапуск", en: "Launch at login"))
                                    .font(.system(size: 13))
                                    .foregroundStyle(MarkovPalette.ink)
                                Text(
                                    L10n.tr(
                                        lang,
                                        ru: "Запускать агент при входе в macOS",
                                        en: "Start agent when signing in to macOS"
                                    )
                                )
                                .font(.system(size: 12))
                                .foregroundStyle(MarkovPalette.sub)
                            }
                            Spacer()
                            MarkovGlassSwitch(
                                isOn: Binding(
                                    get: { supervisor.launchAtLoginEnabled },
                                    set: { supervisor.setLaunchAtLogin($0) }
                                )
                            )
                        }
                        .frame(height: 46)
                    }
                }

                // Section Header: Универсальный доступ
                MarkovSectionHeader(L10n.tr(lang, ru: "Универсальный доступ", en: "Accessibility")) {
                    Text(L10n.tr(lang, ru: "Используются настройки macOS", en: "Follows macOS settings"))
                        .font(.system(size: 12))
                        .foregroundStyle(MarkovPalette.sub)
                }

                // Card 2: Системные настройки универсального доступа (`7.04–7.07`)
                MarkovCardSurface(horizontalPadding: 16, verticalPadding: 8) {
                    VStack(spacing: 5) {
                        accessibilityPreviewRow(
                            title: L10n.tr(lang, ru: "Уменьшение прозрачности", en: "Reduce transparency"),
                            subtitle: L10n.tr(
                                lang,
                                ru: "Более плотные поверхности в текущей теме.",
                                en: "Denser surfaces in the active theme."
                            ),
                            isActive: supervisor.previewReduceTransparency
                        ) {
                            supervisor.previewReduceTransparency.toggle()
                        }

                        MarkovHairlineDivider()

                        accessibilityPreviewRow(
                            title: L10n.tr(lang, ru: "Повышенный контраст", en: "Increase contrast"),
                            subtitle: L10n.tr(
                                lang,
                                ru: "Усиленные границы и текст.",
                                en: "Stronger borders and text contrast."
                            ),
                            isActive: supervisor.previewIncreaseContrast
                        ) {
                            supervisor.previewIncreaseContrast.toggle()
                        }

                        MarkovHairlineDivider()

                        accessibilityPreviewRow(
                            title: L10n.tr(lang, ru: "Уменьшение движения", en: "Reduce motion"),
                            subtitle: L10n.tr(
                                lang,
                                ru: "Переключение без анимации.",
                                en: "Instant transitions without animation."
                            ),
                            isActive: supervisor.previewReduceMotion
                        ) {
                            supervisor.previewReduceMotion.toggle()
                        }

                        MarkovHairlineDivider()

                        accessibilityPreviewRow(
                            title: L10n.tr(lang, ru: "Показывать границы", en: "Show button shapes"),
                            subtitle: L10n.tr(
                                lang,
                                ru: "Выделять элементы управления.",
                                en: "Outline interactive controls."
                            ),
                            isActive: supervisor.previewShowBorders
                        ) {
                            supervisor.previewShowBorders.toggle()
                        }
                    }
                }

                // Bottom Help & Done Row (`7.01` `Помощь`)
                HStack(spacing: 9) {
                    MarkovCapsuleButton(
                        L10n.tr(lang, ru: "Об агенте", en: "About Agent"),
                        role: .secondary
                    ) {
                        settingsModal = .about
                    }

                    MarkovCapsuleButton(
                        L10n.tr(lang, ru: "Быстрые команды", en: "Keyboard Shortcuts"),
                        role: .secondary
                    ) {
                        settingsModal = .shortcuts
                    }

                    MarkovCapsuleButton("VoiceOver", role: .secondary) {
                        settingsModal = .voiceOver
                    }

                    Spacer()

                    MarkovCapsuleButton(
                        L10n.tr(lang, ru: "Готово", en: "Done"),
                        role: .primary,
                        minWidth: 67
                    ) {
                        supervisor.showInlineSettings = false
                    }
                    .keyboardShortcut(.defaultAction)
                }
                .frame(height: 34)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 18)
        }
    }

    private func accessibilityPreviewRow(
        title: String,
        subtitle: String,
        isActive: Bool,
        onToggle: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 13))
                    .foregroundStyle(MarkovPalette.ink)
                Text(subtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(MarkovPalette.sub)
            }
            Spacer()
            MarkovCapsuleButton(
                isActive
                    ? L10n.tr(lang, ru: "Включено", en: "Active")
                    : L10n.tr(lang, ru: "Просмотр", en: "Preview"),
                role: isActive ? .primary : .secondary,
                minWidth: 87,
                action: onToggle
            )
        }
        .frame(height: 43)
    }

    // MARK: - Top-Level Modals (`2.07 Остановка службы`, `2.11/2.12 Отвязка Mac`, `7.02`, `7.03`, `7.10`, `7.11`)

    private var stopAgentModal: some View {
        MarkovModalDialog(
            title: L10n.tr(lang, ru: "Остановить Марков Агент?", en: "Stop Markov Agent?"),
            width: 384,
            onDismiss: { showStopAgentConfirm = false }
        ) {
            Text(
                L10n.tr(
                    lang,
                    ru: "Приём новых тестов прекратится, а фоновые службы моделей освободят память Mac. Ключ рабочего пространства сохранится.",
                    en: "New test runs will pause and background model services will release Mac memory. Your workspace key remains saved."
                )
            )
            .font(.system(size: 13))
            .foregroundStyle(MarkovPalette.sub)
            .fixedSize(horizontal: false, vertical: true)
        } actionsContent: {
            MarkovCapsuleButton(L10n.tr(lang, ru: "Отмена", en: "Cancel"), role: .secondary) {
                showStopAgentConfirm = false
            }
            MarkovCapsuleButton(L10n.tr(lang, ru: "Остановить агент", en: "Stop Agent"), role: .delete) {
                supervisor.isAgentServiceStopped = true
                supervisor.acceptingTasks = false
                supervisor.stopEngine()
                showStopAgentConfirm = false
            }
        }
    }

    private var unpairMacModal: some View {
        let busyOnRun = (supervisor.activeRunId != nil)
        return MarkovModalDialog(
            title: busyOnRun
                ? L10n.tr(lang, ru: "Нельзя отвязать во время прогона", en: "Cannot Unpair During Active Run")
                : L10n.tr(lang, ru: "Отвязать этот Mac?", en: "Unpair This Mac?"),
            width: 392,
            onDismiss: { showUnpairConfirm = false }
        ) {
            Text(
                busyOnRun
                    ? L10n.tr(
                        lang,
                        ru: "Дождитесь завершения текущего теста или сначала остановите прогон, чтобы безопасно отвязать компьютер.",
                        en: "Wait for the active test run to finish or stop it first before unpairing this Mac."
                    )
                    : L10n.tr(
                        lang,
                        ru: "Агент остановит приём задач из пространства «\(supervisor.workspaceName)» и удалит ключ доступа из Связки ключей macOS.",
                        en: "The agent will stop accepting tasks from “\(supervisor.workspaceName)” and delete the access key from macOS Keychain."
                    )
            )
            .font(.system(size: 13))
            .foregroundStyle(MarkovPalette.sub)
            .fixedSize(horizontal: false, vertical: true)
        } actionsContent: {
            if busyOnRun {
                MarkovCapsuleButton(L10n.tr(lang, ru: "Понятно", en: "OK"), role: .primary) {
                    showUnpairConfirm = false
                }
            } else {
                MarkovCapsuleButton(L10n.tr(lang, ru: "Отмена", en: "Cancel"), role: .secondary) {
                    showUnpairConfirm = false
                }
                MarkovCapsuleButton(L10n.tr(lang, ru: "Отвязать Mac", en: "Unpair Mac"), role: .delete) {
                    supervisor.unpairNode()
                    showUnpairConfirm = false
                }
            }
        }
    }

    @ViewBuilder
    private func settingsSubModalView(_ modal: SettingsSubModal) -> some View {
        switch modal {
        case .language:
            MarkovModalDialog(
                title: L10n.tr(lang, ru: "Язык интерфейса", en: "Interface Language"),
                width: 368,
                onDismiss: { settingsModal = nil }
            ) {
                Text(
                    L10n.tr(
                        lang,
                        ru: "Выберите язык для окон и строки меню.",
                        en: "Choose the language for windows and the menu bar."
                    )
                )
                .font(.system(size: 13))
                .foregroundStyle(MarkovPalette.sub)
            } actionsContent: {
                ForEach(AppLanguage.allCases) { option in
                    MarkovCapsuleButton(
                        option.displayTitle,
                        role: supervisor.language == option ? .primary : .secondary,
                        minWidth: 82
                    ) {
                        supervisor.language = option
                        settingsModal = nil
                    }
                }
            }

        case .about:
            MarkovModalDialog(
                title: L10n.tr(lang, ru: "Марков Агент", en: "Markov Agent"),
                width: 368,
                onDismiss: { settingsModal = nil }
            ) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(
                        L10n.tr(
                            lang,
                            ru: "Версия \(EngineSupervisor.appVersion) · \(supervisor.hardware.osVersionString)",
                            en: "Version \(EngineSupervisor.appVersion) · \(supervisor.hardware.osVersionString)"
                        )
                    )
                    Text("\(supervisor.hardware.macModelName) · \(supervisor.hardware.chipName) · \(supervisor.hardware.totalMemoryGB) \(L10n.tr(lang, ru: "ГБ", en: "GB"))")
                    Text(
                        supervisor.hardware.xcodeAvailable
                            ? L10n.tr(lang, ru: "Xcode 27.3 · Metal доступен", en: "Xcode 27.3 · Metal available")
                            : L10n.tr(lang, ru: "Metal доступен", en: "Metal available")
                    )
                }
                .font(.system(size: 13))
                .foregroundStyle(MarkovPalette.sub)
            } actionsContent: {
                MarkovCapsuleButton(L10n.tr(lang, ru: "Готово", en: "Done"), role: .primary, minWidth: 74) {
                    settingsModal = nil
                }
            }

        case .shortcuts:
            MarkovModalDialog(
                title: L10n.tr(lang, ru: "Быстрые команды", en: "Keyboard Shortcuts"),
                width: 376,
                onDismiss: { settingsModal = nil }
            ) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(
                        L10n.tr(
                            lang,
                            ru: "Для активного окна Марков Агент.",
                            en: "Available when Markov Agent is active."
                        )
                    )
                    .font(.system(size: 12))
                    .foregroundStyle(MarkovPalette.sub)

                    shortcutRow(L10n.tr(lang, ru: "Показать главное окно", en: "Show main window"), keys: "⌘0")
                    shortcutRow(L10n.tr(lang, ru: "Выбрать раздел", en: "Switch section"), keys: "⌘1 – ⌘4")
                    shortcutRow(L10n.tr(lang, ru: "Поиск в списке", en: "Search in list"), keys: "⌘F")
                    shortcutRow(L10n.tr(lang, ru: "Параметры", en: "Settings"), keys: "⌘,")
                    shortcutRow(L10n.tr(lang, ru: "Отменить действие", en: "Cancel / Dismiss"), keys: "Escape")
                }
            } actionsContent: {
                MarkovCapsuleButton(L10n.tr(lang, ru: "Закрыть", en: "Close"), role: .secondary) {
                    settingsModal = nil
                }
                MarkovCapsuleButton(L10n.tr(lang, ru: "Готово", en: "Done"), role: .primary) {
                    settingsModal = nil
                }
            }

        case .voiceOver:
            MarkovModalDialog(
                title: "VoiceOver",
                width: 384,
                onDismiss: { settingsModal = nil }
            ) {
                Text(
                    L10n.tr(
                        lang,
                        ru: "Все разделы, переключатели, карточки режимов и строки журнала размечены семантическими метками доступности macOS и поддерживают навигацию с клавиатуры (Tab / Space / Escape).",
                        en: "All sections, switches, mode cards, and event rows expose semantic macOS accessibility labels and full keyboard navigation (Tab / Space / Escape)."
                    )
                )
                .font(.system(size: 13))
                .foregroundStyle(MarkovPalette.sub)
                .fixedSize(horizontal: false, vertical: true)
            } actionsContent: {
                MarkovCapsuleButton(
                    L10n.tr(lang, ru: "Настройки macOS…", en: "macOS Settings…"),
                    role: .secondary
                ) {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.universalaccess") {
                        NSWorkspace.shared.open(url)
                    }
                    settingsModal = nil
                }
                MarkovCapsuleButton(L10n.tr(lang, ru: "Готово", en: "Done"), role: .primary) {
                    settingsModal = nil
                }
            }
        }
    }

    private func shortcutRow(_ label: String, keys: String) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 13))
                .foregroundStyle(MarkovPalette.ink)
            Spacer()
            Text(keys)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(MarkovPalette.blue)
        }
    }
}

private struct DropdownMenuRowView: View {
    let title: String
    let defaultHighlight: Bool
    let isDanger: Bool
    let action: () -> Void

    @State private var isHovered: Bool = false

    var body: some View {
        Button(action: action) {
            HStack {
                Text(title)
                    .font(.system(size: 13))
                    .foregroundStyle(isDanger ? MarkovPalette.danger : MarkovPalette.ink)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .frame(height: 30)
            .background {
                if isHovered || defaultHighlight {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(MarkovPalette.active)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}

extension Notification.Name {
    static let markovOpenSwitchServerModal = Notification.Name("markov.openSwitchServerModal")
}
