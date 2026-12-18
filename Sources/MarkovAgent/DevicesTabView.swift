import SwiftUI

public struct DevicesTabView: View {
    @Bindable var supervisor: EngineSupervisor

    public init(supervisor: EngineSupervisor) {
        self.supervisor = supervisor
    }

    private var lang: AppLanguage { supervisor.language }
    private var discovery: DeviceDiscovery { supervisor.deviceDiscovery }

    public var body: some View {
        ScrollView {
            GlassEffectContainer(spacing: 16) {
                VStack(alignment: .leading, spacing: 16) {
                    // 1. ScreenCaptureKit & SimMirror Card + QA Isolation Shield
                    HStack(spacing: 14) {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 8) {
                                Image(systemName: "record.circle.fill")
                                    .foregroundStyle(discovery.simMirrorActive ? MarkovPalette.emerald : .secondary)
                                Text("ScreenCaptureKit · SimMirror (127.0.0.1:9999)")
                                    .font(.system(size: 13.5, weight: .bold))
                            }

                            HStack(spacing: 12) {
                                Label(
                                    discovery.screenCaptureGranted
                                        ? L10n.tr(lang, ru: "Захват экрана разрешён", en: "Screen Recording Granted")
                                        : L10n.tr(lang, ru: "Требуется доступ к записи экрана", en: "Screen Recording Permission Needed"),
                                    systemImage: discovery.screenCaptureGranted ? "checkmark.shield.fill" : "lock.trianglebadge.exclamationmark.fill"
                                )
                                .foregroundStyle(discovery.screenCaptureGranted ? MarkovPalette.emerald : MarkovPalette.amber)

                                Label(
                                    L10n.tr(
                                        lang,
                                        ru: "Защита стендов «QA Еда» активна (\(discovery.filteredProtectedCount) скрыто)",
                                        en: "Protected 'QA Food' filter active (\(discovery.filteredProtectedCount) isolated)"
                                    ),
                                    systemImage: "shield.lefthalf.filled"
                                )
                                .foregroundStyle(MarkovPalette.cyan)
                            }
                            .font(.system(size: 11.5))
                        }

                        Spacer()

                        if !discovery.screenCaptureGranted {
                            Button(L10n.tr(lang, ru: "Разрешить", en: "Grant Access")) {
                                discovery.requestScreenCapturePermission()
                            }
                            .buttonStyle(.glass)
                        }

                        Button {
                            if discovery.simMirrorActive {
                                supervisor.stopSimMirror()
                            } else {
                                supervisor.ensureSimMirrorRunning()
                            }
                        } label: {
                            Label(
                                discovery.simMirrorActive
                                    ? L10n.tr(lang, ru: "Зеркало активно", en: "Mirror Active")
                                    : L10n.tr(lang, ru: "Запустить зеркало", en: "Start Mirror"),
                                systemImage: discovery.simMirrorActive ? "video.fill" : "video"
                            )
                            .font(.system(size: 12, weight: .medium))
                        }
                        .buttonStyle(.glass)

                        Button {
                            Task { await discovery.refreshAll() }
                        } label: {
                            Image(systemName: "arrow.clockwise")
                        }
                        .buttonStyle(.glass)
                        .disabled(discovery.isRefreshing)
                    }
                    .padding(16)
                    .glassEffect(
                        .regular,
                        in: RoundedRectangle(cornerRadius: 20, style: .continuous)
                    )

                    // 2. iOS Simulators List
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Label(
                                L10n.tr(
                                    lang,
                                    ru: "Доступные iOS симуляторы (\(discovery.iosSimulators.count))",
                                    en: "Available iOS Simulators (\(discovery.iosSimulators.count))"
                                ),
                                systemImage: "iphone.gen3"
                            )
                            .font(.system(size: 13.5, weight: .bold))

                            Spacer()

                            Text("xcrun simctl list devices available -j")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }

                        if discovery.iosSimulators.isEmpty {
                            Text(
                                L10n.tr(
                                    lang,
                                    ru: "Доступные iOS симуляторы не обнаружены. Убедитесь, что в Xcode установлен iOS Runtime.",
                                    en: "No available iOS Simulators detected. Ensure an iOS Runtime is installed in Xcode."
                                )
                            )
                            .font(.system(size: 12.5))
                            .foregroundStyle(.secondary)
                            .padding(.vertical, 8)
                        } else {
                            LazyVStack(spacing: 8) {
                                ForEach(discovery.iosSimulators) { sim in
                                    HStack(spacing: 12) {
                                        Circle()
                                            .fill(sim.isBooted ? MarkovPalette.emerald : Color.secondary.opacity(0.35))
                                            .frame(width: 9, height: 9)

                                        VStack(alignment: .leading, spacing: 2) {
                                            HStack(spacing: 8) {
                                                Text(sim.name)
                                                    .font(.system(size: 13, weight: .semibold))
                                                Text(sim.runtime)
                                                    .font(.system(size: 11, weight: .medium))
                                                    .foregroundStyle(.secondary)
                                                    .padding(.horizontal, 7)
                                                    .padding(.vertical, 1.5)
                                                    .glassEffect(.regular, in: Capsule())
                                            }
                                            Text(sim.udid)
                                                .font(.system(size: 10.5, design: .monospaced))
                                                .foregroundStyle(.secondary)
                                        }

                                        Spacer()

                                        if sim.isBooted {
                                            Text("Booted")
                                                .font(.system(size: 11, weight: .semibold))
                                                .foregroundStyle(MarkovPalette.emerald)
                                                .padding(.horizontal, 10)
                                                .padding(.vertical, 4)
                                                .glassEffect(.regular.tint(MarkovPalette.emerald.opacity(0.16)), in: Capsule())
                                        } else {
                                            Button(L10n.tr(lang, ru: "Запустить", en: "Boot")) {
                                                Task { await discovery.bootSimulator(sim) }
                                            }
                                            .buttonStyle(.glass)
                                            .controlSize(.small)
                                        }
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 9)
                                    .glassEffect(
                                        .regular,
                                        in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    )
                                }
                            }
                        }
                    }
                    .padding(16)
                    .glassEffect(
                        .regular,
                        in: RoundedRectangle(cornerRadius: 20, style: .continuous)
                    )

                    // 3. Android AVDs List
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Label(
                                L10n.tr(
                                    lang,
                                    ru: "Эмуляторы Android AVD (\(discovery.androidAVDs.count))",
                                    en: "Android AVD Emulators (\(discovery.androidAVDs.count))"
                                ),
                                systemImage: "candybarphone"
                            )
                            .font(.system(size: 13.5, weight: .bold))

                            Spacer()

                            Text("emulator -list-avds")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }

                        if discovery.androidAVDs.isEmpty {
                            Text(
                                L10n.tr(
                                    lang,
                                    ru: "Локальные Android AVD не настроены (~/Library/Android/sdk/emulator).",
                                    en: "No local Android AVDs configured (~/Library/Android/sdk/emulator)."
                                )
                            )
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                        } else {
                            ForEach(discovery.androidAVDs) { avd in
                                HStack {
                                    Image(systemName: "cpu")
                                        .foregroundStyle(MarkovPalette.emerald)
                                    Text(avd.name)
                                        .font(.system(size: 13, weight: .semibold))
                                    Spacer()
                                    if let p = avd.path {
                                        Text(p)
                                            .font(.system(size: 10.5, design: .monospaced))
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                            .truncationMode(.middle)
                                    }
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                        }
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
}
