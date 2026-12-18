import SwiftUI
import AppKit

public struct ControlCenterView: View {
    @Bindable var supervisor: EngineSupervisor
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var colorScheme

    public init(supervisor: EngineSupervisor) {
        self.supervisor = supervisor
    }

    private var lang: AppLanguage { supervisor.language }

    private func tabCountBadge(_ tab: ControlTab) -> String? {
        switch tab {
        case .connection, .console:
            return nil
        case .models:
            let count = supervisor.modelManager.installedFilesBySpecID.count
            return count > 0 ? "\(count)" : "11"
        case .devices:
            let count = supervisor.deviceDiscovery.iosSimulators.count + supervisor.deviceDiscovery.androidAVDs.count
            return count > 0 ? "\(count)" : nil
        }
    }

    public var body: some View {
        ZStack {
            // Configure NSWindow to be genuinely transparent with unified hidden titlebar
            TransparentLiquidGlassWindowBridge(reduceTransparency: reduceTransparency)
                .frame(width: 0, height: 0)

            // Genuine translucent behind-window Gaussian blur across the entire 960x656 window
            // (.hudWindow in Dark / .popover in Light are true translucent AppKit materials, unlike opaque .underWindowBackground!)
            if reduceTransparency {
                Color(nsColor: .windowBackgroundColor)
                    .ignoresSafeArea()
            } else {
                ZStack {
                    BehindWindowVisualEffectView(
                        material: colorScheme == .dark ? .hudWindow : .popover,
                        blendingMode: .behindWindow
                    )
                    MarkovPalette.windowShellTint
                }
                .ignoresSafeArea()
            }

            // 1:1 Figma Two-Layer Split Architecture:
            HStack(spacing: 0) {
                floatingLiquidGlassSidebar
                    .padding(.leading, 10)
                    .padding(.trailing, 10)
                    .padding(.top, 10)
                    .padding(.bottom, 12)
                    .frame(width: 252)

                rightContentLayer
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .ignoresSafeArea()
        .frame(minWidth: 940, idealWidth: 960, minHeight: 640, idealHeight: 656)
        .onOpenURL { url in
            supervisor.handleDeepLink(url)
        }
        .sheet(isPresented: $supervisor.showSettingsSheet) {
            MarkovSettingsSheet(supervisor: supervisor)
        }
    }

    // MARK: - Left Floating Liquid Glass Sidebar (`232pt`, `r=14`, concentric `r=8` items)

    private var floatingLiquidGlassSidebar: some View {
        let sidebarShape = RoundedRectangle(cornerRadius: 14, style: .continuous)

        return VStack(alignment: .leading, spacing: 0) {
            // Clearance for native macOS traffic lights sitting inside top-left of floating sidebar
            Spacer()
                .frame(height: 36)

            // Brand Lockup (`М` squircle + Марков Агент + macOS 27.3 · v0.16.3)
            HStack(spacing: 10) {
                MarkovGlassEmblemView(size: 32)

                VStack(alignment: .leading, spacing: 1) {
                    Text(L10n.tr(lang, ru: "Марков Агент", en: "Markov Agent"))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.primary)
                    Text("macOS 27.3 · v\(EngineSupervisor.appVersion)")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 14)

            // 4 Concentric Navigation Rows (`r=8`, `32pt` height)
            VStack(spacing: 4) {
                ForEach(ControlTab.allCases) { tab in
                    sidebarNavRow(tab)
                }
            }
            .padding(.horizontal, 6)

            Spacer(minLength: 12)

            // Bottom Pinned Hardware Telemetry & Settings Menu inside the SAME r=14 sidebar
            VStack(alignment: .leading, spacing: 8) {
                Rectangle()
                    .fill(MarkovPalette.hairline)
                    .frame(height: 1)

                HStack(alignment: .center, spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(supervisor.hardware.chipName) · \(supervisor.hardware.totalMemoryGB) \(L10n.tr(lang, ru: "ГБ ОЗУ", en: "GB RAM"))")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)

                        Text(
                            supervisor.hardware.xcodeAvailable
                                ? L10n.tr(lang, ru: "Xcode 27.3 · Metal GPU готов", en: "Xcode 27.3 · Metal GPU Ready")
                                : L10n.tr(lang, ru: "Режим: \(supervisor.selectedProfile.shortTitle(.ru))", en: "Mode: \(supervisor.selectedProfile.shortTitle(.en))")
                        )
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(MarkovPalette.successText)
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
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(.secondary)
                            .frame(width: 24, height: 24)
                            .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()
                    .accessibilityLabel(L10n.tr(lang, ru: "Параметры и язык", en: "Settings and language"))
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 12)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            if reduceTransparency {
                sidebarShape
                    .fill(Color(nsColor: .controlBackgroundColor))
            } else {
                sidebarShape
                    .fill(MarkovPalette.sidebarTint)
            }
        }
        .overlay(
            sidebarShape
                .strokeBorder(
                    LinearGradient(
                        colors: [MarkovPalette.specularRim, MarkovPalette.cardBorder],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        )
        .shadow(color: Color.black.opacity(0.18), radius: 14, x: 0, y: 6)
    }

    private func sidebarNavRow(_ tab: ControlTab) -> some View {
        let isSelected = (supervisor.selectedTab == tab)
        let badge = tabCountBadge(tab)

        return Button {
            withAnimation(.interactiveSpring(response: 0.24, dampingFraction: 0.86)) {
                supervisor.selectedTab = tab
            }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: tab.symbolName)
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(isSelected ? MarkovPalette.blueText : .secondary)
                    .frame(width: 18, alignment: .center)

                Text(tab.title(lang))
                    .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Spacer(minLength: 4)

                if let badge {
                    Text(badge)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(isSelected ? MarkovPalette.blueText : .secondary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(
                            isSelected ? MarkovPalette.blueTint : MarkovPalette.badgeNeutralFill,
                            in: Capsule()
                        )
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 32)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(MarkovPalette.sidebarSelectedFill)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(MarkovPalette.sidebarSelectedBorder, lineWidth: 0.75)
                        )
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
        .focusable()
        .focusEffect(cornerRadius: 8)
        .accessibilityLabel(badge != nil ? "\(tab.title(lang)), \(badge!)" : tab.title(lang))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // MARK: - Right Frosted Content Layer + Unified 32pt Toolbar Axis

    private var rightContentLayer: some View {
        ZStack(alignment: .leading) {
            // Frosted translucent surface (more frosted than sidebar for Apple HIG 2-layer optical depth)
            if reduceTransparency {
                Color(nsColor: .windowBackgroundColor)
            } else {
                MarkovPalette.contentLayerTint
            }

            // Left vertical separator border between functional sidebar zone & content layer
            HStack(spacing: 0) {
                Rectangle()
                    .fill(MarkovPalette.hairline)
                    .frame(width: 1)
                Spacer(minLength: 0)
            }

            VStack(alignment: .leading, spacing: 14) {
                // Unified Toolbar Row (centerY = 12 + 16 = 28pt from window top, aligned with traffic lights!)
                HStack(alignment: .center, spacing: 12) {
                    Text(supervisor.selectedTab.windowTitle(lang))
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.primary)

                    Spacer()

                    MarkovToolbarStatusCapsule(supervisor: supervisor)
                }
                .frame(height: 32)
                .padding(.top, 12)
                .padding(.horizontal, 24)

                // Active Tab Body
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
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
    }
}

private struct MarkovSettingsSheet: View {
    @Bindable var supervisor: EngineSupervisor
    @Environment(\.dismiss) private var dismiss

    private var lang: AppLanguage { supervisor.language }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                MarkovGlassEmblemView(size: 30)
                VStack(alignment: .leading, spacing: 1) {
                    Text(L10n.tr(lang, ru: "Параметры Марков Агент", en: "Markov Agent Settings"))
                        .font(.system(size: 15, weight: .bold))
                    Text("v\(EngineSupervisor.appVersion) · \(supervisor.hardware.chipName)")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }

            MarkovGroupedSection {
                MarkovFormRow(
                    title: L10n.tr(lang, ru: "Язык интерфейса", en: "Interface Language"),
                    showDivider: true
                ) {
                    MarkovSegmentedCapsule(
                        options: AppLanguage.allCases,
                        selection: $supervisor.language,
                        label: \.displayTitle
                    )
                }

                MarkovFormRow(
                    title: L10n.tr(lang, ru: "Запускать в строке меню при входе в macOS", en: "Launch in menu bar at macOS login"),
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
                    title: L10n.tr(lang, ru: "Прямая видео-трансляция симулятора в облако", en: "Live simulator streaming to cloud"),
                    showDivider: false
                ) {
                    MarkovGlassSwitch(isOn: $supervisor.liveMirrorEnabled)
                }
            }

            HStack {
                Spacer()
                MarkovCapsuleButton(L10n.tr(lang, ru: "Готово", en: "Done"), role: .blueAction) {
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 460)
    }
}
