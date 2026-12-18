import SwiftUI

public struct ControlCenterView: View {
    @Bindable var supervisor: EngineSupervisor
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    public init(supervisor: EngineSupervisor) {
        self.supervisor = supervisor
    }

    private var lang: AppLanguage { supervisor.language }

    private func tabCountBadge(_ tab: ControlTab) -> String? {
        switch tab {
        case .connection:
            return nil
        case .models:
            let count = supervisor.modelManager.installedFilesBySpecID.count
            return count > 0 ? "\(count)" : nil
        case .devices:
            let count = supervisor.deviceDiscovery.iosSimulators.count + supervisor.deviceDiscovery.androidAVDs.count
            return count > 0 ? "\(count)" : nil
        case .console:
            return nil
        }
    }

    public var body: some View {
        NavigationSplitView {
            VStack(alignment: .leading, spacing: 0) {
                // Brand Lockup inside macOS 27.3 Floating Liquid Glass Sidebar
                HStack(spacing: 10) {
                    MarkovGlassEmblemView(size: 32)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(L10n.tr(lang, ru: "Марков Агент", en: "Markov Agent"))
                            .font(.system(size: 13.5, weight: .semibold))
                        Text("macOS 27.3 · v\(EngineSupervisor.appVersion)")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 14)
                .padding(.top, 10)
                .padding(.bottom, 12)

                // Concentric Navigation Container (r=14 outer, 6pt symmetric padding, r=8 nav rows, minHeight: 32pt)
                VStack(spacing: 3) {
                    ForEach(ControlTab.allCases) { tab in
                        sidebarRow(tab)
                    }
                }
                .padding(6)
                .markovGlassCard(cornerRadius: 14)
                .padding(.horizontal, 10)

                Spacer(minLength: 12)

                // Pinned Bottom Apple Silicon Hardware & Settings Footer (r=14)
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(supervisor.hardware.chipName) · \(supervisor.hardware.totalMemoryGB) \(L10n.tr(lang, ru: "ГБ", en: "GB"))")
                            .font(.system(size: 11.5, weight: .semibold))
                            .lineLimit(1)
                        Text(
                            supervisor.hardware.xcodeAvailable
                                ? L10n.tr(lang, ru: "Xcode · Metal GPU готов", en: "Xcode · Metal GPU Ready")
                                : L10n.tr(lang, ru: "Режим: \(supervisor.selectedProfile.shortTitle(.ru))", en: "Mode: \(supervisor.selectedProfile.shortTitle(.en))")
                        )
                        .font(.system(size: 10.5))
                        .foregroundStyle(MarkovPalette.emerald)
                        .lineLimit(1)
                    }

                    Spacer(minLength: 4)

                    Menu {
                        Section(L10n.tr(lang, ru: "Язык интерфейса", en: "Interface Language")) {
                            ForEach(AppLanguage.allCases) { option in
                                Button {
                                    supervisor.language = option
                                } label: {
                                    if supervisor.language == option {
                                        Label(option.displayTitle, systemImage: "checkmark")
                                    } else {
                                        Text(option.displayTitle)
                                    }
                                }
                            }
                        }
                        Divider()
                        Button {
                            supervisor.showSettingsSheet = true
                        } label: {
                            Label(
                                L10n.tr(lang, ru: "Параметры… (⌘,)", en: "Settings… (⌘,)"),
                                systemImage: "gearshape"
                            )
                        }
                    } label: {
                        Image(systemName: "gearshape")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.secondary)
                            .frame(width: 28, height: 28)
                            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()
                    .accessibilityLabel(L10n.tr(lang, ru: "Параметры и выбор языка", en: "Settings and language menu"))
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 9)
                .markovGlassCard(cornerRadius: 14)
                .padding(.horizontal, 10)
                .padding(.bottom, 12)
            }
            .navigationSplitViewColumnWidth(min: 228, ideal: 240, max: 264)
        } detail: {
            ZStack {
                AmbientAuroraBackground()

                Group {
                    switch supervisor.selectedTab {
                    case .connection:
                        ConnectionTabView(supervisor: supervisor)
                    case .models:
                        AIProfilesTabView(supervisor: supervisor)
                    case .devices:
                        DevicesTabView(supervisor: supervisor)
                    case .console:
                        ConsoleTabView(supervisor: supervisor)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .navigationTitle(supervisor.selectedTab.title(lang))
            .toolbar {
                ToolbarItemGroup(placement: .primaryAction) {
                    PulsingStatusPill(
                        state: supervisor.lifecycleState,
                        latencyMs: supervisor.latencyMs,
                        language: lang
                    )

                    Button {
                        supervisor.toggleEngine()
                    } label: {
                        Label(
                            supervisor.isEngineRunning
                                ? L10n.tr(lang, ru: "Остановить", en: "Stop")
                                : L10n.tr(lang, ru: "Запустить", en: "Start"),
                            systemImage: supervisor.isEngineRunning ? "stop.fill" : "play.fill"
                        )
                        .font(.system(size: 12, weight: .semibold))
                        .frame(minWidth: 96, minHeight: 28)
                    }
                    .buttonStyle(.glassProminent)
                    .tint(supervisor.isEngineRunning ? .secondary : MarkovPalette.red)
                    .accessibilityLabel(
                        supervisor.isEngineRunning
                            ? L10n.tr(lang, ru: "Остановить Марков Агент", en: "Stop Markov Agent")
                            : L10n.tr(lang, ru: "Запустить Марков Агент", en: "Start Markov Agent")
                    )
                }
            }
        }
        .frame(minWidth: 880, minHeight: 620)
        .containerBackground(reduceTransparency ? AnyShapeStyle(Color(nsColor: .windowBackgroundColor)) : AnyShapeStyle(.ultraThinMaterial), for: .window)
        .onOpenURL { url in
            supervisor.handleDeepLink(url)
        }
        .sheet(isPresented: $supervisor.showSettingsSheet) {
            MarkovSettingsSheet(supervisor: supervisor)
        }
    }

    private func sidebarRow(_ tab: ControlTab) -> some View {
        let isSelected = supervisor.selectedTab == tab
        let countText = tabCountBadge(tab)

        return Button {
            withAnimation(.interactiveSpring(response: 0.26, dampingFraction: 0.86)) {
                supervisor.selectedTab = tab
            }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: tab.symbolName)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(isSelected ? MarkovPalette.blue : .secondary)
                    .frame(width: 20, alignment: .center)

                Text(tab.title(lang))
                    .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(.primary)

                Spacer(minLength: 4)

                if let countText {
                    Text(countText)
                        .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(isSelected ? MarkovPalette.blue : .secondary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(
                            isSelected ? MarkovPalette.blue.opacity(0.14) : Color.secondary.opacity(0.14),
                            in: Capsule()
                        )
                }
            }
            .padding(.horizontal, 8)
            .frame(minHeight: 32)
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
        .background {
            if isSelected {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(MarkovPalette.blue.opacity(0.13))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(MarkovPalette.blue.opacity(0.26), lineWidth: 0.75)
                    )
            }
        }
        .focusable()
        .focusEffect(cornerRadius: 8)
        .accessibilityLabel(
            countText != nil
                ? "\(tab.title(lang)), \(countText!)"
                : tab.title(lang)
        )
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct MarkovSettingsSheet: View {
    @Bindable var supervisor: EngineSupervisor
    @Environment(\.dismiss) private var dismiss

    private var lang: AppLanguage { supervisor.language }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 10) {
                MarkovGlassEmblemView(size: 30)
                VStack(alignment: .leading, spacing: 1) {
                    Text(L10n.tr(lang, ru: "Параметры Марков Агент", en: "Markov Agent Settings"))
                        .font(.system(size: 15, weight: .bold))
                    Text("v\(EngineSupervisor.appVersion) · \(supervisor.hardware.chipName)")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }

            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(L10n.tr(lang, ru: "Язык интерфейса", en: "Interface Language"))
                        .font(.system(size: 13, weight: .medium))
                    Spacer()
                    Picker(
                        L10n.tr(lang, ru: "Язык интерфейса", en: "Interface Language"),
                        selection: $supervisor.language
                    ) {
                        ForEach(AppLanguage.allCases) { option in
                            Text(option.displayTitle).tag(option)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(width: 220)
                }

                Divider()

                Toggle(
                    isOn: Binding(
                        get: { supervisor.launchAtLoginEnabled },
                        set: { supervisor.setLaunchAtLogin($0) }
                    )
                ) {
                    Text(
                        L10n.tr(
                            lang,
                            ru: "Запускать в строке меню при входе в macOS",
                            en: "Launch in menu bar at macOS login"
                        )
                    )
                    .font(.system(size: 13))
                }
                .toggleStyle(.switch)

                Toggle(isOn: $supervisor.liveMirrorEnabled) {
                    Text(
                        L10n.tr(
                            lang,
                            ru: "Прямая видео-трансляция симулятора в облако",
                            en: "Live simulator video streaming to cloud"
                        )
                    )
                    .font(.system(size: 13))
                }
                .toggleStyle(.switch)
            }
            .padding(14)
            .markovGlassCard(cornerRadius: 14)

            HStack {
                Spacer()
                Button(L10n.tr(lang, ru: "Готово", en: "Done")) {
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.glassProminent)
                .tint(MarkovPalette.blue)
            }
        }
        .padding(20)
        .frame(width: 440)
    }
}
