import SwiftUI
import AppKit

// MARK: - Accessibility Preview Environment Keys (`7.01–7.07 Параметры`)

private struct MarkovEffectiveReduceTransparencyKey: EnvironmentKey {
    static let defaultValue: Bool = false
}

private struct MarkovEffectiveIncreaseContrastKey: EnvironmentKey {
    static let defaultValue: Bool = false
}

private struct MarkovEffectiveReduceMotionKey: EnvironmentKey {
    static let defaultValue: Bool = false
}

private struct MarkovEffectiveShowBordersKey: EnvironmentKey {
    static let defaultValue: Bool = false
}

extension EnvironmentValues {
    public var markovReduceTransparency: Bool {
        get { self[MarkovEffectiveReduceTransparencyKey.self] }
        set { self[MarkovEffectiveReduceTransparencyKey.self] = newValue }
    }

    public var markovIncreaseContrast: Bool {
        get { self[MarkovEffectiveIncreaseContrastKey.self] }
        set { self[MarkovEffectiveIncreaseContrastKey.self] = newValue }
    }

    public var markovReduceMotion: Bool {
        get { self[MarkovEffectiveReduceMotionKey.self] }
        set { self[MarkovEffectiveReduceMotionKey.self] = newValue }
    }

    public var markovShowBorders: Bool {
        get { self[MarkovEffectiveShowBordersKey.self] }
        set { self[MarkovEffectiveShowBordersKey.self] = newValue }
    }
}

// MARK: - 1:1 Figma Variable Tokens (`03 · macOS 27.3 Native App (Liquid Glass)`)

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

    // Core Typography Tokens (`mac/ink`, `mac/sub`, `mac/muted`)
    public static let ink = dynamicColor(dark: (0xF8, 0xFA, 0xFF, 1.0), light: (0x10, 0x19, 0x2B, 1.0))
    public static let sub = dynamicColor(dark: (0xD2, 0xDC, 0xED, 1.0), light: (0x35, 0x47, 0x62, 1.0))
    public static let muted = dynamicColor(dark: (0xB8, 0xC7, 0xE0, 1.0), light: (0x44, 0x54, 0x70, 1.0))

    // Brand Mark (`macos/accent/brand-fill`)
    public static let brandFill = dynamicColor(dark: (0xC9, 0x25, 0x17, 1.0), light: (0xC4, 0x22, 0x14, 1.0))
    public static let red = brandFill

    // Primary Blue Action & Active Selection (`mac/accent`, `mac/blue`, `mac/active`, `mac/focus`)
    public static let accent = dynamicColor(dark: (0x09, 0x61, 0xC6, 1.0), light: (0x00, 0x5C, 0xBC, 1.0))
    public static let accentHover = dynamicColor(dark: (0x14, 0x6F, 0xD6, 1.0), light: (0x00, 0x4E, 0xA3, 1.0))
    public static let accentDown = dynamicColor(dark: (0x06, 0x50, 0xA8, 1.0), light: (0x00, 0x3E, 0x84, 1.0))
    public static let focusRing = dynamicColor(dark: (0x3B, 0x9B, 0xFF, 1.0), light: (0x00, 0x75, 0xED, 1.0))

    public static let blue = dynamicColor(dark: (0x92, 0xCD, 0xFF, 1.0), light: (0x00, 0x49, 0x98, 1.0))
    public static let blueFill = accent
    public static let blueText = blue
    public static let active = dynamicColor(dark: (0x47, 0xA7, 0xFE, 0.19), light: (0x00, 0x69, 0xEB, 0.13))
    public static let activeSolid = dynamicColor(dark: (0x1B, 0x35, 0x58, 1.0), light: (0xCD, 0xE5, 0xFF, 1.0))
    public static let blueTint = active

    // Positive / Live (`mac/live`, `mac/green`, `mac/positive`)
    public static let live = dynamicColor(dark: (0x25, 0xD6, 0x64, 1.0), light: (0x12, 0x81, 0x44, 1.0))
    public static let green = dynamicColor(dark: (0x75, 0xF2, 0xA5, 1.0), light: (0x07, 0x55, 0x2D, 1.0))
    public static let positive = dynamicColor(dark: (0x23, 0xCE, 0x76, 0.13), light: (0x15, 0x98, 0x4A, 0.085))
    public static let emerald = live
    public static let successText = green
    public static let successTint = positive

    // Warning (`mac/gold`, `mac/warning`)
    public static let gold = dynamicColor(dark: (0xFF, 0xD3, 0x87, 1.0), light: (0x78, 0x40, 0x00, 1.0))
    public static let warning = dynamicColor(dark: (0xF5, 0x9E, 0x0B, 0.18), light: (0xE8, 0x8A, 0x00, 0.105))
    public static let amber = gold
    public static let warningTint = warning

    // Danger / Destructive (`mac/danger`, `mac/negative`, `mac/red`)
    public static let danger = dynamicColor(dark: (0xFF, 0xA6, 0xAF, 1.0), light: (0x91, 0x15, 0x2B, 1.0))
    public static let negative = dynamicColor(dark: (0xFF, 0x64, 0x73, 0.13), light: (0xBC, 0x1F, 0x36, 0.08))
    public static let negativeHover = dynamicColor(dark: (0xFF, 0x64, 0x73, 0.21), light: (0xFF, 0xEB, 0xEB, 1.0))
    public static let negativePress = dynamicColor(dark: (0xFF, 0x64, 0x73, 0.28), light: (0xFF, 0xDB, 0xDA, 1.0))
    public static let deleteSolid = dynamicColor(dark: (0xBF, 0x23, 0x39, 1.0), light: (0xBF, 0x23, 0x39, 1.0))
    public static let dangerText = danger

    // Models / Run Violet & Indigo (`mac/indigo`, `mac/purple`, `mac/violet`, `mac/sys`, `mac/track`)
    public static let indigo = dynamicColor(dark: (0xC3, 0xBF, 0xFF, 1.0), light: (0x37, 0x30, 0x97, 1.0))
    public static let purple = dynamicColor(dark: (0x94, 0x85, 0xFF, 0.15), light: (0x59, 0x54, 0xEA, 0.09))
    public static let violet = dynamicColor(dark: (0x94, 0x87, 0xFF, 1.0), light: (0x52, 0x4D, 0xD2, 1.0))
    public static let sysMem = dynamicColor(dark: (0x92, 0xA4, 0xBE, 1.0), light: (0x64, 0x7D, 0x9F, 1.0))
    public static let track = dynamicColor(dark: (0xFF, 0xFF, 0xFF, 0.17), light: (0x19, 0x2B, 0x4D, 0.14))
    public static let switchOff = dynamicColor(dark: (0x6C, 0x75, 0x86, 1.0), light: (0x70, 0x7B, 0x8F, 1.0))

    // Liquid Glass Surfaces (`mac/window`, `mac/side`, `mac/content`, `mac/card`, `mac/chip`, `mac/frost`, `mac/field`, `mac/sheet`, `mac/pop`)
    public static let windowShell = dynamicColor(dark: (0x10, 0x15, 0x25, 0.23), light: (0xF7, 0xF9, 0xFF, 0.22))
    public static let windowShellSolid = dynamicColor(dark: (0x11, 0x16, 0x26, 1.0), light: (0xF4, 0xF6, 0xFB, 1.0))

    public static let side = dynamicColor(dark: (0x14, 0x18, 0x2F, 0.46), light: (0xF4, 0xF9, 0xFF, 0.49))
    public static let sideSolid = dynamicColor(dark: (0x16, 0x1B, 0x2E, 1.0), light: (0xE9, 0xEE, 0xF6, 1.0))

    public static let content = dynamicColor(dark: (0x10, 0x15, 0x25, 0.60), light: (0xF6, 0xF8, 0xFD, 0.63))
    public static let contentSolid = dynamicColor(dark: (0x12, 0x17, 0x27, 1.0), light: (0xF5, 0xF6, 0xFA, 1.0))

    public static let card = dynamicColor(dark: (0x42, 0x49, 0x5C, 0.39), light: (0xFF, 0xFF, 0xFF, 0.60))
    public static let cardSolid = dynamicColor(dark: (0x1C, 0x23, 0x36, 1.0), light: (0xFF, 0xFF, 0xFF, 1.0))

    public static let chip = dynamicColor(dark: (0xFF, 0xFF, 0xFF, 0.09), light: (0x18, 0x27, 0x46, 0.06))
    public static let chipSolid = dynamicColor(dark: (0x25, 0x2E, 0x45, 1.0), light: (0xE3, 0xE9, 0xF4, 1.0))
    public static let chipHover = dynamicColor(dark: (0xFF, 0xFF, 0xFF, 0.14), light: (0x0B, 0x4C, 0x92, 0.13))
    public static let chipPress = dynamicColor(dark: (0xFF, 0xFF, 0xFF, 0.20), light: (0x0B, 0x4C, 0x92, 0.22))

    public static let frost = dynamicColor(dark: (0x05, 0x0A, 0x1C, 0.31), light: (0xFF, 0xFF, 0xFF, 0.33))
    public static let frostSolid = dynamicColor(dark: (0x1B, 0x22, 0x36, 1.0), light: (0xF5, 0xF7, 0xFC, 1.0))

    public static let field = dynamicColor(dark: (0x07, 0x0D, 0x1F, 0.44), light: (0xFF, 0xFF, 0xFF, 0.72))
    public static let fieldSolid = dynamicColor(dark: (0x15, 0x1B, 0x2C, 1.0), light: (0xFF, 0xFF, 0xFF, 1.0))

    public static let sheet = dynamicColor(dark: (0x21, 0x28, 0x3B, 0.94), light: (0xFA, 0xFB, 0xFF, 0.94))
    public static let pop = dynamicColor(dark: (0x15, 0x1C, 0x31, 0.72), light: (0xF6, 0xF9, 0xFF, 0.72))

    // Borders & Dividers (`mac/line`, `mac/edge`)
    public static let line = dynamicColor(dark: (0xFF, 0xFF, 0xFF, 0.14), light: (0x23, 0x30, 0x4F, 0.15))
    public static let lineHighContrast = dynamicColor(dark: (0xFF, 0xFF, 0xFF, 0.34), light: (0x10, 0x19, 0x2B, 0.34))
    public static let edge = dynamicColor(dark: (0xFF, 0xFF, 0xFF, 0.22), light: (0xFF, 0xFF, 0xFF, 0.69))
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

// MARK: - Focus Ring Modifier (`mac/focus` 2pt)

private struct MarkovFocusRingModifier: ViewModifier {
    @FocusState private var isFocused: Bool
    let cornerRadius: CGFloat

    func body(content: Content) -> some View {
        content
            .focused($isFocused)
            .focusEffectDisabled(true)
            .overlay {
                if isFocused {
                    if cornerRadius >= 14 {
                        Capsule()
                            .strokeBorder(MarkovPalette.focusRing, lineWidth: 2)
                    } else {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(MarkovPalette.focusRing, lineWidth: 2)
                    }
                }
            }
    }
}

extension View {
    public func focusEffect(cornerRadius: CGFloat = 8) -> some View {
        modifier(MarkovFocusRingModifier(cornerRadius: cornerRadius))
    }
}

// MARK: - Markov / Symbol / brand

@MainActor
enum FocusMark {
    // Distribution bundles carry the assets in Resources. SwiftPM provides them for swift run.
    private static let bundle = Bundle.main.url(forResource: "Light-transparent", withExtension: "png", subdirectory: "Focus") != nil
        ? Bundle.main : Bundle.module

    private static func image(_ name: String) -> NSImage {
        guard let url = bundle.url(forResource: name, withExtension: "png", subdirectory: "Focus"),
              let image = NSImage(contentsOf: url) else {
            assertionFailure("Missing Focus mark: \(name)")
            return NSImage(size: NSSize(width: 18, height: 18))
        }
        return image
    }

    static let light = image("Light-transparent")
    static let dark = image("Dark-transparent")
    static let menu: NSImage = {
        let mark = image("MarkovTemplate")
        mark.size = NSSize(width: 18, height: 18)
        mark.isTemplate = true
        return mark
    }()
}

public struct MarkovGlassEmblemView: View {
    @Environment(\.colorScheme) private var scheme
    public var size: CGFloat = 32

    public init(size: CGFloat = 32) {
        self.size = size
    }

    public var body: some View {
        Image(nsImage: scheme == .dark ? FocusMark.dark : FocusMark.light)
            .resizable()
            .interpolation(.high)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

// MARK: - 1:1 Figma Component: `Markov / Action` (`h=30pt`, `r=999` Capsule, `12pt Medium`)

public enum MarkovActionRole {
    case primary     // Blue `#005CBC` / `#0961C6`, white text
    case secondary   // `mac/chip` + `1pt mac/line`, `mac/ink` text
    case danger      // `mac/negative` + `1pt mac/line`, `mac/danger` text
    case delete      // Solid `#BF2339`, white text (destructive confirm)

    // Backwards-compatible aliases
    public static var blueAction: MarkovActionRole { .primary }
    public static var regular: MarkovActionRole { .secondary }
    public static var subtleDanger: MarkovActionRole { .danger }
    public static var prominentRed: MarkovActionRole { .primary }
}

public typealias MarkovButtonRole = MarkovActionRole

public struct MarkovCapsuleButton: View {
    public let title: String
    public var icon: String? = nil
    public var role: MarkovActionRole = .secondary
    public var minWidth: CGFloat? = nil
    public var isDisabled: Bool = false
    public let action: () -> Void

    @State private var isHovered: Bool = false
    @Environment(\.markovReduceTransparency) private var envReduceTransparency
    @Environment(\.accessibilityReduceTransparency) private var sysReduceTransparency
    @Environment(\.markovIncreaseContrast) private var increaseContrast
    @Environment(\.markovShowBorders) private var showBorders

    public init(
        _ title: String,
        icon: String? = nil,
        role: MarkovActionRole = .secondary,
        minWidth: CGFloat? = nil,
        isDisabled: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.icon = icon
        self.role = role
        self.minWidth = minWidth
        self.isDisabled = isDisabled
        self.action = action
    }

    private var solidMode: Bool { envReduceTransparency || sysReduceTransparency }

    private func fillColor(isPressed: Bool) -> Color {
        if isDisabled {
            return solidMode ? MarkovPalette.chipSolid : MarkovPalette.chip
        }
        switch role {
        case .primary:
            if isPressed { return MarkovPalette.accentDown }
            if isHovered { return MarkovPalette.accentHover }
            return MarkovPalette.accent
        case .secondary:
            if isPressed { return MarkovPalette.chipPress }
            if isHovered { return MarkovPalette.chipHover }
            return solidMode ? MarkovPalette.chipSolid : MarkovPalette.chip
        case .danger:
            if isPressed { return MarkovPalette.negativePress }
            if isHovered { return MarkovPalette.negativeHover }
            return MarkovPalette.negative
        case .delete:
            if isPressed { return MarkovPalette.deleteSolid.opacity(0.82) }
            if isHovered { return MarkovPalette.deleteSolid.opacity(0.94) }
            return MarkovPalette.deleteSolid
        }
    }

    private var textColor: Color {
        if isDisabled {
            return MarkovPalette.muted
        }
        switch role {
        case .primary, .delete:
            return .white
        case .secondary:
            return MarkovPalette.ink
        case .danger:
            return MarkovPalette.danger
        }
    }

    private var borderLineWidth: CGFloat {
        switch role {
        case .primary, .delete:
            return showBorders ? 1.0 : 0.0
        case .secondary, .danger:
            return (increaseContrast || showBorders) ? 1.25 : 1.0
        }
    }

    private var borderColor: Color {
        if increaseContrast || showBorders {
            return MarkovPalette.lineHighContrast
        }
        switch role {
        case .primary, .delete:
            return .clear
        case .secondary, .danger:
            return MarkovPalette.line
        }
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 11, weight: .medium))
                }
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(1)
            }
            .foregroundStyle(textColor)
            .padding(.horizontal, 14)
            .frame(minWidth: minWidth)
            .frame(height: 30)
            .background(fillColor(isPressed: false), in: Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(borderColor, lineWidth: borderLineWidth)
            )
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovered = hovering
        }
        .disabled(isDisabled)
        .focusEffect(cornerRadius: 15)
    }
}

// MARK: - 1:1 Figma Component: `30×30pt` Circular Icon Pill (`gear`, `copy`, `eye`, `controlCenter`)

public struct MarkovCircleIconButton: View {
    public let symbolName: String
    public var symbolSize: CGFloat = 13.5
    public var isSelected: Bool = false
    public var accessibilityTitle: String
    public let action: () -> Void

    @State private var isHovered: Bool = false
    @Environment(\.markovReduceTransparency) private var envReduceTransparency
    @Environment(\.accessibilityReduceTransparency) private var sysReduceTransparency
    @Environment(\.markovShowBorders) private var showBorders

    public init(
        symbolName: String,
        symbolSize: CGFloat = 13.5,
        isSelected: Bool = false,
        accessibilityTitle: String,
        action: @escaping () -> Void
    ) {
        self.symbolName = symbolName
        self.symbolSize = symbolSize
        self.isSelected = isSelected
        self.accessibilityTitle = accessibilityTitle
        self.action = action
    }

    public var body: some View {
        let solid = envReduceTransparency || sysReduceTransparency
        Button(action: action) {
            Image(systemName: symbolName)
                .font(.system(size: symbolSize, weight: .medium))
                .foregroundStyle(isSelected ? MarkovPalette.blue : MarkovPalette.ink)
                .frame(width: 30, height: 30)
                .background(
                    isHovered
                        ? MarkovPalette.chipHover
                        : (solid ? MarkovPalette.chipSolid : MarkovPalette.chip),
                    in: Circle()
                )
                .overlay {
                    if isSelected {
                        Circle().strokeBorder(MarkovPalette.accent, lineWidth: 1.5)
                    } else if showBorders {
                        Circle().strokeBorder(MarkovPalette.lineHighContrast, lineWidth: 1)
                    }
                }
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .focusEffect(cornerRadius: 15)
        .accessibilityLabel(accessibilityTitle)
        .help(accessibilityTitle)
    }
}

// MARK: - 1:1 Figma Component: `Markov / Switch` (`44×24pt` track inside `44×28pt` frame, `20×20pt` round thumb)

public struct MarkovGlassSwitch: View {
    @Binding public var isOn: Bool
    public var isDisabled: Bool = false
    @Environment(\.accessibilityReduceMotion) private var sysReduceMotion
    @Environment(\.markovReduceMotion) private var envReduceMotion

    public init(isOn: Binding<Bool>, isDisabled: Bool = false) {
        self._isOn = isOn
        self.isDisabled = isDisabled
    }

    public var body: some View {
        let noMotion = sysReduceMotion || envReduceMotion
        Button {
            guard !isDisabled else { return }
            if noMotion {
                isOn.toggle()
            } else {
                withAnimation(.interactiveSpring(response: 0.20, dampingFraction: 0.84)) {
                    isOn.toggle()
                }
            }
        } label: {
            ZStack(alignment: isOn ? .trailing : .leading) {
                Capsule()
                    .fill(isOn ? MarkovPalette.live : MarkovPalette.switchOff)
                    .frame(width: 44, height: 24)

                Circle()
                    .fill(Color.white)
                    .frame(width: 20, height: 20)
                    .shadow(color: Color.black.opacity(0.16), radius: 1.5, x: 0, y: 1)
                    .padding(.horizontal, 2)
            }
            .frame(width: 44, height: 28)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.52 : 1.0)
        .fixedSize()
        .focusEffect(cornerRadius: 14)
        .accessibilityValue(isOn ? "Включено" : "Выключено")
    }
}

// MARK: - 1:1 Figma Component: Segmented Bar (`h=34pt`, `r=10pt`, `px=3pt`, thumb `h=28pt`, `r=8pt`, `mac/sheet` + `mac/blue`)

public struct MarkovSegmentedBar<Option: Identifiable & Equatable>: View {
    public let options: [Option]
    @Binding public var selection: Option
    public var fullWidth: Bool = true
    public let label: (Option) -> String
    public var onSelect: ((Option) -> Void)? = nil

    @Environment(\.accessibilityReduceMotion) private var sysReduceMotion
    @Environment(\.markovReduceMotion) private var envReduceMotion
    @Environment(\.markovReduceTransparency) private var envReduceTransparency
    @Environment(\.accessibilityReduceTransparency) private var sysReduceTransparency
    @Environment(\.markovIncreaseContrast) private var increaseContrast

    public init(
        options: [Option],
        selection: Binding<Option>,
        fullWidth: Bool = true,
        label: @escaping (Option) -> String,
        onSelect: ((Option) -> Void)? = nil
    ) {
        self.options = options
        self._selection = selection
        self.fullWidth = fullWidth
        self.label = label
        self.onSelect = onSelect
    }

    public var body: some View {
        let noMotion = sysReduceMotion || envReduceMotion
        let solid = envReduceTransparency || sysReduceTransparency
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)

        HStack(spacing: 2) {
            ForEach(options) { option in
                let isSelected = (selection == option)
                Button {
                    let update = {
                        if let onSelect {
                            onSelect(option)
                        } else {
                            selection = option
                        }
                    }
                    if noMotion {
                        update()
                    } else {
                        withAnimation(.interactiveSpring(response: 0.22, dampingFraction: 0.86)) {
                            update()
                        }
                    }
                } label: {
                    Text(label(option))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(isSelected ? MarkovPalette.blue : MarkovPalette.sub)
                        .lineLimit(1)
                        .padding(.horizontal, fullWidth ? 4 : 14)
                        .frame(maxWidth: fullWidth ? .infinity : nil)
                        .frame(height: 28)
                        .background {
                            if isSelected {
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(MarkovPalette.sheet)
                                    .shadow(color: Color.black.opacity(0.10), radius: 1.5, x: 0, y: 1)
                            }
                        }
                        .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 3)
        .frame(maxWidth: fullWidth ? .infinity : nil)
        .frame(height: 34)
        .background(solid ? MarkovPalette.chipSolid : MarkovPalette.chip, in: shape)
        .overlay(
            shape.strokeBorder(
                increaseContrast ? MarkovPalette.lineHighContrast : MarkovPalette.line,
                lineWidth: 1
            )
        )
    }
}

// Backwards-compatible alias
public typealias MarkovSegmentedCapsule = MarkovSegmentedBar

// MARK: - 1:1 Figma Component: Status Pill (`h=24pt`, `px=10pt`, `r=999`, `12pt Medium`)

public enum MarkovStatusTone {
    case positive
    case blue
    case warning
    case purple
    case danger
    case neutral
}

public struct MarkovStatusPill: View {
    public let text: String
    public var tone: MarkovStatusTone = .neutral
    public var height: CGFloat = 24

    public init(_ text: String, tone: MarkovStatusTone = .neutral, height: CGFloat = 24) {
        self.text = text
        self.tone = tone
        self.height = height
    }

    private var fill: Color {
        switch tone {
        case .positive: return MarkovPalette.positive
        case .blue: return MarkovPalette.active
        case .warning: return MarkovPalette.warning
        case .purple: return MarkovPalette.purple
        case .danger: return MarkovPalette.negative
        case .neutral: return MarkovPalette.chip
        }
    }

    private var fg: Color {
        switch tone {
        case .positive: return MarkovPalette.green
        case .blue: return MarkovPalette.blue
        case .warning: return MarkovPalette.gold
        case .purple: return MarkovPalette.indigo
        case .danger: return MarkovPalette.danger
        case .neutral: return MarkovPalette.ink
        }
    }

    public var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(fg)
            .lineLimit(1)
            .padding(.horizontal, 10)
            .frame(height: height)
            .background(fill, in: Capsule())
            .fixedSize()
    }
}

// MARK: - 1:1 Figma Component: Toolbar Agent Status Pill (`h=32pt`, `px=12pt`, `mac/frost`)

public struct MarkovToolbarStatusCapsule: View {
    @Bindable var supervisor: EngineSupervisor

    @Environment(\.markovReduceTransparency) private var envReduceTransparency
    @Environment(\.accessibilityReduceTransparency) private var sysReduceTransparency
    @Environment(\.markovShowBorders) private var showBorders

    public init(supervisor: EngineSupervisor) {
        self.supervisor = supervisor
    }

    private var lang: AppLanguage { supervisor.language }

    private var dotColor: Color {
        if !supervisor.isPaired {
            return MarkovPalette.switchOff
        }
        if supervisor.activeRunId != nil {
            return MarkovPalette.violet
        }
        if supervisor.hasNetworkError {
            return MarkovPalette.deleteSolid
        }
        if supervisor.isAgentServiceStopped {
            return MarkovPalette.switchOff
        }
        if !supervisor.acceptingTasks {
            return MarkovPalette.gold
        }
        return MarkovPalette.live
    }

    private var labelText: String {
        if !supervisor.isPaired {
            return L10n.tr(lang, ru: "Не подключён", en: "Not connected")
        }
        if supervisor.activeRunId != nil {
            return L10n.tr(lang, ru: "Идёт прогон", en: "Running")
        }
        if supervisor.hasNetworkError {
            return L10n.tr(lang, ru: "Нет связи", en: "No connection")
        }
        if supervisor.isAgentServiceStopped {
            return L10n.tr(lang, ru: "Остановлен · Запустить", en: "Stopped · Start")
        }
        if !supervisor.acceptingTasks {
            return L10n.tr(lang, ru: "Приём на паузе · Включить", en: "Paused · Resume")
        }
        return L10n.tr(lang, ru: "Принимает задачи · Пауза", en: "Accepting tasks")
    }

    public var body: some View {
        let solid = envReduceTransparency || sysReduceTransparency
        Button {
            guard supervisor.isPaired else { return }
            if supervisor.activeRunId != nil {
                supervisor.showInlineSettings = false
                supervisor.selectedTab = .connection
            } else if supervisor.hasNetworkError {
                Task { await supervisor.testHeartbeatConnection() }
            } else if supervisor.isAgentServiceStopped {
                supervisor.isAgentServiceStopped = false
                supervisor.acceptingTasks = true
                Task { await supervisor.startEngine() }
            } else {
                supervisor.acceptingTasks.toggle()
            }
        } label: {
            HStack(spacing: 8) {
                Circle()
                    .fill(dotColor)
                    .frame(width: 8, height: 8)

                Text(labelText)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(MarkovPalette.ink)
                    .lineLimit(1)
            }
            .padding(.horizontal, 12)
            .frame(height: 32)
            .background(solid ? MarkovPalette.frostSolid : MarkovPalette.frost, in: Capsule())
            .overlay {
                if showBorders || solid {
                    Capsule().strokeBorder(MarkovPalette.line, lineWidth: 1)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .focusEffect(cornerRadius: 16)
    }
}

// MARK: - 1:1 Figma Component: Card Surface (`r=12`, `mac/card`, `1pt mac/line`) & Section Heading (`13pt Semibold`)

public struct MarkovCardSurface<Content: View>: View {
    public var horizontalPadding: CGFloat = 16
    public var verticalPadding: CGFloat = 12
    @ViewBuilder public let content: () -> Content

    @Environment(\.markovReduceTransparency) private var envReduceTransparency
    @Environment(\.accessibilityReduceTransparency) private var sysReduceTransparency
    @Environment(\.markovIncreaseContrast) private var increaseContrast
    @Environment(\.markovShowBorders) private var showBorders

    public init(
        horizontalPadding: CGFloat = 16,
        verticalPadding: CGFloat = 12,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.horizontalPadding = horizontalPadding
        self.verticalPadding = verticalPadding
        self.content = content
    }

    public var body: some View {
        let solid = envReduceTransparency || sysReduceTransparency
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)

        VStack(alignment: .leading, spacing: 0) {
            content()
        }
        .padding(.horizontal, horizontalPadding)
        .padding(.vertical, verticalPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(solid ? MarkovPalette.cardSolid : MarkovPalette.card, in: shape)
        .overlay(
            shape.strokeBorder(
                (increaseContrast || showBorders) ? MarkovPalette.lineHighContrast : MarkovPalette.line,
                lineWidth: (increaseContrast || showBorders) ? 1.25 : 1.0
            )
        )
    }
}

public struct MarkovSectionHeader<Trailing: View>: View {
    public let title: String
    @ViewBuilder public let trailing: () -> Trailing

    public init(_ title: String, @ViewBuilder trailing: @escaping () -> Trailing = { EmptyView() }) {
        self.title = title
        self.trailing = trailing
    }

    public var body: some View {
        HStack(alignment: .center, spacing: 8) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(MarkovPalette.ink)

            Spacer(minLength: 8)

            trailing()
        }
        .frame(minHeight: 22)
    }
}

public struct MarkovHairlineDivider: View {
    @Environment(\.markovIncreaseContrast) private var increaseContrast

    public init() {}

    public var body: some View {
        Rectangle()
            .fill(increaseContrast ? MarkovPalette.lineHighContrast : MarkovPalette.line)
            .frame(height: 1)
    }
}

// MARK: - 1:1 Figma Component: Search / Input Box (`h=32pt`, `r=8pt`, `mac/field`, `1pt mac/line` or `1.5pt mac/accent` focus)

public struct MarkovTextFieldBox<Trailing: View>: View {
    public let placeholder: String
    @Binding public var text: String
    public var leadingIcon: String? = nil
    public var height: CGFloat = 32
    public var isFocusedAccent: Bool = false
    public var isMonospaced: Bool = false
    public var onSubmitAction: (() -> Void)? = nil
    @ViewBuilder public let trailing: () -> Trailing

    @FocusState private var isFocused: Bool
    @Environment(\.markovReduceTransparency) private var envReduceTransparency
    @Environment(\.accessibilityReduceTransparency) private var sysReduceTransparency
    @Environment(\.markovIncreaseContrast) private var increaseContrast

    public init(
        _ placeholder: String,
        text: Binding<String>,
        leadingIcon: String? = nil,
        height: CGFloat = 32,
        isFocusedAccent: Bool = false,
        isMonospaced: Bool = false,
        onSubmitAction: (() -> Void)? = nil,
        @ViewBuilder trailing: @escaping () -> Trailing
    ) {
        self.placeholder = placeholder
        self._text = text
        self.leadingIcon = leadingIcon
        self.height = height
        self.isFocusedAccent = isFocusedAccent
        self.isMonospaced = isMonospaced
        self.onSubmitAction = onSubmitAction
        self.trailing = trailing
    }

    public init(
        _ placeholder: String,
        text: Binding<String>,
        leadingIcon: String? = nil,
        height: CGFloat = 32,
        isFocusedAccent: Bool = false,
        isMonospaced: Bool = false,
        onSubmitAction: (() -> Void)? = nil
    ) where Trailing == EmptyView {
        self.placeholder = placeholder
        self._text = text
        self.leadingIcon = leadingIcon
        self.height = height
        self.isFocusedAccent = isFocusedAccent
        self.isMonospaced = isMonospaced
        self.onSubmitAction = onSubmitAction
        self.trailing = { EmptyView() }
    }

    public var body: some View {
        let solid = envReduceTransparency || sysReduceTransparency
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        let activeFocus = isFocused || isFocusedAccent

        HStack(spacing: 7) {
            if let leadingIcon {
                Image(systemName: leadingIcon)
                    .font(.system(size: 12.5, weight: .regular))
                    .foregroundStyle(MarkovPalette.sub)
            }

            TextField(placeholder, text: $text)
                .textFieldStyle(.plain)
                .font(isMonospaced ? .system(size: 12, design: .monospaced) : .system(size: 13))
                .foregroundStyle(MarkovPalette.ink)
                .focused($isFocused)
                .onSubmit {
                    onSubmitAction?()
                }

            trailing()
        }
        .padding(.horizontal, 10)
        .frame(height: height)
        .background(solid ? MarkovPalette.fieldSolid : MarkovPalette.field, in: shape)
        .overlay(
            shape.strokeBorder(
                activeFocus
                    ? MarkovPalette.accent
                    : (increaseContrast ? MarkovPalette.lineHighContrast : MarkovPalette.line),
                lineWidth: activeFocus ? 1.5 : 1.0
            )
        )
    }
}

// MARK: - 1:1 Figma Component: In-Window Centered Modal Card (`1.03`, `1.12`, `2.16`, `2.19`, `3.18`, `3.22`, `5.10`, `5.13`, `7.02`, `7.03`, `7.10`)

public struct MarkovModalDialog<BodyContent: View, ActionsContent: View>: View {
    public let title: String
    public var width: CGFloat = 380
    public let onDismiss: () -> Void
    @ViewBuilder public let bodyContent: () -> BodyContent
    @ViewBuilder public let actionsContent: () -> ActionsContent

    @Environment(\.colorScheme) private var colorScheme

    public init(
        title: String,
        width: CGFloat = 380,
        onDismiss: @escaping () -> Void,
        @ViewBuilder bodyContent: @escaping () -> BodyContent,
        @ViewBuilder actionsContent: @escaping () -> ActionsContent
    ) {
        self.title = title
        self.width = width
        self.onDismiss = onDismiss
        self.bodyContent = bodyContent
        self.actionsContent = actionsContent
    }

    public var body: some View {
        ZStack {
            Color.black.opacity(colorScheme == .dark ? 0.42 : 0.16)
                .ignoresSafeArea()
                .onTapGesture {
                    onDismiss()
                }

            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center, spacing: 10) {
                    MarkovGlassEmblemView(size: 32)

                    Text(title)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(MarkovPalette.ink)
                        .lineLimit(2)

                    Spacer(minLength: 0)
                }

                bodyContent()

                HStack(spacing: 8) {
                    Spacer(minLength: 0)
                    actionsContent()
                }
                .padding(.top, 2)
            }
            .padding(20)
            .frame(width: width)
            .background(
                MarkovPalette.sheet,
                in: RoundedRectangle(cornerRadius: 18, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(MarkovPalette.edge, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.24), radius: 26, x: 0, y: 14)
        }
        .onExitCommand {
            onDismiss()
        }
    }
}
