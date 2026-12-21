import SwiftUI
import AppKit
import CoreGraphics

private enum DevicePlatformSegment: String, CaseIterable, Identifiable {
    case all
    case ios
    case ipados
    case android

    var id: String { rawValue }

    func title(_ lang: AppLanguage) -> String {
        switch (self, lang) {
        case (.all, .ru): return "Все"
        case (.all, .en): return "All"
        case (.ios, _): return "iOS"
        case (.ipados, _): return "iPadOS"
        case (.android, _): return "Android"
        }
    }
}

public struct DevicesTabView: View {
    @Bindable var supervisor: EngineSupervisor
    @State private var searchQuery: String = ""
    @State private var bootedOnly: Bool = false
    @State private var selectedSegment: DevicePlatformSegment = .all
    @State private var pendingStreamDeviceName: String? = nil
    @State private var inspectedDevice: UnifiedDeviceItem? = nil
    @State private var bootingDeviceID: String? = nil

    public init(supervisor: EngineSupervisor) {
        self.supervisor = supervisor
    }

    private var lang: AppLanguage { supervisor.language }
    private var discovery: DeviceDiscovery { supervisor.deviceDiscovery }

    private struct UnifiedDeviceItem: Identifiable {
        let id: String
        let name: String
        let osLabel: String
        let identifierPrefix: String
        let fullIdentifier: String
        let isBooted: Bool
        let isIPad: Bool
        let isAndroid: Bool
        let simulatorRef: SimulatorDevice?
    }

    private var allDevices: [UnifiedDeviceItem] {
        var items: [UnifiedDeviceItem] = discovery.iosSimulators.map { sim in
            let isIPad = sim.name.lowercased().contains("ipad")
            let osText = isIPad
                ? sim.runtime.replacingOccurrences(of: "iOS", with: "iPadOS")
                : sim.runtime
            return UnifiedDeviceItem(
                id: sim.udid,
                name: sim.name,
                osLabel: osText,
                identifierPrefix: "UDID",
                fullIdentifier: sim.udid,
                isBooted: sim.isBooted,
                isIPad: isIPad,
                isAndroid: false,
                simulatorRef: sim
            )
        }

        for avd in discovery.androidAVDs {
            items.append(
                UnifiedDeviceItem(
                    id: "avd_\(avd.name)",
                    name: avd.name.replacingOccurrences(of: "_", with: " "),
                    osLabel: "Android 16",
                    identifierPrefix: "AVD",
                    fullIdentifier: avd.name,
                    isBooted: false,
                    isIPad: false,
                    isAndroid: true,
                    simulatorRef: nil
                )
            )
        }
        return items
    }

    private var filteredDevices: [UnifiedDeviceItem] {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return allDevices.filter { item in
            if bootedOnly && !item.isBooted { return false }
            switch selectedSegment {
            case .all: break
            case .ios:
                if item.isAndroid || item.isIPad { return false }
            case .ipados:
                if !item.isIPad { return false }
            case .android:
                if !item.isAndroid { return false }
            }
            if q.isEmpty { return true }
            return item.name.lowercased().contains(q)
                || item.osLabel.lowercased().contains(q)
                || item.fullIdentifier.lowercased().contains(q)
        }
    }

    public var body: some View {
        let shownList = filteredDevices
        let totalCount = allDevices.count

        ZStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    // 1. Search Box + `Только запущенные` Switch (`4.01`)
                    HStack(spacing: 8) {
                        MarkovTextFieldBox(
                            L10n.tr(lang, ru: "Имя или идентификатор", en: "Name or identifier"),
                            text: $searchQuery,
                            leadingIcon: "magnifyingglass",
                            height: 32
                        ) {
                            if !searchQuery.isEmpty {
                                Button {
                                    searchQuery = ""
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.system(size: 12))
                                        .foregroundStyle(MarkovPalette.sub)
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        Text(L10n.tr(lang, ru: "Только запущенные", en: "Booted only"))
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(MarkovPalette.ink)
                            .padding(.leading, 4)

                        MarkovGlassSwitch(isOn: $bootedOnly)
                    }
                    .frame(height: 34)

                    // 2. Full-Width 4-Segment Bar (`Все` | `iOS` | `iPadOS` | `Android`)
                    MarkovSegmentedBar(
                        options: DevicePlatformSegment.allCases,
                        selection: $selectedSegment,
                        fullWidth: true,
                        label: { $0.title(lang) }
                    )

                    // 3. Active Live Stream Banner (`4.18 Эфир активен`)
                    if let activeStreamName = activeStreamDeviceTitle {
                        HStack(spacing: 12) {
                            Circle()
                                .fill(MarkovPalette.live)
                                .frame(width: 12, height: 12)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(
                                    L10n.tr(
                                        lang,
                                        ru: "В эфире · \(activeStreamName)",
                                        en: "Live stream · \(activeStreamName)"
                                    )
                                )
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(MarkovPalette.green)

                                Text(
                                    L10n.tr(
                                        lang,
                                        ru: "\(supervisor.workspaceName) · 58 кадров/с · задержка 16 мс",
                                        en: "\(supervisor.workspaceName) · 58 fps · 16 ms latency"
                                    )
                                )
                                .font(.system(size: 12))
                                .foregroundStyle(MarkovPalette.sub)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)

                            MarkovCapsuleButton(
                                L10n.tr(lang, ru: "Остановить эфир", en: "Stop stream"),
                                role: .secondary
                            ) {
                                supervisor.stopBroadcastStream()
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .background(
                            MarkovPalette.positive,
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(MarkovPalette.line, lineWidth: 1)
                        )
                    }

                    // 4. Section Header: `Доступные устройства` + `Показано X из Y`
                    MarkovSectionHeader(L10n.tr(lang, ru: "Доступные устройства", en: "Available devices")) {
                        Text(
                            L10n.tr(
                                lang,
                                ru: "Показано \(shownList.count) из \(totalCount)",
                                en: "Showing \(shownList.count) of \(totalCount)"
                            )
                        )
                        .font(.system(size: 12))
                        .foregroundStyle(MarkovPalette.sub)
                    }

                    // 5. Device Pool Card (`px=14`, `py=4`, `h=55pt` rows)
                    MarkovCardSurface(horizontalPadding: 14, verticalPadding: 4) {
                        if shownList.isEmpty {
                            HStack {
                                Text(
                                    L10n.tr(
                                        lang,
                                        ru: "Нет совпадений по выбранному фильтру.",
                                        en: "No devices match the active filter."
                                    )
                                )
                                .font(.system(size: 13))
                                .foregroundStyle(MarkovPalette.sub)

                                Spacer()

                                if !searchQuery.isEmpty || bootedOnly || selectedSegment != .all {
                                    MarkovCapsuleButton(
                                        L10n.tr(lang, ru: "Сбросить фильтр", en: "Reset filter"),
                                        role: .secondary
                                    ) {
                                        searchQuery = ""
                                        bootedOnly = false
                                        selectedSegment = .all
                                    }
                                }
                            }
                            .padding(.vertical, 14)
                        } else {
                            ForEach(Array(shownList.enumerated()), id: \.element.id) { index, item in
                                deviceRow(item)
                                if index < shownList.count - 1 {
                                    MarkovHairlineDivider()
                                }
                            }
                        }
                    }

                    // 6. Protected Stand Isolation Caption (`4.01`)
                    Text(
                        L10n.tr(
                            lang,
                            ru: "\(discovery.filteredProtectedCount) защищённых устройств других команд исключены из доступного пула.",
                            en: "\(discovery.filteredProtectedCount) protected devices belonging to other QA teams are excluded from the pool."
                        )
                    )
                    .font(.system(size: 12))
                    .foregroundStyle(MarkovPalette.sub)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 18)
            }

            // `4.16 Доступ к записи экрана` Modal
            if let targetDev = pendingStreamDeviceName {
                MarkovModalDialog(
                    title: L10n.tr(lang, ru: "Начать эфир устройства?", en: "Start Live Device Stream?"),
                    width: 404,
                    onDismiss: { pendingStreamDeviceName = nil }
                ) {
                    Text(
                        discovery.screenCaptureGranted
                            ? L10n.tr(
                                lang,
                                ru: "Будет передаваться только окно «\(targetDev)» в рабочее пространство «\(supervisor.workspaceName)».",
                                en: "Only the “\(targetDev)” simulator window will be streamed to “\(supervisor.workspaceName)”."
                            )
                            : L10n.tr(
                                lang,
                                ru: "Для прямой трансляции окна «\(targetDev)» требуется системное разрешение macOS на запись экрана.",
                                en: "macOS Screen Recording permission is required to stream the “\(targetDev)” window."
                            )
                    )
                    .font(.system(size: 13))
                    .foregroundStyle(MarkovPalette.sub)
                    .fixedSize(horizontal: false, vertical: true)
                } actionsContent: {
                    MarkovCapsuleButton(L10n.tr(lang, ru: "Отмена", en: "Cancel"), role: .secondary) {
                        pendingStreamDeviceName = nil
                    }
                    MarkovCapsuleButton(
                        discovery.screenCaptureGranted
                            ? L10n.tr(lang, ru: "Начать эфир", en: "Start Stream")
                            : L10n.tr(lang, ru: "Разрешить в macOS…", en: "Allow in macOS…"),
                        role: .primary
                    ) {
                        if !discovery.screenCaptureGranted {
                            discovery.requestScreenCapturePermission()
                        }
                        if discovery.screenCaptureGranted {
                            supervisor.startBroadcastStream(deviceName: targetDev)
                            supervisor.appendLog(
                                source: .mirror,
                                level: .success,
                                message: "Подключено окно \(targetDev) · 58 кадров/с"
                            )
                        }
                        pendingStreamDeviceName = nil
                    }
                }
            }

            // `4.14 Полный идентификатор` Device Details Modal
            if let dev = inspectedDevice {
                MarkovModalDialog(
                    title: dev.name,
                    width: 408,
                    onDismiss: { inspectedDevice = nil }
                ) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(
                            dev.isBooted
                                ? L10n.tr(
                                    lang,
                                    ru: "\(dev.osLabel) · запущен · \(supervisor.workspaceName)",
                                    en: "\(dev.osLabel) · booted · \(supervisor.workspaceName)"
                                )
                                : L10n.tr(
                                    lang,
                                    ru: "\(dev.osLabel) · выключен",
                                    en: "\(dev.osLabel) · shutdown"
                                )
                        )
                        .font(.system(size: 12))
                        .foregroundStyle(MarkovPalette.sub)

                        Text(dev.fullIdentifier)
                            .font(.system(size: 12.5, design: .monospaced))
                            .foregroundStyle(MarkovPalette.ink)
                            .textSelection(.enabled)

                        MarkovCapsuleButton(
                            dev.isAndroid
                                ? L10n.tr(lang, ru: "Копировать AVD", en: "Copy AVD")
                                : L10n.tr(lang, ru: "Копировать UDID", en: "Copy UDID"),
                            role: .secondary
                        ) {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(dev.fullIdentifier, forType: .string)
                            supervisor.flashFeedback(L10n.tr(lang, ru: "ID скопирован", en: "ID copied"))
                        }
                    }
                } actionsContent: {
                    MarkovCapsuleButton(L10n.tr(lang, ru: "Закрыть", en: "Close"), role: .secondary) {
                        inspectedDevice = nil
                    }
                    MarkovCapsuleButton(
                        dev.isBooted
                            ? L10n.tr(lang, ru: "Показать окно", en: "Show window")
                            : L10n.tr(lang, ru: "Запустить", en: "Boot"),
                        role: .primary
                    ) {
                        let selected = dev
                        inspectedDevice = nil
                        if selected.isBooted {
                            if let simAppURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.iphonesimulator") {
                                NSWorkspace.shared.open(simAppURL)
                            }
                        } else if let sim = selected.simulatorRef {
                            bootingDeviceID = selected.id
                            Task {
                                await discovery.bootSimulator(sim)
                                bootingDeviceID = nil
                            }
                        }
                    }
                }
            }
        }
        .onAppear {
            discovery.screenCaptureGranted = CGPreflightScreenCaptureAccess()
        }
    }

    private var activeStreamDeviceTitle: String? {
        if let name = supervisor.activeBroadcastDeviceName {
            return name
        }
        if discovery.simMirrorActive && supervisor.liveMirrorEnabled {
            return discovery.iosSimulators.first(where: \.isBooted)?.name ?? "iPhone 18 Pro"
        }
        return nil
    }

    private func deviceRow(_ item: UnifiedDeviceItem) -> some View {
        let shortID = item.isAndroid
            ? item.fullIdentifier
            : String(item.fullIdentifier.prefix(8)).uppercased()
        let isBooting = (bootingDeviceID == item.id)

        return HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(item.isBooted ? MarkovPalette.positive : MarkovPalette.chip)
                    .frame(width: 32, height: 32)

                Image(systemName: item.isIPad ? "ipad" : "iphone")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(item.isBooted ? MarkovPalette.green : MarkovPalette.sub)
            }

            Button {
                inspectedDevice = item
            } label: {
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(item.name)  ·  \(item.osLabel)")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(MarkovPalette.ink)
                        .lineLimit(1)

                    Text(
                        item.isBooted && supervisor.isPaired
                            ? "\(item.identifierPrefix)  \(shortID)  ·  \(supervisor.workspaceName)"
                            : "\(item.identifierPrefix)  \(shortID)"
                    )
                    .font(.system(size: 12))
                    .foregroundStyle(MarkovPalette.sub)
                    .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            .help(L10n.tr(lang, ru: "Показать полный идентификатор устройства", en: "Show full device identifier"))

            if item.isBooted {
                MarkovStatusPill(L10n.tr(lang, ru: "Запущен", en: "Booted"), tone: .positive)

                if activeStreamDeviceTitle != item.name {
                    MarkovCapsuleButton(
                        L10n.tr(lang, ru: "Эфир…", en: "Stream…"),
                        role: .secondary
                    ) {
                        pendingStreamDeviceName = item.name
                    }
                }

                MarkovCapsuleButton(
                    L10n.tr(lang, ru: "Показать окно", en: "Show window"),
                    role: .primary
                ) {
                    if let simAppURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.iphonesimulator") {
                        NSWorkspace.shared.open(simAppURL)
                    }
                }
            } else {
                MarkovCapsuleButton(
                    isBooting
                        ? L10n.tr(lang, ru: "Запуск…", en: "Booting…")
                        : L10n.tr(lang, ru: "Запустить", en: "Boot"),
                    role: .secondary,
                    minWidth: 88,
                    isDisabled: isBooting
                ) {
                    guard let sim = item.simulatorRef else {
                        Task { await discovery.refreshAll() }
                        return
                    }
                    bootingDeviceID = item.id
                    Task {
                        await discovery.bootSimulator(sim)
                        bootingDeviceID = nil
                    }
                }
            }
        }
        .frame(height: 55)
    }
}
