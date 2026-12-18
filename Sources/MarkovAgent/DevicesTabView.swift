import SwiftUI
import AppKit
import CoreGraphics

private enum DeviceFilterScope: String, CaseIterable, Identifiable {
    case all
    case booted
    case ios
    case android

    var id: String { rawValue }
}

public struct DevicesTabView: View {
    @Bindable var supervisor: EngineSupervisor
    @State private var searchQuery: String = ""
    @State private var filterScope: DeviceFilterScope = .all
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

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
            if filterScope == .booted && !sim.isBooted { return false }
            if normalizedQuery.isEmpty { return true }
            return sim.name.lowercased().contains(normalizedQuery)
                || sim.runtime.lowercased().contains(normalizedQuery)
                || sim.udid.lowercased().contains(normalizedQuery)
        }
    }

    private var filteredAndroidAVDs: [AndroidAVD] {
        guard filterScope == .all || filterScope == .android else { return [] }
        return discovery.androidAVDs.filter { avd in
            if normalizedQuery.isEmpty { return true }
            return avd.name.lowercased().contains(normalizedQuery)
        }
    }

    private func pillTitle(_ scope: DeviceFilterScope) -> String {
        let totalCount = discovery.iosSimulators.count + discovery.androidAVDs.count
        let bootedCount = discovery.iosSimulators.filter(\.isBooted).count
        switch (scope, lang) {
        case (.all, .ru): return "Все (\(totalCount))"
        case (.all, .en): return "All (\(totalCount))"
        case (.booted, .ru): return "Запущенные (\(bootedCount))"
        case (.booted, .en): return "Booted (\(bootedCount))"
        case (.ios, _): return "iOS 27"
        case (.android, _): return "Android"
        }
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                // 1. Top Search & Platform Filter Capsules (1:1 Figma Screen 05)
                searchAndFiltersRow

                // 2. ScreenCaptureKit Status Banner (`r=12`, blue when active, amber when permission needed)
                screenCaptureStatusBanner

                // 3. Grouped Simulators Card (`ДОСТУПНЫЙ ПУЛ СИМУЛЯТОРОВ XCODE 27.3 И ANDROID AVD`)
                simulatorsGroupedSection

                // 4. Protected Stand Isolation Shield Footer (`r=12`)
                protectedStandIsolationFooter
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 18)
        }
        .onAppear {
            discovery.screenCaptureGranted = CGPreflightScreenCaptureAccess()
        }
    }

    // MARK: - 1. Search & Platform Filter Capsules

    private var searchAndFiltersRow: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.tertiary)

                TextField(
                    L10n.tr(lang, ru: "Поиск по имени или UDID…", en: "Search by name or UDID…"),
                    text: $searchQuery
                )
                .textFieldStyle(.plain)
                .font(.system(size: 12))

                if !searchQuery.isEmpty {
                    Button {
                        searchQuery = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity, minHeight: 28, maxHeight: 28)
            .background(
                MarkovPalette.inputFieldFill,
                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(MarkovPalette.inputBorder, lineWidth: 1)
            )

            HStack(spacing: 6) {
                ForEach(DeviceFilterScope.allCases) { scope in
                    let active = (filterScope == scope)
                    Button {
                        withAnimation(.interactiveSpring(response: 0.24, dampingFraction: 0.86)) {
                            filterScope = scope
                        }
                    } label: {
                        Text(pillTitle(scope))
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(active ? MarkovPalette.blueText : .secondary)
                            .padding(.horizontal, 10)
                            .frame(height: 28)
                            .background(
                                active ? MarkovPalette.blueTint : MarkovPalette.badgeNeutralFill,
                                in: Capsule()
                            )
                            .overlay(
                                Capsule().strokeBorder(
                                    active ? MarkovPalette.blueFill : MarkovPalette.cardBorder,
                                    lineWidth: 0.75
                                )
                            )
                    }
                    .buttonStyle(.plain)
                    .fixedSize()
                }
            }
            .fixedSize(horizontal: true, vertical: false)
        }
    }

    // MARK: - 2. ScreenCaptureKit Status Banner (`r=12`)

    private var screenCaptureStatusBanner: some View {
        let granted = discovery.screenCaptureGranted
        return HStack(alignment: .center, spacing: 12) {
            Image(systemName: "video")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(granted ? MarkovPalette.blueText : MarkovPalette.amber)

            VStack(alignment: .leading, spacing: 2) {
                Text(
                    granted
                        ? L10n.tr(lang, ru: "Служба захвата экрана ScreenCaptureKit активна", en: "ScreenCaptureKit Capture Service Active")
                        : L10n.tr(lang, ru: "Разрешите захват экрана ScreenCaptureKit", en: "Grant ScreenCaptureKit Recording Access")
                )
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.primary)

                Text(
                    granted
                        ? L10n.tr(lang, ru: "Захват окон симуляторов (60 кадров/с) разрешён в macOS", en: "Simulator window capture (60 fps) is authorized in macOS")
                        : L10n.tr(lang, ru: "Откройте настройки macOS для прямой трансляции симулятора в облако", en: "Authorize Screen Recording in macOS Settings for live cloud streaming")
                )
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            MarkovCapsuleButton(
                L10n.tr(lang, ru: "Настройки macOS…", en: "macOS Settings…"),
                role: .regular
            ) {
                if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
                    NSWorkspace.shared.open(url)
                } else {
                    discovery.requestScreenCapturePermission()
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(
            granted ? MarkovPalette.blueTint : MarkovPalette.warningTint,
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(
                    granted ? MarkovPalette.blueFill.opacity(0.75) : MarkovPalette.amber.opacity(0.75),
                    lineWidth: 0.75
                )
        )
    }

    // MARK: - 3. Grouped Simulators List (`r=12`)

    private var simulatorsGroupedSection: some View {
        let sims = filteredIOSSimulators
        let avds = filteredAndroidAVDs

        return MarkovGroupedSection(
            overline: L10n.tr(
                lang,
                ru: "ДОСТУПНЫЙ ПУЛ СИМУЛЯТОРОВ XCODE 27.3 И ANDROID AVD",
                en: "AVAILABLE XCODE 27.3 SIMULATORS & ANDROID AVD POOL"
            )
        ) {
            if sims.isEmpty && avds.isEmpty {
                HStack {
                    Text(
                        L10n.tr(
                            lang,
                            ru: "По выбранному фильтру доступные симуляторы не найдены.",
                            en: "No simulators match the active filter."
                        )
                    )
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    Spacer()
                    MarkovCapsuleButton(L10n.tr(lang, ru: "Обновить", en: "Refresh"), role: .regular) {
                        Task { await discovery.refreshAll() }
                    }
                }
                .padding(16)
            } else {
                ForEach(Array(sims.enumerated()), id: \.element.id) { index, sim in
                    let isLast = (index == sims.count - 1) && avds.isEmpty
                    deviceRow(
                        title: "\(sim.name) · \(sim.runtime)",
                        subtitle: sim.isBooted
                            ? L10n.tr(
                                lang,
                                ru: "UDID \(sim.udid.prefix(8)) · Стенд «\(supervisor.workspaceName)»",
                                en: "UDID \(sim.udid.prefix(8)) · “\(supervisor.workspaceName)” stand"
                            )
                            : L10n.tr(
                                lang,
                                ru: "UDID \(sim.udid.prefix(8)) · Чистый профиль для автосценариев",
                                en: "UDID \(sim.udid.prefix(8)) · Clean profile for automated scenarios"
                            ),
                        isBooted: sim.isBooted,
                        isTablet: sim.name.lowercased().contains("ipad"),
                        showDivider: !isLast
                    ) {
                        if sim.isBooted {
                            if let simAppURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.iphonesimulator") {
                                NSWorkspace.shared.open(simAppURL)
                            }
                        } else {
                            Task { await discovery.bootSimulator(sim) }
                        }
                    }
                }

                ForEach(Array(avds.enumerated()), id: \.element.id) { index, avd in
                    deviceRow(
                        title: "\(avd.name) · Android 16 (API 36)",
                        subtitle: "AVD arm64-v8a · Android Emulator (Apple Hypervisor)",
                        isBooted: false,
                        isTablet: false,
                        showDivider: index < avds.count - 1
                    ) {
                        Task { await discovery.refreshAll() }
                    }
                }
            }
        }
    }

    private func deviceRow(
        title: String,
        subtitle: String,
        isBooted: Bool,
        isTablet: Bool,
        showDivider: Bool,
        action: @escaping () -> Void
    ) -> some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(isBooted ? MarkovPalette.successTint : MarkovPalette.badgeNeutralFill)
                        .frame(width: 32, height: 32)

                    Image(systemName: isTablet ? "ipad" : "iphone")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(isBooted ? MarkovPalette.successText : .secondary)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Text(
                    isBooted
                        ? L10n.tr(lang, ru: "Запущен · 60 кадров/с", en: "Booted · 60 fps")
                        : L10n.tr(lang, ru: "Готов", en: "Ready")
                )
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(isBooted ? MarkovPalette.successText : .secondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(
                    isBooted ? MarkovPalette.successTint : MarkovPalette.badgeNeutralFill,
                    in: Capsule()
                )

                MarkovCapsuleButton(
                    isBooted
                        ? L10n.tr(lang, ru: "Показать окно", en: "Show Window")
                        : L10n.tr(lang, ru: "Запустить", en: "Boot"),
                    role: isBooted ? .blueAction : .regular,
                    action: action
                )
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 11)

            if showDivider {
                Rectangle()
                    .fill(MarkovPalette.hairline)
                    .frame(height: 1)
            }
        }
    }

    // MARK: - 4. Protected Stand Isolation Shield Footer

    private var protectedStandIsolationFooter: some View {
        let count = max(discovery.filteredProtectedCount, 0)
        return HStack(alignment: .center, spacing: 10) {
            Image(systemName: "checkmark.shield")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(MarkovPalette.successText)

            Text(
                L10n.tr(
                    lang,
                    ru: "Изоляция стендов активна: \(count) защищённых симуляторов параллельных команд автоматически исключены из пула агента.",
                    en: "Stand isolation active: \(count) protected parallel QA simulators are automatically excluded from the agent pool."
                )
            )
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            reduceTransparency ? Color(nsColor: .controlBackgroundColor) : MarkovPalette.groupedCardFill,
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(MarkovPalette.cardBorder, lineWidth: 0.75)
        )
    }
}
