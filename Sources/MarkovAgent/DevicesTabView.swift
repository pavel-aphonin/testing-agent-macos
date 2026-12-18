import SwiftUI
import CoreGraphics

private enum DeviceFilterScope: String, CaseIterable, Identifiable {
    case all
    case booted
    case ios
    case android

    var id: String { rawValue }

    func title(_ lang: AppLanguage) -> String {
        switch (self, lang) {
        case (.all, .ru): return "Все"
        case (.all, .en): return "All"
        case (.booted, .ru): return "Запущенные"
        case (.booted, .en): return "Booted"
        case (.ios, .ru): return "iOS"
        case (.ios, .en): return "iOS"
        case (.android, .ru): return "Android"
        case (.android, .en): return "Android"
        }
    }
}

public struct DevicesTabView: View {
    @Bindable var supervisor: EngineSupervisor
    @State private var searchQuery: String = ""
    @State private var filterScope: DeviceFilterScope = .all

    public init(supervisor: EngineSupervisor) {
        self.supervisor = supervisor
    }

    private var lang: AppLanguage { supervisor.language }
    private var discovery: DeviceDiscovery { supervisor.deviceDiscovery }

    private var normalizedQuery: String {
        searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private var filteredIOSSimulators: [SimulatorDevice] {
        guard filterScope != .android else { return [] }
        return discovery.iosSimulators.filter { sim in
            if filterScope == .booted && !sim.isBooted {
                return false
            }
            if normalizedQuery.isEmpty {
                return true
            }
            return sim.name.lowercased().contains(normalizedQuery)
                || sim.runtime.lowercased().contains(normalizedQuery)
                || sim.udid.lowercased().contains(normalizedQuery)
        }
    }

    private var filteredAndroidAVDs: [AndroidAVD] {
        guard filterScope == .all || filterScope == .android else { return [] }
        return discovery.androidAVDs.filter { avd in
            if normalizedQuery.isEmpty {
                return true
            }
            return avd.name.lowercased().contains(normalizedQuery)
                || (avd.path?.lowercased().contains(normalizedQuery) ?? false)
        }
    }

    private func filterCount(_ scope: DeviceFilterScope) -> Int {
        switch scope {
        case .all:
            return discovery.iosSimulators.count + discovery.androidAVDs.count
        case .booted:
            return discovery.iosSimulators.filter(\.isBooted).count
        case .ios:
            return discovery.iosSimulators.count
        case .android:
            return discovery.androidAVDs.count
        }
    }

    public var body: some View {
        ScrollView {
            GlassEffectContainer(spacing: 16) {
                VStack(alignment: .leading, spacing: 16) {
                    // 1. ScreenCaptureKit Permission Banner (when not granted)
                    if !discovery.screenCaptureGranted {
                        screenCapturePermissionBanner
                    }

                    // 2. Streaming Status & QA Isolation Header Card
                    streamingAndIsolationCard

                    // 3. Instant Search & Filter Pills Bar
                    searchAndFiltersBar

                    // 4. iOS Simulators Section
                    if filterScope != .android {
                        iosSimulatorsSection
                    }

                    // 5. Android Emulators Section
                    if filterScope == .all || filterScope == .android {
                        androidEmulatorsSection
                    }
                }
                .padding(20)
            }
        }
        .onAppear {
            discovery.screenCaptureGranted = CGPreflightScreenCaptureAccess()
        }
    }

    // MARK: - 1. ScreenCaptureKit Permission Banner

    private var screenCapturePermissionBanner: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(MarkovPalette.amber.opacity(0.16))
                    .frame(width: 40, height: 40)
                Image(systemName: "rectangle.dashed.badge.record")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(MarkovPalette.amber)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(
                    L10n.tr(
                        lang,
                        ru: "Разрешите запись экрана для прямой трансляции симулятора",
                        en: "Grant Screen Recording Access for Live Simulator Streaming"
                    )
                )
                .font(.system(size: 13.5, weight: .bold))

                Text(
                    L10n.tr(
                        lang,
                        ru: "Марков Агент использует системный фреймворк ScreenCaptureKit, чтобы передавать изображение окна iOS Simulator в веб-интерфейс в реальном времени.",
                        en: "Markov Agent uses Apple's ScreenCaptureKit to stream the iOS Simulator window to the web dashboard in real time."
                    )
                )
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 8)

            Button {
                discovery.requestScreenCapturePermission()
            } label: {
                Label(
                    L10n.tr(lang, ru: "Открыть настройки", en: "Open Settings"),
                    systemImage: "gearshape.arrow.triangle.2.circlepath"
                )
                .font(.system(size: 12, weight: .semibold))
                .frame(minHeight: 28)
            }
            .buttonStyle(.glassProminent)
            .tint(MarkovPalette.amber)
            .accessibilityLabel(
                L10n.tr(
                    lang,
                    ru: "Открыть Системные настройки для разрешения записи экрана",
                    en: "Open System Settings to grant Screen Recording permission"
                )
            )
        }
        .padding(16)
        .markovGlassCard(cornerRadius: 16, tint: MarkovPalette.amber.opacity(0.08))
    }

    // MARK: - 2. Streaming & QA Isolation Card

    private var streamingAndIsolationCard: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Image(systemName: discovery.simMirrorActive ? "video.circle.fill" : "video.circle")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(discovery.simMirrorActive ? MarkovPalette.emerald : .secondary)
                    Text(
                        L10n.tr(
                            lang,
                            ru: "Видео-трансляция симуляторов",
                            en: "Live Simulator Video Stream"
                        )
                    )
                    .font(.system(size: 13.5, weight: .bold))
                }

                HStack(spacing: 14) {
                    Label(
                        discovery.screenCaptureGranted
                            ? L10n.tr(lang, ru: "Доступ к захвату экрана предоставлен", en: "Screen Capture Ready")
                            : L10n.tr(lang, ru: "Ожидается разрешение в macOS", en: "Awaiting macOS Permission"),
                        systemImage: discovery.screenCaptureGranted ? "checkmark.shield.fill" : "clock.badge.exclamationmark"
                    )
                    .foregroundStyle(discovery.screenCaptureGranted ? MarkovPalette.emerald : MarkovPalette.amber)

                    Label(
                        L10n.tr(
                            lang,
                            ru: "Изоляция стендов «QA Еда» активна (\(discovery.filteredProtectedCount) защищено)",
                            en: "Protected 'QA Food' stand isolation active (\(discovery.filteredProtectedCount) protected)"
                        ),
                        systemImage: "shield.lefthalf.filled"
                    )
                    .foregroundStyle(MarkovPalette.blue)
                }
                .font(.system(size: 11.5))
            }

            Spacer()

            Button {
                if discovery.simMirrorActive {
                    supervisor.stopSimMirror()
                } else {
                    supervisor.liveMirrorEnabled = true
                    supervisor.ensureSimMirrorRunning()
                }
            } label: {
                Label(
                    discovery.simMirrorActive
                        ? L10n.tr(lang, ru: "Трансляция активна", en: "Stream Active")
                        : L10n.tr(lang, ru: "Проверить трансляцию", en: "Start Stream"),
                    systemImage: discovery.simMirrorActive ? "video.fill" : "video"
                )
                .font(.system(size: 12, weight: .medium))
                .frame(minHeight: 28)
            }
            .buttonStyle(.glass)
            .accessibilityLabel(
                discovery.simMirrorActive
                    ? L10n.tr(lang, ru: "Остановить трансляцию экрана симулятора", en: "Stop simulator video stream")
                    : L10n.tr(lang, ru: "Запустить трансляцию экрана симулятора", en: "Start simulator video stream")
            )

            Button {
                Task { await discovery.refreshAll() }
            } label: {
                Image(systemName: "arrow.clockwise")
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.glass)
            .disabled(discovery.isRefreshing)
            .help(L10n.tr(lang, ru: "Обновить список симуляторов", en: "Refresh simulators list"))
            .accessibilityLabel(L10n.tr(lang, ru: "Обновить список симуляторов", en: "Refresh simulators list"))
        }
        .padding(16)
        .markovGlassCard(cornerRadius: 16)
    }

    // MARK: - 3. Search & Filter Pills

    private var searchAndFiltersBar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(.secondary)

                TextField(
                    L10n.tr(lang, ru: "Поиск среди симуляторов…", en: "Search simulators…"),
                    text: $searchQuery
                )
                .textFieldStyle(.plain)
                .font(.system(size: 12.5))

                if !searchQuery.isEmpty {
                    Button {
                        searchQuery = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L10n.tr(lang, ru: "Очистить поиск", en: "Clear search"))
                }
            }
            .padding(.horizontal, 10)
            .frame(minHeight: 30)
            .background {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color(nsColor: .textBackgroundColor))
                    .overlay {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(Color(nsColor: .separatorColor), lineWidth: 1)
                    }
            }
            .frame(maxWidth: 280)

            HStack(spacing: 6) {
                ForEach(DeviceFilterScope.allCases) { scope in
                    let active = filterScope == scope
                    let count = filterCount(scope)
                    Button {
                        withAnimation(.interactiveSpring(response: 0.24, dampingFraction: 0.86)) {
                            filterScope = scope
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Text(scope.title(lang))
                                .font(.system(size: 11.5, weight: active ? .semibold : .medium))
                            Text("\(count)")
                                .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                                .foregroundStyle(active ? MarkovPalette.blue : .secondary)
                        }
                        .padding(.horizontal, 11)
                        .frame(minHeight: 28)
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .markovGlassCapsule(
                        tint: active ? MarkovPalette.blue.opacity(0.18) : nil,
                        interactive: true
                    )
                    .focusable()
                    .focusEffect(cornerRadius: 14)
                    .accessibilityLabel("\(scope.title(lang)), \(count)")
                    .accessibilityAddTraits(active ? .isSelected : [])
                }
            }

            Spacer()
        }
    }

    // MARK: - 4. iOS Simulators List

    private var iosSimulatorsSection: some View {
        let sims = filteredIOSSimulators
        let bootedCount = discovery.iosSimulators.filter(\.isBooted).count

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(
                    L10n.tr(
                        lang,
                        ru: "Симуляторы iOS (\(sims.count))",
                        en: "iOS Simulators (\(sims.count))"
                    ),
                    systemImage: "iphone.gen3"
                )
                .font(.system(size: 13.5, weight: .bold))

                Spacer()

                if bootedCount > 0 {
                    Text(
                        L10n.tr(
                            lang,
                            ru: "Запущено: \(bootedCount)",
                            en: "Booted: \(bootedCount)"
                        )
                    )
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(MarkovPalette.emerald)
                }
            }

            if sims.isEmpty {
                Text(
                    normalizedQuery.isEmpty && filterScope != .booted
                        ? L10n.tr(
                            lang,
                            ru: "Доступные симуляторы iOS не обнаружены. Проверьте установленные среды iOS в Xcode.",
                            en: "No available iOS Simulators found. Verify installed iOS Runtimes in Xcode."
                        )
                        : L10n.tr(
                            lang,
                            ru: "По выбранному фильтру симуляторы не найдены.",
                            en: "No simulators match the active search or filter."
                        )
                )
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)
                .padding(.vertical, 8)
            } else {
                LazyVStack(spacing: 8) {
                    ForEach(sims) { sim in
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
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 2)
                                        .markovGlassCapsule()
                                }
                                Text(sim.udid)
                                    .font(.system(size: 10.5, design: .monospaced))
                                    .foregroundStyle(.secondary)
                            }

                            Spacer()

                            if sim.isBooted {
                                Label(
                                    L10n.tr(lang, ru: "Запущен", en: "Booted"),
                                    systemImage: "checkmark.circle.fill"
                                )
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(MarkovPalette.emerald)
                                .padding(.horizontal, 10)
                                .frame(minHeight: 28)
                                .markovGlassCapsule(tint: MarkovPalette.emerald.opacity(0.14))
                            } else {
                                Button {
                                    Task { await discovery.bootSimulator(sim) }
                                } label: {
                                    Label(
                                        L10n.tr(lang, ru: "Запустить", en: "Boot"),
                                        systemImage: "play.fill"
                                    )
                                    .font(.system(size: 11.5, weight: .medium))
                                    .padding(.horizontal, 8)
                                    .frame(minHeight: 28)
                                }
                                .buttonStyle(.glass)
                                .accessibilityLabel(
                                    L10n.tr(
                                        lang,
                                        ru: "Запустить симулятор \(sim.name), \(sim.runtime)",
                                        en: "Boot simulator \(sim.name), \(sim.runtime)"
                                    )
                                )
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .markovGlassCard(cornerRadius: 12)
                    }
                }
            }
        }
        .padding(16)
        .markovGlassCard(cornerRadius: 16)
    }

    // MARK: - 5. Android Emulators List

    private var androidEmulatorsSection: some View {
        let avds = filteredAndroidAVDs

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(
                    L10n.tr(
                        lang,
                        ru: "Эмуляторы Android (\(avds.count))",
                        en: "Android Emulators (\(avds.count))"
                    ),
                    systemImage: "candybarphone"
                )
                .font(.system(size: 13.5, weight: .bold))

                Spacer()

                Text("Android Studio AVD")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            }

            if avds.isEmpty {
                Text(
                    L10n.tr(
                        lang,
                        ru: "Локальные эмуляторы Android не настроены. При необходимости создайте устройство в Android Studio Device Manager.",
                        en: "No local Android emulators configured. Create a virtual device in Android Studio Device Manager if needed."
                    )
                )
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .padding(.vertical, 4)
            } else {
                ForEach(avds) { avd in
                    HStack(spacing: 10) {
                        Image(systemName: "candybarphone")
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
                    .frame(minHeight: 36)
                    .markovGlassCard(cornerRadius: 12)
                }
            }
        }
        .padding(16)
        .markovGlassCard(cornerRadius: 16)
    }
}
