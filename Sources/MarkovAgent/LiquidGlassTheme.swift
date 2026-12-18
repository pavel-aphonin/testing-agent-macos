import SwiftUI
import AppKit

public enum MarkovPalette {
    private static func dynamicColor(
        dark: (Int, Int, Int),
        light: (Int, Int, Int)
    ) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let rgb = isDark ? dark : light
            return NSColor(
                srgbRed: CGFloat(rgb.0) / 255.0,
                green: CGFloat(rgb.1) / 255.0,
                blue: CGFloat(rgb.2) / 255.0,
                alpha: 1.0
            )
        })
    }

    // Markov signature red: Dark #EE3424, Light #C92416 (>= 5.3:1 contrast with white text)
    public static let red = dynamicColor(dark: (0xEE, 0x34, 0x24), light: (0xC9, 0x24, 0x16))
    public static let redSoft = dynamicColor(dark: (0xF8, 0x58, 0x42), light: (0xDF, 0x3A, 0x2A))

    // Emerald: Dark #30D158, Light #136F30 (>= 5.8:1 on light glass)
    public static let emerald = dynamicColor(dark: (0x30, 0xD1, 0x58), light: (0x13, 0x6F, 0x30))

    // Amber: Dark #FBBF24, Light #9A5200 (>= 5.1:1 on light glass)
    public static let amber = dynamicColor(dark: (0xFB, 0xBF, 0x24), light: (0x9A, 0x52, 0x00))

    // Cyan / Accent Blue: Dark #38BDF8, Light #0062CC (>= 6.0:1 on light glass)
    public static let cyan = dynamicColor(dark: (0x38, 0xBD, 0xF8), light: (0x00, 0x62, 0xCC))
    public static let blue = cyan

    // Indigo (for active run progress instead of alarming red): Dark #818CF8, Light #4F46E5
    public static let indigo = dynamicColor(dark: (0x81, 0x8C, 0xF8), light: (0x4F, 0x46, 0xE5))
}

public struct AmbientAuroraBackground: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    public init() {}

    public var body: some View {
        Group {
            if reduceTransparency {
                Color(nsColor: .windowBackgroundColor)
            } else {
                ZStack {
                    if colorScheme == .dark {
                        LinearGradient(
                            colors: [
                                Color(red: 0.07, green: 0.08, blue: 0.11),
                                Color(red: 0.09, green: 0.09, blue: 0.13),
                                Color(red: 0.06, green: 0.07, blue: 0.10)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    } else {
                        LinearGradient(
                            colors: [
                                Color(red: 0.95, green: 0.96, blue: 0.98),
                                Color(red: 0.93, green: 0.95, blue: 0.98),
                                Color(red: 0.96, green: 0.96, blue: 0.97)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    }

                    // Subtle ambient orbs refracting through macOS 27.3 Liquid Glass
                    Circle()
                        .fill(MarkovPalette.indigo.opacity(colorScheme == .dark ? 0.14 : 0.08))
                        .frame(width: 380, height: 380)
                        .blur(radius: 95)
                        .offset(x: -240, y: -170)

                    Circle()
                        .fill(MarkovPalette.cyan.opacity(colorScheme == .dark ? 0.13 : 0.08))
                        .frame(width: 360, height: 360)
                        .blur(radius: 95)
                        .offset(x: 250, y: -130)

                    Circle()
                        .fill(MarkovPalette.emerald.opacity(colorScheme == .dark ? 0.09 : 0.06))
                        .frame(width: 340, height: 340)
                        .blur(radius: 100)
                        .offset(x: 180, y: 210)
                }
            }
        }
        .ignoresSafeArea()
    }
}

private struct MarkovAdaptiveGlassCardModifier: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    let cornerRadius: CGFloat
    let tint: Color?
    let isInteractive: Bool

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if reduceTransparency {
            content
                .background {
                    shape
                        .fill(Color(nsColor: .controlBackgroundColor))
                        .overlay {
                            if let tint {
                                shape.fill(tint)
                            }
                        }
                        .overlay {
                            shape.strokeBorder(Color(nsColor: .separatorColor), lineWidth: 1)
                        }
                }
        } else if let tint {
            if isInteractive {
                content.glassEffect(.regular.tint(tint).interactive(), in: shape)
            } else {
                content.glassEffect(.regular.tint(tint), in: shape)
            }
        } else {
            if isInteractive {
                content.glassEffect(.regular.interactive(), in: shape)
            } else {
                content.glassEffect(.regular, in: shape)
            }
        }
    }
}

private struct MarkovAdaptiveGlassCapsuleModifier: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    let tint: Color?
    let isInteractive: Bool

    func body(content: Content) -> some View {
        let shape = Capsule()
        if reduceTransparency {
            content
                .background {
                    shape
                        .fill(Color(nsColor: .controlBackgroundColor))
                        .overlay {
                            if let tint {
                                shape.fill(tint)
                            }
                        }
                        .overlay {
                            shape.strokeBorder(Color(nsColor: .separatorColor), lineWidth: 1)
                        }
                }
        } else if let tint {
            if isInteractive {
                content.glassEffect(.regular.tint(tint).interactive(), in: shape)
            } else {
                content.glassEffect(.regular.tint(tint), in: shape)
            }
        } else {
            if isInteractive {
                content.glassEffect(.regular.interactive(), in: shape)
            } else {
                content.glassEffect(.regular, in: shape)
            }
        }
    }
}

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
                        .strokeBorder(MarkovPalette.blue, lineWidth: 2)
                }
            }
    }
}

private struct MarkovInsetFieldModifier: ViewModifier {
    let isReadOnly: Bool

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        content
            .textFieldStyle(.plain)
            .padding(.horizontal, 10)
            .frame(minHeight: 30)
            .background {
                shape
                    .fill(
                        isReadOnly
                            ? Color(nsColor: .controlBackgroundColor).opacity(0.65)
                            : Color(nsColor: .textBackgroundColor)
                    )
                    .overlay {
                        shape.strokeBorder(Color(nsColor: .separatorColor), lineWidth: 1)
                    }
            }
    }
}

extension View {
    public func markovGlassCard(
        cornerRadius: CGFloat = 16,
        tint: Color? = nil,
        interactive: Bool = false
    ) -> some View {
        modifier(
            MarkovAdaptiveGlassCardModifier(
                cornerRadius: cornerRadius,
                tint: tint,
                isInteractive: interactive
            )
        )
    }

    public func markovGlassCapsule(
        tint: Color? = nil,
        interactive: Bool = false
    ) -> some View {
        modifier(
            MarkovAdaptiveGlassCapsuleModifier(
                tint: tint,
                isInteractive: interactive
            )
        )
    }

    public func focusEffect(cornerRadius: CGFloat = 8) -> some View {
        modifier(MarkovFocusRingModifier(cornerRadius: cornerRadius))
    }

    public func markovInsetField(isReadOnly: Bool = false) -> some View {
        modifier(MarkovInsetFieldModifier(isReadOnly: isReadOnly))
    }
}

public struct MarkovGlassEmblemView: View {
    public var size: CGFloat = 34

    public init(size: CGFloat = 34) {
        self.size = size
    }

    public var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [MarkovPalette.redSoft, MarkovPalette.red],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.38), Color.white.opacity(0.0)],
                                startPoint: .top,
                                endPoint: .center
                            )
                        )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.34), lineWidth: 0.8)
                )
                .shadow(color: MarkovPalette.red.opacity(0.28), radius: 5, x: 0, y: 2)

            Text("М")
                .font(.system(size: size * 0.54, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

public struct PulsingStatusPill: View {
    public let state: EngineLifecycleState
    public let latencyMs: Int?
    public let language: AppLanguage

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulse = false

    public init(state: EngineLifecycleState, latencyMs: Int?, language: AppLanguage) {
        self.state = state
        self.latencyMs = latencyMs
        self.language = language
    }

    private var dotColor: Color {
        switch state {
        case .online: return MarkovPalette.emerald
        case .busyOnRun: return MarkovPalette.indigo
        case .starting: return MarkovPalette.blue
        case .offline: return Color.secondary.opacity(0.75)
        }
    }

    public var body: some View {
        HStack(spacing: 7) {
            ZStack {
                if state != .offline && !reduceMotion {
                    Circle()
                        .fill(dotColor.opacity(0.36))
                        .frame(width: 14, height: 14)
                        .scaleEffect(pulse ? 1.35 : 0.82)
                        .opacity(pulse ? 0.14 : 0.72)
                }
                Circle()
                    .fill(dotColor)
                    .frame(width: 8, height: 8)
            }
            .frame(width: 14, height: 14)

            Text(state.pillLabel(language))
                .font(.system(size: 12, weight: .semibold))

            if let ms = latencyMs, state != .offline {
                Text(L10n.tr(language, ru: "· \(ms) мс", en: "· \(ms) ms"))
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 5)
        .frame(minHeight: 28)
        .markovGlassCapsule(tint: dotColor.opacity(0.14))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityStatusDescription)
        .onAppear {
            configurePulseAnimation()
        }
        .onChange(of: reduceMotion) { _, _ in
            configurePulseAnimation()
        }
    }

    private var accessibilityStatusDescription: String {
        let base = state.pillLabel(language)
        if let ms = latencyMs, state != .offline {
            return L10n.tr(language, ru: "Статус: \(base), отклик \(ms) миллисекунд", en: "Status: \(base), latency \(ms) milliseconds")
        }
        return L10n.tr(language, ru: "Статус: \(base)", en: "Status: \(base)")
    }

    private func configurePulseAnimation() {
        if reduceMotion {
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                pulse = false
            }
        } else {
            withAnimation(.easeInOut(duration: 1.35).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
    }
}
