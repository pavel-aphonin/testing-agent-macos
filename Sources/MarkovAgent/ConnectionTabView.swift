import SwiftUI
import AppKit

public struct ConnectionTabView: View {
    @Bindable var supervisor: EngineSupervisor
    @State private var revealToken: Bool = false
    @State private var deepLinkInput: String = ""
    @State private var showDeepLinkField: Bool = false

    public init(supervisor: EngineSupervisor) {
        self.supervisor = supervisor
    }

    private var lang: AppLanguage { supervisor.language }

    public var body: some View {
        ScrollView {
            GlassEffectContainer(spacing: 16) {
                VStack(alignment: .leading, spacing: 16) {
                    // One-Click Pairing Card (`markov://connect?...`)
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Label(
                                L10n.tr(lang, ru: "Мгновенное сопряжение в 1 клик", en: "One-Click Cloud & On-Prem Pairing"),
                                systemImage: "bolt.badge.checkmark.fill"
                            )
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(MarkovPalette.red)

                            Spacer()

                            Button {
                                if let clip = NSPasteboard.general.string(forType: .string)?
                                    .trimmingCharacters(in: .whitespacesAndNewlines),
                                   clip.lowercased().hasPrefix("markov://"),
                                   let url = URL(string: clip) {
                                    supervisor.handleDeepLink(url)
                                } else {
                                    withAnimation(.interactiveSpring(response: 0.3, dampingFraction: 0.82)) {
                                        showDeepLinkField.toggle()
                                    }
                                }
                            } label: {
                                Label(
                                    L10n.tr(lang, ru: "Вставить markov:// ссылку", en: "Paste markov:// Link"),
                                    systemImage: "link.badge.plus"
                                )
                                .font(.system(size: 12, weight: .medium))
                            }
                            .buttonStyle(.glass)
                        }

                        Text(
                            L10n.tr(
                                lang,
                                ru: "Нажмите «Подключить Mac» в веб-интерфейсе Марков — ссылка markov://connect автоматически передаст сервер, рабочее пространство и сохранит токен mkv_live_… в Связку ключей macOS.",
                                en: "Click 'Connect Mac' in the Markov web dashboard — a markov://connect deep link will auto-populate your server, workspace, and securely store your mkv_live_… token in macOS Keychain."
                            )
                        )
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)

                        if showDeepLinkField {
                            HStack(spacing: 8) {
                                TextField("markov://connect?server=...&token=mkv_live_...&workspace=...", text: $deepLinkInput)
                                    .textFieldStyle(.roundedBorder)
                                    .font(.system(size: 12, design: .monospaced))

                                Button(L10n.tr(lang, ru: "Применить", en: "Apply")) {
                                    if let url = URL(string: deepLinkInput.trimmingCharacters(in: .whitespacesAndNewlines)) {
                                        supervisor.handleDeepLink(url)
                                        deepLinkInput = ""
                                        showDeepLinkField = false
                                    }
                                }
                                .buttonStyle(.glassProminent)
                                .tint(MarkovPalette.red)
                            }
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .glassEffect(
                        .regular.tint(MarkovPalette.red.opacity(0.07)),
                        in: RoundedRectangle(cornerRadius: 20, style: .continuous)
                    )

                    // Presets Row
                    VStack(alignment: .leading, spacing: 10) {
                        Text(L10n.tr(lang, ru: "Среда подключения", en: "Environment Presets"))
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.secondary)

                        HStack(spacing: 12) {
                            ForEach(ServerPreset.allCases) { preset in
                                let isSelected = supervisor.activePreset == preset
                                Button {
                                    withAnimation(.interactiveSpring(response: 0.3, dampingFraction: 0.82)) {
                                        supervisor.applyPreset(preset)
                                    }
                                } label: {
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack {
                                            Image(systemName: presetIcon(preset))
                                                .foregroundStyle(isSelected ? MarkovPalette.red : .secondary)
                                            Text(preset.title(lang))
                                                .font(.system(size: 13, weight: .semibold))
                                            Spacer()
                                            if isSelected {
                                                Image(systemName: "checkmark.circle.fill")
                                                    .foregroundStyle(MarkovPalette.red)
                                            }
                                        }
                                        Text(preset.subtitle)
                                            .font(.system(size: 11, design: .monospaced))
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                    .padding(12)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .buttonStyle(.plain)
                                .glassEffect(
                                    isSelected
                                        ? .regular.tint(MarkovPalette.red.opacity(0.16)).interactive()
                                        : .regular.interactive(),
                                    in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                                )
                            }
                        }
                    }

                    // Connection Credentials Form Card
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(spacing: 14) {
                            VStack(alignment: .leading, spacing: 5) {
                                Text(L10n.tr(lang, ru: "URL сервера Марков", en: "Markov Server URL"))
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                TextField("https://testing-agent-backend.vercel.app", text: $supervisor.serverURL)
                                    .textFieldStyle(.roundedBorder)
                                    .font(.system(size: 13, design: .monospaced))
                            }

                            VStack(alignment: .leading, spacing: 5) {
                                Text(L10n.tr(lang, ru: "Рабочее пространство", en: "Workspace"))
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                TextField("Workspace", text: $supervisor.workspaceName)
                                    .textFieldStyle(.roundedBorder)
                                    .font(.system(size: 13))
                                    .frame(width: 210)
                            }
                        }

                        HStack(spacing: 14) {
                            VStack(alignment: .leading, spacing: 5) {
                                HStack {
                                    Text(L10n.tr(lang, ru: "Токен раннера (Keychain)", en: "Runner Token (Keychain)"))
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(.secondary)
                                    Spacer()
                                    Label(
                                        L10n.tr(lang, ru: "Связка ключей macOS", en: "macOS Keychain"),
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
                                    .textFieldStyle(.roundedBorder)
                                    .font(.system(size: 13, design: .monospaced))
                                    .onSubmit {
                                        supervisor.persistTokenToKeychain()
                                    }

                                    Button {
                                        revealToken.toggle()
                                    } label: {
                                        Image(systemName: revealToken ? "eye.slash.fill" : "eye.fill")
                                    }
                                    .buttonStyle(.glass)

                                    Button(L10n.tr(lang, ru: "Сохранить", en: "Save")) {
                                        supervisor.persistTokenToKeychain()
                                    }
                                    .buttonStyle(.glass)
                                }
                            }

                            VStack(alignment: .leading, spacing: 5) {
                                Text(L10n.tr(lang, ru: "Имя этого Mac", en: "Runner Node Name"))
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                TextField("Mac Runner", text: $supervisor.runnerName)
                                    .textFieldStyle(.roundedBorder)
                                    .font(.system(size: 13))
                                    .frame(width: 210)
                            }
                        }
                    }
                    .padding(16)
                    .glassEffect(
                        .regular,
                        in: RoundedRectangle(cornerRadius: 20, style: .continuous)
                    )

                    // Live Heartbeat & Control Bar
                    HStack(spacing: 14) {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 8) {
                                Circle()
                                    .fill(supervisor.isConnected ? MarkovPalette.emerald : Color.secondary.opacity(0.5))
                                    .frame(width: 9, height: 9)

                                Text(
                                    supervisor.connectionStatusDetail
                                        ?? (supervisor.isConnected
                                            ? L10n.tr(lang, ru: "Связь с сервером активна", en: "Heartbeat active")
                                            : L10n.tr(lang, ru: "Готов к проверке соединения", en: "Ready to test connection"))
                                )
                                .font(.system(size: 13, weight: .semibold))

                                if let ms = supervisor.latencyMs {
                                    Text("\(ms) ms")
                                        .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 2)
                                        .glassEffect(.regular, in: Capsule())
                                }
                            }

                            if let hb = supervisor.lastHeartbeat {
                                Text(
                                    L10n.tr(lang, ru: "Последний heartbeat: ", en: "Last heartbeat: ")
                                    + hb.formatted(date: .omitted, time: .standard)
                                )
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                            } else {
                                Text("POST /api/internal/runs/heartbeat · TA_BUS_MODE=memory (без Docker и Redis)")
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundStyle(.secondary)
                            }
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
                                Text(L10n.tr(lang, ru: "Проверить связь", en: "Test Heartbeat"))
                            }
                        }
                        .buttonStyle(.glass)
                        .disabled(supervisor.isTestingConnection)

                        Button {
                            withAnimation(.interactiveSpring(response: 0.32, dampingFraction: 0.8)) {
                                supervisor.toggleEngine()
                            }
                        } label: {
                            Label(
                                supervisor.isEngineRunning
                                    ? L10n.tr(lang, ru: "Остановить агент", en: "Stop Agent")
                                    : L10n.tr(lang, ru: "Запустить агент", en: "Start Agent"),
                                systemImage: supervisor.isEngineRunning ? "stop.fill" : "play.fill"
                            )
                            .fontWeight(.semibold)
                            .padding(.horizontal, 6)
                        }
                        .buttonStyle(.glassProminent)
                        .tint(supervisor.isEngineRunning ? MarkovPalette.amber : MarkovPalette.red)
                    }
                    .padding(16)
                    .glassEffect(
                        .regular,
                        in: RoundedRectangle(cornerRadius: 20, style: .continuous)
                    )
                }
                .padding(20)
            }
        }
    }

    private func presetIcon(_ preset: ServerPreset) -> String {
        switch preset {
        case .vercelCloud: return "icloud.fill"
        case .localBench: return "desktopcomputer"
        case .customEnterprise: return "building.2.fill"
        }
    }
}
