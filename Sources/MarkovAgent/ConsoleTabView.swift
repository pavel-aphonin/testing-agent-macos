import SwiftUI
import AppKit

private enum ConsoleFilterPill: String, CaseIterable, Identifiable {
    case all
    case agent
    case models
    case mirror
    case errors

    var id: String { rawValue }

    func matches(_ entry: ConsoleLogEntry) -> Bool {
        switch self {
        case .all: return true
        case .agent: return entry.source == .agent || entry.source == .system
        case .models: return entry.source == .llama
        case .mirror: return entry.source == .mirror
        case .errors: return entry.level == .error || entry.level == .warning
        }
    }
}

public struct ConsoleTabView: View {
    @Bindable var supervisor: EngineSupervisor
    @State private var selectedPill: ConsoleFilterPill = .all
    @State private var searchQuery: String = ""
    @State private var autoscrollEnabled: Bool = true
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    public init(supervisor: EngineSupervisor) {
        self.supervisor = supervisor
    }

    private var lang: AppLanguage { supervisor.language }

    private var errorCount: Int {
        supervisor.consoleLogs.filter { $0.level == .error || $0.level == .warning }.count
    }

    private var normalizedQuery: String {
        searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private var filteredEntries: [ConsoleLogEntry] {
        supervisor.consoleLogs.filter { entry in
            guard selectedPill.matches(entry) else { return false }
            if normalizedQuery.isEmpty { return true }
            return entry.message.lowercased().contains(normalizedQuery)
                || badgeTag(for: entry).lowercased().contains(normalizedQuery)
        }
    }

    private func pillTitle(_ pill: ConsoleFilterPill) -> String {
        switch (pill, lang) {
        case (.all, .ru): return "Все"
        case (.all, .en): return "All"
        case (.agent, .ru): return "Агент"
        case (.agent, .en): return "Agent"
        case (.models, .ru): return "Модели"
        case (.models, .en): return "Models"
        case (.mirror, .ru): return "Трансляция"
        case (.mirror, .en): return "Stream"
        case (.errors, .ru): return "Ошибки (\(errorCount))"
        case (.errors, .en): return "Errors (\(errorCount))"
        }
    }

    private static let timeFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "HH:mm:ss.SSS"
        return df
    }()

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // 1. Search Input + Subsystem Filter Capsules (1:1 Figma Screen 06)
            HStack(spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.tertiary)

                    TextField(
                        L10n.tr(lang, ru: "Фильтр по шагу или модели…", en: "Filter by step or model…"),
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
                    ForEach(ConsoleFilterPill.allCases) { pill in
                        let active = (selectedPill == pill)
                        Button {
                            withAnimation(.interactiveSpring(response: 0.24, dampingFraction: 0.86)) {
                                selectedPill = pill
                            }
                        } label: {
                            Text(pillTitle(pill))
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(active ? MarkovPalette.indigo : .secondary)
                                .padding(.horizontal, 10)
                                .frame(height: 28)
                                .background(
                                    active ? MarkovPalette.indigoTint : MarkovPalette.badgeNeutralFill,
                                    in: Capsule()
                                )
                                .overlay(
                                    Capsule().strokeBorder(
                                        active ? MarkovPalette.indigoFill : MarkovPalette.cardBorder,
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

            // 2. Autoscroll Switch + Clear & Blue Export Diagnostics Buttons
            HStack(alignment: .center, spacing: 12) {
                HStack(spacing: 8) {
                    MarkovGlassSwitch(isOn: $autoscrollEnabled)

                    Text(
                        L10n.tr(
                            lang,
                            ru: "Автопрокрутка потока в реальном времени",
                            en: "Live stream autoscroll"
                        )
                    )
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.secondary)
                }

                Spacer()

                HStack(spacing: 8) {
                    MarkovCapsuleButton(
                        L10n.tr(lang, ru: "Очистить", en: "Clear"),
                        role: .regular
                    ) {
                        supervisor.clearLogs()
                    }

                    MarkovCapsuleButton(
                        L10n.tr(lang, ru: "Выгрузить диагностику…", en: "Export Diagnostics…"),
                        role: .blueAction
                    ) {
                        supervisor.exportDiagnosticsToFile(entries: filteredEntries)
                    }
                }
            }

            // 3. Structured Monospace Event Stream Card (`r=12`, inner rows `r=6`)
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 4) {
                        if filteredEntries.isEmpty {
                            Text(
                                L10n.tr(
                                    lang,
                                    ru: "По выбранному фильтру событий не найдено.",
                                    en: "No log events match the active filter."
                                )
                            )
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .padding(10)
                        } else {
                            ForEach(filteredEntries) { entry in
                                HStack(alignment: .center, spacing: 8) {
                                    Text(Self.timeFormatter.string(from: entry.timestamp))
                                        .font(.system(size: 10.5, design: .monospaced))
                                        .foregroundStyle(.tertiary)

                                    let style = badgeStyle(for: entry)
                                    Text(badgeTag(for: entry))
                                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                        .foregroundStyle(style.text)
                                        .frame(width: 58, height: 18)
                                        .background(
                                            style.fill,
                                            in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        )

                                    Text(entry.message)
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundStyle(entry.level == .error ? MarkovPalette.dangerText : .primary)
                                        .textSelection(.enabled)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 6)
                                .background(
                                    MarkovPalette.inputFieldFill,
                                    in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                                )
                                .id(entry.id)
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(
                    reduceTransparency ? Color(nsColor: .controlBackgroundColor) : MarkovPalette.groupedCardFill,
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(MarkovPalette.cardBorder, lineWidth: 0.75)
                )
                .onChange(of: supervisor.consoleLogs.count) { _, _ in
                    guard autoscrollEnabled, let last = filteredEntries.last else { return }
                    withAnimation(.easeOut(duration: 0.16)) {
                        proxy.scrollTo(last.id, anchor: .bottom)
                    }
                }
            }

            // 4. Console Telemetry Footer
            HStack(spacing: 12) {
                Text(
                    L10n.tr(
                        lang,
                        ru: "Кольцевой буфер: \(supervisor.consoleLogs.count) событий · \(errorCount) ошибок · все \(supervisor.modelManager.installedFilesBySpecID.count) моделей локальны",
                        en: "Ring buffer: \(supervisor.consoleLogs.count) events · \(errorCount) errors · \(supervisor.modelManager.installedFilesBySpecID.count) local models"
                    )
                )
                .font(.system(size: 11))
                .foregroundStyle(.secondary)

                Spacer()

                Text(
                    L10n.tr(
                        lang,
                        ru: "Целевое время шага: ≤ 1.0 сек",
                        en: "Target step latency: ≤ 1.0 s"
                    )
                )
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(MarkovPalette.successText)
            }
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 18)
    }

    private func badgeTag(for entry: ConsoleLogEntry) -> String {
        switch (entry.source, lang) {
        case (.system, .ru): return "ШИНА"
        case (.system, .en): return "BUS"
        case (.agent, .ru): return "ПЛАН"
        case (.agent, .en): return "PLAN"
        case (.llama, .ru): return "МОДЕЛЬ"
        case (.llama, .en): return "METAL"
        case (.mirror, .ru): return "ЭФИР"
        case (.mirror, .en): return "STREAM"
        }
    }

    private func badgeStyle(for entry: ConsoleLogEntry) -> (fill: Color, text: Color) {
        if entry.level == .error {
            return (MarkovPalette.red.opacity(0.18), MarkovPalette.dangerText)
        }
        switch entry.source {
        case .system:
            return (MarkovPalette.blueTint, MarkovPalette.blueText)
        case .agent, .llama:
            return (MarkovPalette.indigoTint, MarkovPalette.indigo)
        case .mirror:
            return (MarkovPalette.successTint, MarkovPalette.successText)
        }
    }
}
