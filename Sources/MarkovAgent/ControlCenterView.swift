import SwiftUI

public struct ControlCenterView: View {
    @Bindable var supervisor: EngineSupervisor
    @Namespace private var navGlassNamespace

    public init(supervisor: EngineSupervisor) {
        self.supervisor = supervisor
    }

    private var lang: AppLanguage { supervisor.language }

    public var body: some View {
        ZStack {
            AmbientAuroraBackground()

            VStack(spacing: 0) {
                topNavigationHeader
                    .padding(.horizontal, 20)
                    .padding(.top, 14)
                    .padding(.bottom, 10)

                Divider()
                    .opacity(0.3)

                // Tab Content with fluid interactiveSpring transitions
                ZStack {
                    switch supervisor.selectedTab {
                    case .connection:
                        ConnectionTabView(supervisor: supervisor)
                            .transition(.opacity.combined(with: .move(edge: .leading)))
                    case .models:
                        AIProfilesTabView(supervisor: supervisor)
                            .transition(.opacity)
                    case .devices:
                        DevicesTabView(supervisor: supervisor)
                            .transition(.opacity)
                    case .console:
                        ConsoleTabView(supervisor: supervisor)
                            .transition(.opacity.combined(with: .move(edge: .trailing)))
                    }
                }
                .animation(.interactiveSpring(response: 0.34, dampingFraction: 0.84), value: supervisor.selectedTab)
            }
        }
        .frame(minWidth: 760, minHeight: 580)
        .containerBackground(.ultraThinMaterial, for: .window)
        .onOpenURL { url in
            supervisor.handleDeepLink(url)
        }
    }

    private var topNavigationHeader: some View {
        GlassEffectContainer(spacing: 12) {
            HStack(spacing: 14) {
                // Brand Emblem & Version
                HStack(spacing: 10) {
                    MarkovGlassEmblemView(size: 36)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(L10n.tr(lang, ru: "Марков Агент", en: "Markov Agent"))
                            .font(.system(size: 15, weight: .bold))
                        Text("v0.16.1 · \(supervisor.selectedProfile.pillTitle(lang))")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer(minLength: 8)

                // Interactive Liquid Glass Segmented Tab Bar
                HStack(spacing: 4) {
                    ForEach(ControlTab.allCases) { tab in
                        let isSelected = supervisor.selectedTab == tab
                        Button {
                            withAnimation(.interactiveSpring(response: 0.32, dampingFraction: 0.82)) {
                                supervisor.selectedTab = tab
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: tab.symbolName)
                                    .font(.system(size: 12, weight: .semibold))
                                Text(tab.title(lang))
                                    .font(.system(size: 12.5, weight: isSelected ? .bold : .medium))
                            }
                            .foregroundStyle(isSelected ? MarkovPalette.red : .primary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                        }
                        .buttonStyle(.plain)
                        .glassEffect(
                            isSelected
                                ? .regular.tint(MarkovPalette.red.opacity(0.16)).interactive()
                                : .clear.interactive(),
                            in: Capsule()
                        )
                        .glassEffectID("tab-\(tab.rawValue)", in: navGlassNamespace)
                    }
                }
                .padding(4)
                .glassEffect(.regular, in: Capsule())

                Spacer(minLength: 8)

                // Live Status Pill + Language Switcher
                PulsingStatusPill(
                    state: supervisor.lifecycleState,
                    latencyMs: supervisor.latencyMs,
                    language: lang
                )

                Button {
                    withAnimation(.interactiveSpring(response: 0.28, dampingFraction: 0.82)) {
                        supervisor.language = (supervisor.language == .ru) ? .en : .ru
                    }
                } label: {
                    Text(supervisor.language.rawValue)
                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                        .frame(width: 28)
                }
                .buttonStyle(.glass)
                .help(L10n.tr(lang, ru: "Переключить язык RU / EN", en: "Switch language RU / EN"))
            }
        }
    }
}
