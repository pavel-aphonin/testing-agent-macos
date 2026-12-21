import SwiftUI
import AppKit

// MARK: - 1:1 Figma `6.20 Индикатор эфира` Floating Desktop Broadcast Pill (`282pt`, `r=16pt`)

public struct BroadcastFloatingPillView: View {
    @Bindable var supervisor: EngineSupervisor
    @Environment(\.accessibilityReduceTransparency) private var sysReduceTransparency

    public init(supervisor: EngineSupervisor) {
        self.supervisor = supervisor
    }

    private var lang: AppLanguage { supervisor.language }

    private var effectiveReduceTransparency: Bool {
        sysReduceTransparency || supervisor.previewReduceTransparency
    }

    private var deviceTitle: String {
        supervisor.activeBroadcastDeviceName
            ?? supervisor.activeSimulator
            ?? supervisor.deviceDiscovery.iosSimulators.first(where: \.isBooted)?.name
            ?? "iPhone 18 Pro"
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)

        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                Circle()
                    .fill(MarkovPalette.live)
                    .frame(width: 8, height: 8)

                Text(
                    L10n.tr(
                        lang,
                        ru: "В эфире · \(deviceTitle)",
                        en: "Live · \(deviceTitle)"
                    )
                )
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(MarkovPalette.ink)
                .lineLimit(1)

                Spacer(minLength: 4)

                Button {
                    supervisor.isBroadcastIndicatorHidden = true
                    BroadcastHUDController.shared.syncVisibility(supervisor: supervisor)
                } label: {
                    Text(L10n.tr(lang, ru: "Скрыть", en: "Hide"))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(MarkovPalette.blue)
                }
                .buttonStyle(.plain)
            }
            .frame(height: 24)

            Text(
                L10n.tr(
                    lang,
                    ru: "\(supervisor.workspaceName)   ·   58 кадров/с",
                    en: "\(supervisor.workspaceName)   ·   58 fps"
                )
            )
            .font(.system(size: 12))
            .foregroundStyle(MarkovPalette.sub)
            .lineLimit(1)

            MarkovCapsuleButton(
                L10n.tr(lang, ru: "Остановить эфир", en: "Stop stream"),
                role: .secondary
            ) {
                supervisor.stopBroadcastStream()
            }
        }
        .padding(14)
        .frame(width: 282, alignment: .leading)
        .background {
            if effectiveReduceTransparency {
                shape.fill(MarkovPalette.cardSolid)
            } else {
                ZStack {
                    BehindWindowVisualEffectView(material: .popover, blendingMode: .behindWindow)
                    MarkovPalette.pop
                }
                .clipShape(shape)
            }
        }
        .overlay(
            shape.strokeBorder(MarkovPalette.edge, lineWidth: 1)
        )
    }
}

@MainActor
public final class BroadcastHUDController {
    public static let shared = BroadcastHUDController()

    private var panel: NSPanel?

    private init() {}

    public func syncVisibility(supervisor: EngineSupervisor) {
        // Do not open live screen panels during headless CLI snapshot/smoke runs
        let args = CommandLine.arguments
        if args.contains("--render-snapshots") || args.contains("--smoke-test") || args.contains("--version") {
            return
        }

        let shouldShow = supervisor.isBroadcastStreamingActive && !supervisor.isBroadcastIndicatorHidden
        if shouldShow {
            showPanel(supervisor: supervisor)
        } else {
            hidePanel()
        }
    }

    private func showPanel(supervisor: EngineSupervisor) {
        if let existing = panel {
            existing.orderFrontRegardless()
            return
        }

        let hudPanel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 282, height: 118),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        hudPanel.isFloatingPanel = true
        hudPanel.level = .floating
        hudPanel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        hudPanel.isOpaque = false
        hudPanel.backgroundColor = .clear
        hudPanel.hasShadow = true
        hudPanel.isMovableByWindowBackground = true

        let hosting = NSHostingView(rootView: BroadcastFloatingPillView(supervisor: supervisor))
        hosting.frame = NSRect(x: 0, y: 0, width: 282, height: 118)
        hudPanel.contentView = hosting

        if let screen = NSScreen.main {
            let visible = screen.visibleFrame
            let x = visible.midX - 141
            let y = visible.minY + 28
            hudPanel.setFrameOrigin(NSPoint(x: x, y: y))
        }

        hudPanel.orderFrontRegardless()
        self.panel = hudPanel
    }

    public func hidePanel() {
        panel?.orderOut(nil)
        panel = nil
    }
}
