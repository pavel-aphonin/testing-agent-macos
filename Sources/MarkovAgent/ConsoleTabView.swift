import SwiftUI

private enum ConsoleFilterPill: String, CaseIterable, Identifiable {
    case all
    case agent
    case models
    case mirror
    case errors

    var id: String { rawValue }

    func title(_ lang: AppLanguage) -> String {
        switch (self, lang) {
        case (.all, .ru): return "Все"
        case (.all, .en): return "All"
        case (.agent, .ru): return "Агент"
        case (.agent, .en): return "Agent"
        case (.models, .ru): return "Модели"
        case (.models, .en): return "Models"
        case (.mirror, .ru): return "Трансляция"
        case (.mirror, .en): return "Stream"
        case (.errors, .ru): return "Ошибки"
        case (.errors, .en): return "Errors"
        }
    }

    func matches(_ entry: ConsoleLogEntry) -> Bool {
        switch self {
        case .all:
            return true
        case .agent:
            return entry.source == .agent || entry.source == .system
        case .models:
            return entry.source == .llama
        case .mirror:
            return entry.source == .mirror
        case .errors:
            return entry.level == .error || entry.level == .warning
        }
    }
}

public struct ConsoleTabView: View {
    @Bindable var supervisor: EngineSupervisor
    @State private var selectedPill: ConsoleFilterPill = .all
    @State private var searchQuery: String = ""
    @State private var pauseAutoscroll: Bool = false
    @State private var copiedFeedback: Bool = false

    public init(supervisor: EngineSupervisor) {
        self.supervisor = supervisor
    }

    private var lang: AppLanguage { supervisor.language }

    private var normalizedQuery: String {
        searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private var filteredEntries: [ConsoleLogEntry] {
        supervisor.consoleLogs.filter { entry in
            guard selectedPill.matches(entry) else { return false }
            if normalizedQuery.isEmpty {
                return true
            }
            return entry.message.lowercased().contains(normalizedQuery)
                || entry.source.localizedTitle(lang).lowercased().contains(normalizedQuery)
        }
    }

    public var body: some View {
        GlassEffectContainer(spacing: 12) {
            VStack(alignment: .leading, spacing: 12) {
                // Row 1: Search Field + Source/Level Filter Pills
                HStack(spacing: 8) {
                    HStack(spacing: 7) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)

                        TextField(
                            L10n.tr(lang, ru: "Поиск по событиям…", en: "Search events…"),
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
                            .accessibilityLabel(L10n.tr(lang, ru: "Очистить поиск", en: "Clear search"))
                        }
                    }
                    .padding(.horizontal, 10)
                    .frame(width: 210, height: 30)
                    .background {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color(nsColor: .textBackgroundColor))
                            .overlay {
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .strokeBorder(Color(nsColor: .separatorColor), lineWidth: 1)
                            }
                    }

                    ForEach(ConsoleFilterPill.allCases) { pill in
                        filterPillButton(pill)
                    }

                    Spacer()
                }

                // Row 2: Autoscroll Toggle + Diagnostics Export / Copy / Clear
                HStack(spacing: 8) {
                    Button {
                        pauseAutoscroll.toggle()
                    } label: {
                        Label(
                            pauseAutoscroll
                                ? L10n.tr(lang, ru: "Автопрокрутка на паузе", en: "Autoscroll Paused")
                                : L10n.tr(lang, ru: "Автопрокрутка", en: "Autoscroll"),
                            systemImage: pauseAutoscroll ? "pause.circle.fill" : "arrow.down.to.line.circle"
                        )
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(pauseAutoscroll ? MarkovPalette.amber : .primary)
                        .frame(minHeight: 28)
                    }
                    .buttonStyle(.glass)
                    .accessibilityLabel(
                        pauseAutoscroll
                            ? L10n.tr(lang, ru: "Возобновить автопрокрутку журнала", en: "Resume log autoscroll")
                            : L10n.tr(lang, ru: "Приостановить автопрокрутку журнала", en: "Pause log autoscroll")
                    )

                    Text(
                        L10n.tr(
                            lang,
                            ru: "Записей: \(filteredEntries.count)",
                            en: "Entries: \(filteredEntries.count)"
                        )
                    )
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)

                    Spacer()

                    Button {
                        supervisor.exportDiagnosticsToFile(entries: filteredEntries)
                    } label: {
                        Label(
                            L10n.tr(lang, ru: "Выгрузить диагностику…", en: "Export Diagnostics…"),
                            systemImage: "square.and.arrow.up"
                        )
                        .font(.system(size: 12, weight: .medium))
                        .frame(minHeight: 28)
                    }
                    .buttonStyle(.glass)
                    .accessibilityLabel(L10n.tr(lang, ru: "Выгрузить диагностический журнал в файл", en: "Export diagnostics log to file"))

                    Button {
                        supervisor.copyLogsToClipboard(entries: filteredEntries)
                        copiedFeedback = true
                        Task {
                            try? await Task.sleep(for: .seconds(1.5))
                            copiedFeedback = false
                        }
                    } label: {
                        Label(
                            copiedFeedback
                                ? L10n.tr(lang, ru: "Скопировано", en: "Copied")
                                : L10n.tr(lang, ru: "Копировать", en: "Copy"),
                            systemImage: copiedFeedback ? "checkmark" : "doc.on.doc"
                        )
                        .font(.system(size: 12, weight: .medium))
                        .frame(minHeight: 28)
                    }
                    .buttonStyle(.glass)

                    Button {
                        supervisor.clearLogs()
                    } label: {
                        Label(
                            L10n.tr(lang, ru: "Очистить", en: "Clear"),
                            systemImage: "trash"
                        )
                        .font(.system(size: 12, weight: .medium))
                        .frame(minHeight: 28)
                    }
                    .buttonStyle(.glass)
                }

                // Monospaced Glass Event Stream
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 6) {
                            if filteredEntries.isEmpty {
                                Text(
                                    normalizedQuery.isEmpty && selectedPill == .all
                                        ? L10n.tr(
                                            lang,
                                            ru: "Журнал событий пуст. Запустите Марков Агент для просмотра шагов прогона, статуса моделей и трансляции.",
                                            en: "Event log is empty. Start Markov Agent to view live test steps, model status, and video stream events."
                                        )
                                        : L10n.tr(
                                            lang,
                                            ru: "По выбранному фильтру или поисковому запросу событий нет.",
                                            en: "No events match the active filter or search query."
                                        )
                                )
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                                .padding(14)
                            } else {
                                ForEach(filteredEntries) { entry in
                                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                                        Text(entry.timestamp.formatted(date: .omitted, time: .standard))
                                            .font(.system(size: 11, design: .monospaced))
                                            .foregroundStyle(.secondary)

                                        Text(entry.source.localizedTitle(lang))
                                            .font(.system(size: 10.5, weight: .semibold))
                                            .foregroundStyle(sourceColor(entry.source))
                                            .frame(width: 76, alignment: .leading)

                                        Text(entry.message)
                                            .font(.system(size: 11.5, design: .monospaced))
                                            .foregroundStyle(levelColor(entry.level))
                                            .textSelection(.enabled)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                    }
                                    .id(entry.id)
                                }
                            }
                        }
                        .padding(14)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .markovGlassCard(cornerRadius: 16)
                    .onChange(of: supervisor.consoleLogs.count) { _, _ in
                        guard !pauseAutoscroll, let last = filteredEntries.last else { return }
                        withAnimation(.easeOut(duration: 0.16)) {
                            proxy.scrollTo(last.id, anchor: .bottom)
                        }
                    }
                }
            }
            .padding(20)
        }
    }

    private func filterPillButton(_ pill: ConsoleFilterPill) -> some View {
        let active = selectedPill == pill
        let tintColor: Color = (pill == .errors) ? MarkovPalette.red : MarkovPalette.blue
        return Button {
            withAnimation(.interactiveSpring(response: 0.24, dampingFraction: 0.86)) {
                selectedPill = pill
            }
        } label: {
            Text(pill.title(lang))
                .font(.system(size: 11.5, weight: active ? .semibold : .medium))
                .foregroundStyle(active && pill == .errors ? MarkovPalette.red : .primary)
                .padding(.horizontal, 11)
                .frame(minHeight: 28)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .markovGlassCapsule(
            tint: active ? tintColor.opacity(0.18) : nil,
            interactive: true
        )
        .focusable()
        .focusEffect(cornerRadius: 14)
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    private func sourceColor(_ source: ConsoleLogEntry.Source) -> Color {
        switch source {
        case .system: return MarkovPalette.blue
        case .agent: return MarkovPalette.indigo
        case .llama: return MarkovPalette.amber
        case .mirror: return MarkovPalette.emerald
        }
    }

    private func levelColor(_ level: ConsoleLogEntry.Level) -> Color {
        switch level {
        case .info: return .primary
        case .success: return MarkovPalette.emerald
        case .warning: return MarkovPalette.amber
        case .error: return MarkovPalette.red
        }
    }
}
