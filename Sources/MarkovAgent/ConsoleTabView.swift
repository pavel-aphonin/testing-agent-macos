import SwiftUI
import AppKit

private enum EventLogSegment: String, CaseIterable, Identifiable {
    case all
    case agent
    case models
    case stream
    case errors
    case warnings

    var id: String { rawValue }

    func matches(_ entry: ConsoleLogEntry) -> Bool {
        switch self {
        case .all:
            return true
        case .agent:
            return (entry.source == .agent || entry.source == .system) && entry.level != .error && entry.level != .warning
        case .models:
            return entry.source == .llama && entry.level != .error && entry.level != .warning
        case .stream:
            return entry.source == .mirror && entry.level != .error && entry.level != .warning
        case .errors:
            return entry.level == .error
        case .warnings:
            return entry.level == .warning
        }
    }
}

public struct ConsoleTabView: View {
    @Bindable var supervisor: EngineSupervisor
    @State private var selectedSegment: EventLogSegment = .all
    @State private var searchQuery: String = ""
    @State private var autoscrollEnabled: Bool = true
    @State private var inspectedEntry: ConsoleLogEntry? = nil
    @State private var showClearConfirmModal: Bool = false
    @State private var showExportPreviewModal: Bool = false

    public init(supervisor: EngineSupervisor) {
        self.supervisor = supervisor
    }

    private var lang: AppLanguage { supervisor.language }

    private var errorCount: Int {
        supervisor.consoleLogs.filter { $0.level == .error }.count
    }

    private var warningCount: Int {
        supervisor.consoleLogs.filter { $0.level == .warning }.count
    }

    private var normalizedQuery: String {
        searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private var filteredEntries: [ConsoleLogEntry] {
        supervisor.consoleLogs.filter { entry in
            guard selectedSegment.matches(entry) else { return false }
            if normalizedQuery.isEmpty { return true }
            return entry.message.lowercased().contains(normalizedQuery)
                || sourceDisplayLabel(for: entry).lowercased().contains(normalizedQuery)
        }
    }

    private func segmentLabel(_ seg: EventLogSegment) -> String {
        switch (seg, lang) {
        case (.all, .ru): return "Все"
        case (.all, .en): return "All"
        case (.agent, .ru): return "Агент"
        case (.agent, .en): return "Agent"
        case (.models, .ru): return "Модели"
        case (.models, .en): return "Models"
        case (.stream, .ru): return "Эфир"
        case (.stream, .en): return "Stream"
        case (.errors, .ru): return errorCount > 0 ? "Ошибки · \(errorCount)" : "Ошибки"
        case (.errors, .en): return errorCount > 0 ? "Errors · \(errorCount)" : "Errors"
        case (.warnings, .ru): return warningCount > 0 ? "Внимание · \(warningCount)" : "Внимание"
        case (.warnings, .en): return warningCount > 0 ? "Warnings · \(warningCount)" : "Warnings"
        }
    }

    private static let timeFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "HH:mm:ss"
        return df
    }()

    public var body: some View {
        ZStack {
            VStack(alignment: .leading, spacing: 12) {
                // 1. Search Box + `Автопрокрутка` Switch (`5.01`)
                HStack(spacing: 10) {
                    MarkovTextFieldBox(
                        L10n.tr(lang, ru: "Поиск по шагу, тексту или модели", en: "Search by step, text, or model"),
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

                    Text(L10n.tr(lang, ru: "Автопрокрутка", en: "Autoscroll"))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(MarkovPalette.ink)

                    MarkovGlassSwitch(isOn: $autoscrollEnabled)
                }
                .frame(height: 34)

                // 2. Full-Width 6-Segment Filter Bar (`Все` | `Агент` | `Модели` | `Эфир` | `Ошибки · 1` | `Внимание · 1`)
                MarkovSegmentedBar(
                    options: EventLogSegment.allCases,
                    selection: $selectedSegment,
                    fullWidth: true,
                    label: { segmentLabel($0) }
                )

                // 3. 3-Column Event Table Card (`Время` | `Источник` | `Сообщение`)
                MarkovCardSurface(horizontalPadding: 12, verticalPadding: 10) {
                    VStack(alignment: .leading, spacing: 0) {
                        // Column Header (`h=26pt`)
                        HStack(spacing: 10) {
                            Text(L10n.tr(lang, ru: "Время", en: "Time"))
                                .frame(width: 74, alignment: .leading)
                            Text(L10n.tr(lang, ru: "Источник", en: "Source"))
                                .frame(width: 90, alignment: .leading)
                            Text(L10n.tr(lang, ru: "Сообщение", en: "Message"))
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(MarkovPalette.sub)
                        .padding(.horizontal, 8)
                        .frame(height: 26)

                        MarkovHairlineDivider()

                        ScrollViewReader { proxy in
                            ScrollView {
                                LazyVStack(alignment: .leading, spacing: 1) {
                                    if filteredEntries.isEmpty {
                                        Text(
                                            supervisor.consoleLogs.isEmpty
                                                ? L10n.tr(lang, ru: "Журнал событий пуст.", en: "Event log is empty.")
                                                : L10n.tr(lang, ru: "По выбранному фильтру записей не найдено.", en: "No events match the active filter.")
                                        )
                                        .font(.system(size: 12))
                                        .foregroundStyle(MarkovPalette.sub)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 14)
                                    } else {
                                        ForEach(filteredEntries) { entry in
                                            EventTableRow(
                                                timeString: Self.timeFormatter.string(from: entry.timestamp),
                                                sourceString: sourceDisplayLabel(for: entry),
                                                sourceColor: sourceColor(for: entry),
                                                message: entry.message,
                                                isSelected: inspectedEntry?.id == entry.id
                                            ) {
                                                inspectedEntry = entry
                                            }
                                            .id(entry.id)
                                        }
                                    }
                                }
                                .padding(.top, 2)
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .onChange(of: supervisor.consoleLogs.count) { _, _ in
                                guard autoscrollEnabled, let last = filteredEntries.last else { return }
                                withAnimation(.easeOut(duration: 0.16)) {
                                    proxy.scrollTo(last.id, anchor: .bottom)
                                }
                            }
                        }
                    }
                }
                .frame(maxHeight: .infinity)

                // 4. Bottom Buffer Summary & Actions (`5.01`)
                HStack(spacing: 8) {
                    Text(bufferSummaryText)
                        .font(.system(size: 12))
                        .foregroundStyle(MarkovPalette.sub)

                    Spacer()

                    MarkovCapsuleButton(
                        L10n.tr(lang, ru: "Очистить весь журнал…", en: "Clear entire log…"),
                        role: .secondary,
                        isDisabled: supervisor.consoleLogs.isEmpty
                    ) {
                        showClearConfirmModal = true
                    }

                    MarkovCapsuleButton(
                        L10n.tr(lang, ru: "Сохранить журнал…", en: "Save log…"),
                        role: .primary,
                        isDisabled: filteredEntries.isEmpty
                    ) {
                        showExportPreviewModal = true
                    }
                }
                .frame(height: 32)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 18)

            // `5.10 Подробности записи` Modal
            if let entry = inspectedEntry {
                MarkovModalDialog(
                    title: L10n.tr(lang, ru: "Подробности записи", en: "Event Details"),
                    width: 416,
                    onDismiss: { inspectedEntry = nil }
                ) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("\(Self.timeFormatter.string(from: entry.timestamp)) · \(sourceDisplayLabel(for: entry))")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(MarkovPalette.sub)

                        Text(entry.message)
                            .font(.system(size: 13))
                            .foregroundStyle(MarkovPalette.ink)
                            .textSelection(.enabled)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                } actionsContent: {
                    MarkovCapsuleButton(L10n.tr(lang, ru: "Закрыть", en: "Close"), role: .secondary) {
                        inspectedEntry = nil
                    }
                    MarkovCapsuleButton(
                        L10n.tr(lang, ru: "Копировать запись", en: "Copy Entry"),
                        role: .primary
                    ) {
                        let line = "[\(Self.timeFormatter.string(from: entry.timestamp))] [\(sourceDisplayLabel(for: entry))] \(entry.message)"
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(line, forType: .string)
                        supervisor.flashFeedback(L10n.tr(lang, ru: "Запись скопирована", en: "Entry copied"))
                        inspectedEntry = nil
                    }
                }
            }

            // `5.17 Очистка журнала` Modal
            if showClearConfirmModal {
                MarkovModalDialog(
                    title: L10n.tr(lang, ru: "Очистить весь журнал?", en: "Clear Entire Event Log?"),
                    width: 384,
                    onDismiss: { showClearConfirmModal = false }
                ) {
                    Text(
                        L10n.tr(
                            lang,
                            ru: "Все \(supervisor.consoleLogs.count) событий из кольцевого буфера будут удалены из памяти окна.",
                            en: "All \(supervisor.consoleLogs.count) events in the ring buffer will be cleared."
                        )
                    )
                    .font(.system(size: 13))
                    .foregroundStyle(MarkovPalette.sub)
                    .fixedSize(horizontal: false, vertical: true)
                } actionsContent: {
                    MarkovCapsuleButton(L10n.tr(lang, ru: "Отмена", en: "Cancel"), role: .secondary) {
                        showClearConfirmModal = false
                    }
                    MarkovCapsuleButton(L10n.tr(lang, ru: "Очистить журнал", en: "Clear Log"), role: .delete) {
                        supervisor.clearLogs()
                        showClearConfirmModal = false
                    }
                }
            }

            // `5.13 Сохранить журнал?` Modal
            if showExportPreviewModal {
                let targetList = filteredEntries
                MarkovModalDialog(
                    title: L10n.tr(lang, ru: "Сохранить журнал?", en: "Save Event Log?"),
                    width: 416,
                    onDismiss: { showExportPreviewModal = false }
                ) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(
                            selectedSegment == .all && normalizedQuery.isEmpty
                                ? L10n.tr(
                                    lang,
                                    ru: "Все \(targetList.count) событий из кольцевого буфера.",
                                    en: "All \(targetList.count) events from the ring buffer."
                                )
                                : L10n.tr(
                                    lang,
                                    ru: "Выборка из \(targetList.count) событий по активному фильтру.",
                                    en: "Filtered selection of \(targetList.count) events."
                                )
                        )
                        .font(.system(size: 13))
                        .foregroundStyle(MarkovPalette.sub)

                        VStack(alignment: .leading, spacing: 5) {
                            ForEach(Array(targetList.suffix(2))) { sample in
                                Text("\(Self.timeFormatter.string(from: sample.timestamp))  \(sample.message)")
                                    .font(.system(size: 12))
                                    .foregroundStyle(MarkovPalette.ink)
                                    .lineLimit(1)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            MarkovPalette.field,
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(MarkovPalette.line, lineWidth: 1)
                        )

                        Text(
                            L10n.tr(
                                lang,
                                ru: "Скрыты ключи, адрес сервера и идентификаторы.",
                                en: "Access keys, server address, and identifiers are redacted."
                            )
                        )
                        .font(.system(size: 12))
                        .foregroundStyle(MarkovPalette.sub)
                    }
                } actionsContent: {
                    MarkovCapsuleButton(L10n.tr(lang, ru: "Отмена", en: "Cancel"), role: .secondary) {
                        showExportPreviewModal = false
                    }
                    MarkovCapsuleButton(L10n.tr(lang, ru: "Сохранить…", en: "Save…"), role: .primary) {
                        showExportPreviewModal = false
                        supervisor.exportDiagnosticsToFile(entries: targetList)
                    }
                }
            }
        }
    }

    private var bufferSummaryText: String {
        let total = supervisor.consoleLogs.count
        let evStr = L10n.pluralRU(total, one: "событие", few: "события", many: "событий")
        let errStr = L10n.pluralRU(errorCount, one: "ошибка", few: "ошибки", many: "ошибок")
        let warnStr = L10n.pluralRU(warningCount, one: "предупреждение", few: "предупреждения", many: "предупреждений")
        return L10n.tr(
            lang,
            ru: "\(evStr) · \(errStr) · \(warnStr)",
            en: "\(total) events · \(errorCount) errors · \(warningCount) warnings"
        )
    }

    private func sourceDisplayLabel(for entry: ConsoleLogEntry) -> String {
        if entry.level == .error {
            return L10n.tr(lang, ru: "Ошибка", en: "Error")
        }
        if entry.level == .warning {
            return L10n.tr(lang, ru: "Внимание", en: "Warning")
        }
        switch (entry.source, lang) {
        case (.system, .ru), (.agent, .ru): return "Агент"
        case (.system, .en), (.agent, .en): return "Agent"
        case (.llama, .ru): return "Модели"
        case (.llama, .en): return "Models"
        case (.mirror, .ru): return "Эфир"
        case (.mirror, .en): return "Stream"
        }
    }

    private func sourceColor(for entry: ConsoleLogEntry) -> Color {
        if entry.level == .error {
            return MarkovPalette.danger
        }
        if entry.level == .warning {
            return MarkovPalette.gold
        }
        switch entry.source {
        case .system, .agent:
            return MarkovPalette.blue
        case .llama:
            return MarkovPalette.indigo
        case .mirror:
            return MarkovPalette.green
        }
    }
}

private struct EventTableRow: View {
    let timeString: String
    let sourceString: String
    let sourceColor: Color
    let message: String
    let isSelected: Bool
    let action: () -> Void

    @State private var isHovered: Bool = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Text(timeString)
                    .font(.system(size: 12).monospacedDigit())
                    .foregroundStyle(MarkovPalette.sub)
                    .frame(width: 74, alignment: .leading)

                Text(sourceString)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(sourceColor)
                    .frame(width: 90, alignment: .leading)

                Text(message)
                    .font(.system(size: 12))
                    .foregroundStyle(MarkovPalette.ink)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 8)
            .frame(height: 31)
            .background {
                if isSelected || isHovered {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(MarkovPalette.active)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}
