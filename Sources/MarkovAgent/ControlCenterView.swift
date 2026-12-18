import SwiftUI

public struct ControlCenterView: View {
    @Bindable var supervisor: EngineSupervisor
    @Namespace private var navGlassNamespace

    public init(supervisor: EngineSupervisor) {
        self.supervisor = supervisor
    }

    private var lang: AppLanguage { supervisor.language }

    private func tabBadgeColor(_ tab: ControlTab) -> Color {
        switch tab {
        case .connection: return Color(red: 0.04, green: 0.52, blue: 1.0)   // Apple System Blue
        case .models:     return Color(red: 0.75, green: 0.35, blue: 0.95)  // Apple System Purple
        case .devices:    return Color(red: 0.19, green: 0.82, blue: 0.35)  // Apple System Green
        case .console:    return Color(red: 0.45, green: 0.47, blue: 0.52)  // Apple System Slate
        }
    }

    private func tabCountBadge(_ tab: ControlTab) -> String? {
        switch tab {
        case .connection: return nil
        case .models:
            let count = supervisor.modelManager.installedFilesBySpecID.count
            return count > 0 ? "\(count)" : nil
        case .devices:
            let count = supervisor.deviceDiscovery.iosSimulators.count + supervisor.deviceDiscovery.androidAVDs.count
            return count > 0 ? "\(count)" : nil
        case .console: return nil
        }
    }

    public var body: some View {
        NavigationSplitView {
            VStack(alignment: .leading, spacing: 0) {
                // Brand Lockup inside macOS 27.3 Floating Liquid Glass Sidebar
                HStack(spacing: 10) {
                    MarkovGlassEmblemView(size: 34)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(L10n.tr(lang, ru: "Марков Агент", en: "Markov Agent"))
                            .font(.system(size: 13.5, weight: .semibold))
                        Text("macOS 27.3 · v0.16.1")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 14)
                .padding(.top, 10)
                .padding(.bottom, 14)

                // Apple System Settings-style Navigation Rows
                VStack(spacing: 4) {
                    ForEach(ControlTab.allCases) { tab in
                        let isSelected = supervisor.selectedTab == tab
                        Button {
                            withAnimation(.interactiveSpring(response: 0.28, dampingFraction: 0.86)) {
                                supervisor.selectedTab = tab
                            }
                        } label: {
                            HStack(spacing: 10) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .fill(tabBadgeColor(tab).gradient)
                                        .frame(width: 22, height: 22)
                                    Image(systemName: tab.symbolName)
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundStyle(.white)
                                }

                                Text(tab.title(lang))
                                    .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                                    .foregroundStyle(.primary)

                                Spacer(minLength: 4)

                                if let countText = tabCountBadge(tab) {
                                    Text(countText)
                                        .font(.system(size: 10.5, weight: .medium, design: .rounded))
                                        .foregroundStyle(.secondary)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 2)
                                        .background(.quaternary, in: Capsule())
                                }
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .background {
                            if isSelected {
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(.primary.opacity(0.11))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                                            .strokeBorder(.white.opacity(0.18), lineWidth: 0.75)
                                    )
                            }
                        }
                    }
                }
                .padding(.horizontal, 10)

                Spacer(minLength: 12)

                // Pinned Bottom Apple Silicon Hardware Capsule
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(supervisor.hardware.chipName) · \(supervisor.hardware.totalMemoryGB) \(L10n.tr(lang, ru: "ГБ", en: "GB"))")
                        .font(.system(size: 12, weight: .semibold))
                    Text(
                        supervisor.hardware.xcodeAvailable
                            ? L10n.tr(lang, ru: "Xcode 27.3 · Metal GPU активен", en: "Xcode 27.3 · Metal GPU Active")
                            : L10n.tr(lang, ru: "Режим: \(supervisor.selectedProfile.title(.ru))", en: "Mode: \(supervisor.selectedProfile.title(.en))")
                    )
                    .font(.system(size: 10.5))
                    .foregroundStyle(MarkovPalette.emerald)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                .padding(.horizontal, 10)
                .padding(.bottom, 12)
            }
            .navigationSplitViewColumnWidth(min: 224, ideal: 236, max: 260)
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
                        Text(
                            supervisor.isEngineRunning
                                ? L10n.tr(lang, ru: "Остановить", en: "Stop")
                                : L10n.tr(lang, ru: "Запустить", en: "Start")
                        )
                        .font(.system(size: 12, weight: .semibold))
                    }
                    .buttonStyle(.glassProminent)
                    .tint(supervisor.isEngineRunning ? .secondary : MarkovPalette.red)

                    Button {
                        withAnimation(.interactiveSpring(response: 0.25, dampingFraction: 0.85)) {
                            supervisor.language = (supervisor.language == .ru) ? .en : .ru
                        }
                    } label: {
                        Text("\(supervisor.language.rawValue)")
                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                    }
                    .buttonStyle(.glass)
                    .help(L10n.tr(lang, ru: "Переключить язык RU / EN", en: "Switch language RU / EN"))
                }
            }
        }
        .frame(minWidth: 860, minHeight: 600)
        .containerBackground(.ultraThinMaterial, for: .window)
        .onOpenURL { url in
            supervisor.handleDeepLink(url)
        }
    }
}
