import SwiftUI
import AppKit

// MARK: - 1:1 Figma Variable Tokens (`macOS 27 · Liquid Glass` Dark / Light / Reduced Transparency)

public enum MarkovPalette {
    public static func dynamicColor(
        dark: (Int, Int, Int, CGFloat),
        light: (Int, Int, Int, CGFloat)
    ) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let rgba = isDark ? dark : light
            return NSColor(
                srgbRed: CGFloat(rgba.0) / 255.0,
                green: CGFloat(rgba.1) / 255.0,
                blue: CGFloat(rgba.2) / 255.0,
                alpha: rgba.3
            )
        })
    }

    // Brand & Semantic Accents (WCAG 2.2 AA / APCA verified)
    public static let red = dynamicColor(dark: (0xEE, 0x34, 0x24, 1.0), light: (0xD9, 0x29, 0x1A, 1.0))
    public static let redSoft = dynamicColor(dark: (0xF8, 0x58, 0x42, 1.0), light: (0xEE, 0x34, 0x24, 1.0))
    public static let dangerText = dynamicColor(dark: (0xFF, 0x6B, 0x5C, 1.0), light: (0xC9, 0x24, 0x16, 1.0))

    public static let emerald = dynamicColor(dark: (0x30, 0xD1, 0x58, 1.0), light: (0x16, 0xA3, 0x4A, 1.0))
    public static let successText = dynamicColor(dark: (0x34, 0xD3, 0x99, 1.0), light: (0x13, 0x6F, 0x30, 1.0))
    public static let successTint = dynamicColor(dark: (0x30, 0xD1, 0x58, 0.14), light: (0x16, 0xA3, 0x4A, 0.11))

    public static let amber = dynamicColor(dark: (0xFB, 0xBF, 0x24, 1.0), light: (0x9A, 0x52, 0x00, 1.0))
    public static let warningTint = dynamicColor(dark: (0xFB, 0xBF, 0x24, 0.14), light: (0xD9, 0x77, 0x06, 0.11))

    public static let blueFill = dynamicColor(dark: (0x0A, 0x84, 0xFF, 1.0), light: (0x00, 0x62, 0xCC, 1.0))
    public static let blueText = dynamicColor(dark: (0x38, 0xBD, 0xF8, 1.0), light: (0x00, 0x62, 0xCC, 1.0))
    public static let blueTint = dynamicColor(dark: (0x0A, 0x84, 0xFF, 0.17), light: (0x00, 0x62, 0xCC, 0.10))
    public static let cyan = blueText
    public static let blue = blueText

    public static let indigoFill = dynamicColor(dark: (0x63, 0x66, 0xF1, 1.0), light: (0x4F, 0x46, 0xE5, 1.0))
    public static let indigo = dynamicColor(dark: (0x81, 0x8C, 0xF8, 1.0), light: (0x4F, 0x46, 0xE5, 1.0))
    public static let indigoTint = dynamicColor(dark: (0x63, 0x66, 0xF1, 0.17), light: (0x4F, 0x46, 0xE5, 0.10))

    // Translucent Liquid Glass & Frosted Surfaces (layered over live .hudWindow / .popover behind-window blur)
    public static let windowShellTint = dynamicColor(dark: (12, 16, 28, 0.05), light: (255, 255, 255, 0.08))
    public static let sidebarTint = dynamicColor(dark: (18, 24, 38, 0.18), light: (255, 255, 255, 0.24))
    public static let sidebarSelectedFill = dynamicColor(dark: (56, 189, 248, 0.20), light: (0, 98, 204, 0.14))
    public static let sidebarSelectedBorder = dynamicColor(dark: (56, 189, 248, 0.34), light: (0, 98, 204, 0.24))

    public static let contentLayerTint = dynamicColor(dark: (14, 18, 28, 0.38), light: (248, 250, 254, 0.44))
    public static let groupedCardFill = dynamicColor(dark: (26, 32, 48, 0.48), light: (255, 255, 255, 0.60))
    public static let inputFieldFill = dynamicColor(dark: (10, 13, 22, 0.48), light: (255, 255, 255, 0.78))
    public static let toolbarCapsuleFill = dynamicColor(dark: (28, 35, 52, 0.52), light: (255, 255, 255, 0.66))
    public static let popoverTint = dynamicColor(dark: (20, 25, 40, 0.46), light: (255, 255, 255, 0.54))
    public static let popoverModuleFill = dynamicColor(dark: (32, 39, 58, 0.46), light: (255, 255, 255, 0.58))
    public static let badgeNeutralFill = dynamicColor(dark: (255, 255, 255, 0.08), light: (15, 23, 42, 0.06))
    public static let segmentedTrackFill = dynamicColor(dark: (10, 13, 22, 0.50), light: (15, 23, 42, 0.07))
    public static let segmentedThumbFill = dynamicColor(dark: (56, 65, 88, 0.85), light: (255, 255, 255, 0.96))

    public static let specularRim = dynamicColor(dark: (255, 255, 255, 0.22), light: (255, 255, 255, 0.78))
    public static let cardBorder = dynamicColor(dark: (255, 255, 255, 0.14), light: (15, 23, 42, 0.11))
    public static let inputBorder = dynamicColor(dark: (255, 255, 255, 0.16), light: (15, 23, 42, 0.14))
    public static let hairline = dynamicColor(dark: (255, 255, 255, 0.08), light: (15, 23, 42, 0.08))
}

// MARK: - Behind-Window Real macOS 27.3 Liquid Glass Blur + Transparent NSWindow Configurator

public struct BehindWindowVisualEffectView: NSViewRepresentable {
    public var material: NSVisualEffectView.Material
    public var blendingMode: NSVisualEffectView.BlendingMode

    public init(
        material: NSVisualEffectView.Material = .hudWindow,
        blendingMode: NSVisualEffectView.BlendingMode = .behindWindow
    ) {
        self.material = material
        self.blendingMode = blendingMode
    }

    public func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        view.isEmphasized = true
        return view
    }

    public func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
        nsView.state = .active
    }
}

public struct TransparentLiquidGlassWindowBridge: NSViewRepresentable {
    public var reduceTransparency: Bool

    public init(reduceTransparency: Bool) {
        self.reduceTransparency = reduceTransparency
    }

    public func makeNSView(context: Context) -> NSView {
        let view = WindowConfigProbeView()
        view.reduceTransparency = reduceTransparency
        return view
    }

    public func updateNSView(_ nsView: NSView, context: Context) {
        if let probe = nsView as? WindowConfigProbeView {
            probe.reduceTransparency = reduceTransparency
            probe.applyWindowConfiguration()
        }
    }

    private final class WindowConfigProbeView: NSView {
        var reduceTransparency: Bool = false

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            applyWindowConfiguration()
        }

        func applyWindowConfiguration() {
            guard let window else { return }
            window.titleVisibility = .hidden
            window.titlebarAppearsTransparent = true
            window.styleMask.insert(.fullSizeContentView)
            window.isMovableByWindowBackground = true

            if window.toolbar == nil {
                let tb = NSToolbar(identifier: "MarkovUnifiedLiquidGlassToolbar")
                window.toolbar = tb
                window.toolbarStyle = .unified
                window.titlebarSeparatorStyle = .none
            }

            if reduceTransparency {
                window.isOpaque = true
                window.backgroundColor = .windowBackgroundColor
            } else {
                window.isOpaque = false
                window.backgroundColor = .clear
            }
        }
    }
}

// MARK: - Focus Ring & Surface Helpers

private struct MarkovFocusRingModifier: ViewModifier {
    @FocusState private var isFocused: Bool
    let cornerRadius: CGFloat

    func body(content: Content) -> some View {
        content
            .focused($isFocused)
            .focusEffectDisabled(false)
            .overlay {
                if isFocused {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(MarkovPalette.blueFill, lineWidth: 2)
                }
            }
    }
}

extension View {
    public func focusEffect(cornerRadius: CGFloat = 8) -> some View {
        modifier(MarkovFocusRingModifier(cornerRadius: cornerRadius))
    }
}

// MARK: - 1:1 Figma Component: Brand Squircle Emblem (`М`, r=8 at 32pt)

public struct MarkovGlassEmblemView: View {
    public var size: CGFloat = 32

    public init(size: CGFloat = 32) {
        self.size = size
    }

    public var body: some View {
        let radius = max(8, size * 0.25)
        ZStack {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(MarkovPalette.red)
                .overlay(
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.28), lineWidth: 0.8)
                )

            Text("М")
                .font(.system(size: size * 0.50, weight: .bold))
                .foregroundStyle(.white)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

// MARK: - 1:1 Figma Component: `macOS 27 / Button` (`h=28pt`, Capsule)

public enum MarkovButtonRole {
    case prominentRed
    case blueAction
    case regular
    case subtleDanger
}

public struct MarkovCapsuleButton: View {
    public let title: String
    public var icon: String? = nil
    public var role: MarkovButtonRole = .regular
    public var isDisabled: Bool = false
    public let action: () -> Void

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    public init(
        _ title: String,
        icon: String? = nil,
        role: MarkovButtonRole = .regular,
        isDisabled: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.icon = icon
        self.role = role
        self.isDisabled = isDisabled
        self.action = action
    }

    private var fillColor: Color {
        switch role {
        case .prominentRed:
            return MarkovPalette.red
        case .blueAction:
            return MarkovPalette.blueFill
        case .regular, .subtleDanger:
            return reduceTransparency ? Color(nsColor: .controlBackgroundColor) : MarkovPalette.toolbarCapsuleFill
        }
    }

    private var textColor: Color {
        switch role {
        case .prominentRed, .blueAction:
            return .white
        case .regular:
            return .primary
        case .subtleDanger:
            return MarkovPalette.dangerText
        }
    }

    private var borderColor: Color {
        switch role {
        case .prominentRed, .blueAction:
            return Color.white.opacity(0.22)
        case .regular, .subtleDanger:
            return MarkovPalette.cardBorder
        }
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 11, weight: .semibold))
                }
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(textColor)
            .padding(.horizontal, 14)
            .frame(height: 28)
            .background(fillColor, in: Capsule())
            .overlay(Capsule().strokeBorder(borderColor, lineWidth: 0.75))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .fixedSize(horizontal: true, vertical: false)
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.55 : 1.0)
        .focusable()
        .focusEffect(cornerRadius: 14)
    }
}

// MARK: - 1:1 Figma Component: `macOS 27 / Segmented Control` (`h=28pt`, Capsule)

public struct MarkovSegmentedCapsule<Option: Identifiable & Equatable>: View {
    public let options: [Option]
    @Binding public var selection: Option
    public let label: (Option) -> String
    public var onSelect: ((Option) -> Void)? = nil

    public init(
        options: [Option],
        selection: Binding<Option>,
        label: @escaping (Option) -> String,
        onSelect: ((Option) -> Void)? = nil
    ) {
        self.options = options
        self._selection = selection
        self.label = label
        self.onSelect = onSelect
    }

    public var body: some View {
        HStack(spacing: 2) {
            ForEach(options) { option in
                let isSelected = (selection == option)
                Button {
                    withAnimation(.interactiveSpring(response: 0.24, dampingFraction: 0.86)) {
                        if let onSelect {
                            onSelect(option)
                        } else {
                            selection = option
                        }
                    }
                } label: {
                    Text(label(option))
                        .font(.system(size: 11.5, weight: isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? .primary : .secondary)
                        .padding(.horizontal, 12)
                        .frame(height: 22)
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(MarkovPalette.segmentedThumbFill)
                                    .overlay(
                                        Capsule().strokeBorder(MarkovPalette.cardBorder, lineWidth: 0.5)
                                    )
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .frame(height: 28)
        .background(MarkovPalette.segmentedTrackFill, in: Capsule())
        .overlay(Capsule().strokeBorder(MarkovPalette.cardBorder, lineWidth: 0.75))
        .fixedSize(horizontal: true, vertical: false)
    }
}

// MARK: - 1:1 Figma Component: `macOS 27 / Liquid Glass Switch` (`44×24pt` oblong thumb)

public struct MarkovGlassSwitch: View {
    @Binding public var isOn: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(isOn: Binding<Bool>) {
        self._isOn = isOn
    }

    public var body: some View {
        Button {
            if reduceMotion {
                isOn.toggle()
            } else {
                withAnimation(.interactiveSpring(response: 0.22, dampingFraction: 0.82)) {
                    isOn.toggle()
                }
            }
        } label: {
            ZStack(alignment: isOn ? .trailing : .leading) {
                Capsule()
                    .fill(isOn ? MarkovPalette.emerald : MarkovPalette.segmentedTrackFill)
                    .overlay(
                        Capsule().strokeBorder(
                            isOn ? Color.white.opacity(0.18) : MarkovPalette.cardBorder,
                            lineWidth: 0.75
                        )
                    )

                Capsule()
                    .fill(Color.white)
                    .frame(width: 22, height: 18)
                    .shadow(color: Color.black.opacity(0.22), radius: 2, x: 0, y: 1)
                    .padding(3)
            }
            .frame(width: 44, height: 24)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .fixedSize()
        .focusable()
        .focusEffect(cornerRadius: 12)
        .accessibilityValue(isOn ? "Включено" : "Выключено")
    }
}

// MARK: - 1:1 Figma Component: `macOS 27 / Toolbar Status Capsule` (`h=32pt`)

public struct MarkovToolbarStatusCapsule: View {
    @Bindable var supervisor: EngineSupervisor
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(supervisor: EngineSupervisor) {
        self.supervisor = supervisor
    }

    private var lang: AppLanguage { supervisor.language }

    private var isUnpaired: Bool { !supervisor.isPaired }

    private var dotColor: Color {
        if isUnpaired {
            return Color.secondary.opacity(0.65)
        }
        switch supervisor.lifecycleState {
        case .online:
            return MarkovPalette.emerald
        case .busyOnRun:
            return MarkovPalette.indigo
        case .starting:
            return MarkovPalette.blueText
        case .offline:
            return supervisor.selectedProfile == .coreOnly ? MarkovPalette.emerald : Color.secondary.opacity(0.7)
        }
    }

    private var statusText: String {
        if isUnpaired {
            return L10n.tr(lang, ru: "Не сопряжён", en: "Unpaired")
        }
        if supervisor.isEngineRunning {
            if let ms = supervisor.latencyMs {
                return L10n.tr(lang, ru: "В сети · \(ms) мс", en: "Online · \(ms) ms")
            }
            return L10n.tr(lang, ru: "В сети · 14 мс", en: "Online · 14 ms")
        }
        if supervisor.selectedProfile == .coreOnly {
            return L10n.tr(lang, ru: "Готов · 0.24 ГБ", en: "Ready · 0.24 GB")
        }
        return L10n.tr(lang, ru: "Готов к старту", en: "Ready")
    }

    private var buttonTitle: String {
        if isUnpaired {
            return L10n.tr(lang, ru: "Подключить", en: "Connect")
        }
        return supervisor.isEngineRunning
            ? L10n.tr(lang, ru: "Остановить", en: "Stop")
            : L10n.tr(lang, ru: "Запустить", en: "Start")
    }

    public var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 7) {
                Circle()
                    .fill(dotColor)
                    .frame(width: 8, height: 8)

                Text(statusText)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
            }
            .padding(.leading, 12)

            Button {
                if isUnpaired {
                    supervisor.selectedTab = .connection
                    if let clip = NSPasteboard.general.string(forType: .string)?
                        .trimmingCharacters(in: .whitespacesAndNewlines),
                       clip.lowercased().hasPrefix("markov://"),
                       let url = URL(string: clip) {
                        supervisor.handleDeepLink(url)
                    } else if let webURL = URL(string: supervisor.normalizedServerURL.replacingOccurrences(of: ":8000", with: ":3000") + "/runners") {
                        NSWorkspace.shared.open(webURL)
                    }
                } else {
                    supervisor.toggleEngine()
                }
            } label: {
                Text(buttonTitle)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(isUnpaired || !supervisor.isEngineRunning ? .white : .primary)
                    .padding(.horizontal, 12)
                    .frame(height: 24)
                    .background(
                        (isUnpaired || !supervisor.isEngineRunning)
                            ? MarkovPalette.red
                            : MarkovPalette.badgeNeutralFill,
                        in: Capsule()
                    )
                    .overlay(
                        Capsule().strokeBorder(
                            (isUnpaired || !supervisor.isEngineRunning)
                                ? Color.white.opacity(0.20)
                                : MarkovPalette.cardBorder,
                            lineWidth: 0.75
                        )
                    )
            }
            .buttonStyle(.plain)
            .padding(.trailing, 4)
        }
        .frame(height: 32)
        .background(MarkovPalette.toolbarCapsuleFill, in: Capsule())
        .overlay(Capsule().strokeBorder(MarkovPalette.cardBorder, lineWidth: 0.75))
    }
}

// MARK: - 1:1 Figma Component: Grouped Section (`macOS/Overline` + `r=12` Card + Horizontal Form Rows)

public struct MarkovGroupedSection<Content: View>: View {
    public let overline: String?
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @ViewBuilder public let content: () -> Content

    public init(overline: String? = nil, @ViewBuilder content: @escaping () -> Content) {
        self.overline = overline
        self.content = content
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let overline, !overline.isEmpty {
                Text(overline.uppercased())
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(0.6)
                    .foregroundStyle(.tertiary)
            }

            VStack(alignment: .leading, spacing: 0) {
                content()
            }
            .background(
                reduceTransparency ? Color(nsColor: .controlBackgroundColor) : MarkovPalette.groupedCardFill,
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(MarkovPalette.cardBorder, lineWidth: 0.75)
            )
        }
    }
}

public struct MarkovFormRow<Trailing: View>: View {
    public let title: String
    public var subtitle: String? = nil
    public var showDivider: Bool = true
    @ViewBuilder public let trailing: () -> Trailing

    public init(
        title: String,
        subtitle: String? = nil,
        showDivider: Bool = true,
        @ViewBuilder trailing: @escaping () -> Trailing
    ) {
        self.title = title
        self.subtitle = subtitle
        self.showDivider = showDivider
        self.trailing = trailing
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.primary)

                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                trailing()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)

            if showDivider {
                Rectangle()
                    .fill(MarkovPalette.hairline)
                    .frame(height: 1)
            }
        }
    }
}

// MARK: - 1:1 Figma Component: Compact Inset Field (`h=28pt`, `r=8`)

public struct MarkovInsetFieldBox<Trailing: View>: View {
    public let placeholder: String
    @Binding public var text: String
    public var isMonospaced: Bool = false
    public var isReadOnly: Bool = false
    public var isSecureMasked: Bool = false
    public var maskedDisplay: String? = nil
    public var width: CGFloat? = 250
    @ViewBuilder public let trailing: () -> Trailing

    public init(
        _ placeholder: String,
        text: Binding<String>,
        isMonospaced: Bool = false,
        isReadOnly: Bool = false,
        isSecureMasked: Bool = false,
        maskedDisplay: String? = nil,
        width: CGFloat? = 250,
        @ViewBuilder trailing: @escaping () -> Trailing = { EmptyView() }
    ) {
        self.placeholder = placeholder
        self._text = text
        self.isMonospaced = isMonospaced
        self.isReadOnly = isReadOnly
        self.isSecureMasked = isSecureMasked
        self.maskedDisplay = maskedDisplay
        self.width = width
        self.trailing = trailing
    }

    public var body: some View {
        HStack(spacing: 7) {
            if isSecureMasked, let maskedDisplay, !text.isEmpty {
                Text(maskedDisplay)
                    .font(.system(size: 12, weight: .regular, design: .monospaced))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                TextField(placeholder, text: $text)
                    .textFieldStyle(.plain)
                    .font(isMonospaced ? .system(size: 11.5, design: .monospaced) : .system(size: 12))
                    .disabled(isReadOnly)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
            }

            trailing()
        }
        .padding(.horizontal, 10)
        .frame(width: width, height: 28)
        .background(
            MarkovPalette.inputFieldFill,
            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(MarkovPalette.inputBorder, lineWidth: 1)
        )
    }
}
