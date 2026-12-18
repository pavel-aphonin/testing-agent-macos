import SwiftUI

public enum MarkovPalette {
    // Markov signature red #EE3424
    public static let red = Color(red: 238.0 / 255.0, green: 52.0 / 255.0, blue: 36.0 / 255.0)
    public static let redSoft = Color(red: 248.0 / 255.0, green: 88.0 / 255.0, blue: 66.0 / 255.0)
    public static let emerald = Color(red: 0.16, green: 0.78, blue: 0.48)
    public static let amber = Color(red: 0.96, green: 0.65, blue: 0.14)
    public static let cyan = Color(red: 0.22, green: 0.68, blue: 0.96)
}

public struct AmbientAuroraBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    public init() {}

    public var body: some View {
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
                        Color(red: 0.92, green: 0.94, blue: 0.98),
                        Color(red: 0.96, green: 0.95, blue: 0.97)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }

            // Subtle ambient orbs refracting through macOS 27.3 Liquid Glass
            Circle()
                .fill(MarkovPalette.red.opacity(colorScheme == .dark ? 0.18 : 0.13))
                .frame(width: 380, height: 380)
                .blur(radius: 90)
                .offset(x: -240, y: -170)

            Circle()
                .fill(MarkovPalette.cyan.opacity(colorScheme == .dark ? 0.14 : 0.11))
                .frame(width: 360, height: 360)
                .blur(radius: 95)
                .offset(x: 250, y: -130)

            Circle()
                .fill(MarkovPalette.emerald.opacity(colorScheme == .dark ? 0.10 : 0.08))
                .frame(width: 340, height: 340)
                .blur(radius: 100)
                .offset(x: 180, y: 210)
        }
        .ignoresSafeArea()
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
                .shadow(color: MarkovPalette.red.opacity(0.32), radius: 6, x: 0, y: 3)

            Text("М")
                .font(.system(size: size * 0.54, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
        }
        .frame(width: size, height: size)
    }
}

public struct PulsingStatusPill: View {
    public let state: EngineLifecycleState
    public let latencyMs: Int?
    public let language: AppLanguage

    @State private var pulse = false

    public init(state: EngineLifecycleState, latencyMs: Int?, language: AppLanguage) {
        self.state = state
        self.latencyMs = latencyMs
        self.language = language
    }

    private var dotColor: Color {
        switch state {
        case .online: return MarkovPalette.emerald
        case .busyOnRun: return MarkovPalette.amber
        case .starting: return MarkovPalette.cyan
        case .offline: return Color.secondary.opacity(0.7)
        }
    }

    public var body: some View {
        HStack(spacing: 7) {
            ZStack {
                if state != .offline {
                    Circle()
                        .fill(dotColor.opacity(0.38))
                        .frame(width: 14, height: 14)
                        .scaleEffect(pulse ? 1.35 : 0.8)
                        .opacity(pulse ? 0.15 : 0.75)
                }
                Circle()
                    .fill(dotColor)
                    .frame(width: 8, height: 8)
            }
            .frame(width: 14, height: 14)

            Text(state.pillLabel(language))
                .font(.system(size: 12, weight: .semibold))

            if let ms = latencyMs, state != .offline {
                Text("· \(ms) ms")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 5)
        .glassEffect(.regular.tint(dotColor.opacity(0.14)), in: Capsule())
        .onAppear {
            withAnimation(.easeInOut(duration: 1.3).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
    }
}
