import SwiftUI
import AppKit

public struct MenuBarPopoverView: View {
    @Bindable var supervisor: EngineSupervisor
    @Environment(\.openWindow) private var openWindow
    @Namespace private var menuGlassNamespace

    public init(supervisor: EngineSupervisor) {
        self.supervisor = supervisor
    }

    private var lang: AppLanguage { supervisor.language }

    public var body: some View {
        ZStack {
            AmbientAuroraBackground()

            GlassEffectContainer(spacing: 12) {
                VStack(alignment: .leading, spacing: 12) {
                    // Header
                    HStack(spacing: 10) {
                        MarkovGlassEmblemView(size: 32)

                        VStack(alignment: .leading, spacing: 1) {
                            Text(L10n.tr(lang, ru: "Марков Агент", en: "Markov Agent"))
                                .font(.system(size: 14, weight: .bold))
                            Text("v0.16.0 · \(supervisor.hardware.chipName)")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        PulsingStatusPill(
                            state: supervisor.lifecycleState,
                            latencyMs: supervisor.latencyMs,
                            language: lang
                        )
                        .glassEffectID("menubar-status", in: menuGlassNamespace)
                    }

                    // Server & Workspace Card
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Image(systemName: "building.2.crop.circle.fill")
                                .foregroundStyle(MarkovPalette.red)
                            Text(supervisor.workspaceName)
                                .font(.system(size: 12.5, weight: .semibold))
                                .lineLimit(1)
                            Spacer()
                            Text(supervisor.runnerName)
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }

                        HStack(spacing: 6) {
                            Image(systemName: "network")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                            Text(supervisor.normalizedServerURL)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .glassEffect(
                        .regular,
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                    )

                    // Active Hardware Profile Pill
                    HStack(spacing: 8) {
                        Image(systemName: supervisor.selectedProfile.symbolName)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(MarkovPalette.red)
                        Text(supervisor.selectedProfile.pillTitle(lang))
                            .font(.system(size: 12, weight: .semibold))
                        Spacer()
                        Text("\(supervisor.hardware.totalMemoryGB) GB")
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .glassEffect(.regular.interactive(), in: Capsule())

                    // Live Active Run Card (or Readiness Card when idle)
                    if let runId = supervisor.activeRunId {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Label(
                                    L10n.tr(lang, ru: "Активный прогон", en: "Active Run"),
                                    systemImage: "play.circle.fill"
                                )
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(MarkovPalette.amber)

                                Spacer()

                                Text("#\(runId.prefix(8))")
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundStyle(.secondary)
                            }

                            HStack(spacing: 14) {
                                metricMini(
                                    title: L10n.tr(lang, ru: "Шаг", en: "Step"),
                                    value: "\(supervisor.currentStep)"
                                )
                                metricMini(
                                    title: L10n.tr(lang, ru: "Экраны", en: "Screens"),
                                    value: "\(supervisor.screensFound)"
                                )
                                metricMini(
                                    title: L10n.tr(lang, ru: "Симулятор", en: "Simulator"),
                                    value: supervisor.activeSimulator ?? "iOS"
                                )
                            }
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .glassEffect(
                            .regular.tint(MarkovPalette.amber.opacity(0.14)),
                            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                        )
                    } else {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Image(systemName: supervisor.isEngineRunning ? "antenna.radiowaves.left.and.right" : "moon.zzz.fill")
                                    .foregroundStyle(supervisor.isEngineRunning ? MarkovPalette.emerald : .secondary)
                                Text(
                                    supervisor.isEngineRunning
                                        ? L10n.tr(lang, ru: "Ожидание задач от сервера…", en: "Polling for pending test runs…")
                                        : L10n.tr(lang, ru: "Движок остановлен", en: "Engine stopped")
                                )
                                .font(.system(size: 12, weight: .semibold))
                                Spacer()
                            }

                            Text(
                                L10n.tr(
                                    lang,
                                    ru: "Доступно iOS симуляторов: \(supervisor.deviceDiscovery.iosSimulators.count) · ОЗУ: \(String(format: "%.1f", supervisor.hardware.usedMemoryGB))/\(supervisor.hardware.totalMemoryGB) ГБ",
                                    en: "Available iOS simulators: \(supervisor.deviceDiscovery.iosSimulators.count) · RAM: \(String(format: "%.1f", supervisor.hardware.usedMemoryGB))/\(supervisor.hardware.totalMemoryGB) GB"
                                )
                            )
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .glassEffect(
                            .regular,
                            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                        )
                    }

                    Spacer(minLength: 4)

                    // Primary Start / Stop Button
                    Button {
                        withAnimation(.interactiveSpring(response: 0.32, dampingFraction: 0.8)) {
                            supervisor.toggleEngine()
                        }
                    } label: {
                        HStack {
                            Image(systemName: supervisor.isEngineRunning ? "stop.fill" : "play.fill")
                            Text(
                                supervisor.isEngineRunning
                                    ? L10n.tr(lang, ru: "Остановить агент", en: "Stop Engine")
                                    : L10n.tr(lang, ru: "Запустить агент", en: "Start Engine")
                            )
                            .fontWeight(.semibold)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                    }
                    .buttonStyle(.glassProminent)
                    .tint(supervisor.isEngineRunning ? MarkovPalette.amber : MarkovPalette.red)
                    .controlSize(.large)

                    // Secondary actions: Open Control Center + Quit
                    HStack(spacing: 8) {
                        Button {
                            openWindow(id: "main")
                            NSApp.activate(ignoringOtherApps: true)
                        } label: {
                            Label(
                                L10n.tr(lang, ru: "Открыть центр управления", en: "Open Control Center"),
                                systemImage: "macwindow"
                            )
                            .font(.system(size: 12, weight: .medium))
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.glass)

                        Button {
                            supervisor.terminateAllSynchronously()
                            NSApp.terminate(nil)
                        } label: {
                            Text(L10n.tr(lang, ru: "Выход", en: "Quit"))
                                .font(.system(size: 12, weight: .medium))
                        }
                        .buttonStyle(.glass)
                    }
                }
                .padding(16)
            }
        }
        .frame(width: 360, height: 440)
    }

    private func metricMini(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .lineLimit(1)
        }
    }
}
