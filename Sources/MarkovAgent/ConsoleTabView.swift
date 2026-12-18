import SwiftUI

public struct ConsoleTabView: View {
    @Bindable var supervisor: EngineSupervisor
    @State private var selectedSourceFilter: ConsoleLogEntry.Source? = nil
    @State private var copiedFeedback: Bool = false

    public init(supervisor: EngineSupervisor) {
        self.supervisor = supervisor
    }

    private var lang: AppLanguage { supervisor.language }

    private var filteredEntries: [ConsoleLogEntry] {
        guard let filter = selectedSourceFilter else {
            return supervisor.consoleLogs
        }
        return supervisor.consoleLogs.filter { $0.source == filter }
    }

    public var body: some View {
        GlassEffectContainer(spacing: 12) {
            VStack(alignment: .leading, spacing: 12) {
                // Toolbar
                HStack(spacing: 8) {
                    filterButton(title: L10n.tr(lang, ru: "Все", en: "All"), source: nil)
                    filterButton(title: "AGENT", source: .agent)
                    filterButton(title: "LLM", source: .llama)
                    filterButton(title: "MIRROR", source: .mirror)
                    filterButton(title: "SYS", source: .system)

                    Spacer()

                    Button {
                        supervisor.copyLogsToClipboard()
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
                    }
                    .buttonStyle(.glass)
                }

                // Monospaced Glass Log Stream
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 6) {
                            if filteredEntries.isEmpty {
                                Text(
                                    L10n.tr(
                                        lang,
                                        ru: "Журнал пуст. Запустите агент для просмотра JSON-событий explorer.mac_agent и статуса llama-server.",
                                        en: "Console is empty. Start the engine to stream JSON events from explorer.mac_agent and llama-server."
                                    )
                                )
                                .font(.system(size: 12, design: .monospaced))
                                .foregroundStyle(.secondary)
                                .padding(12)
                            } else {
                                ForEach(filteredEntries) { entry in
                                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                                        Text(entry.timestamp.formatted(date: .omitted, time: .standard))
                                            .font(.system(size: 11, design: .monospaced))
                                            .foregroundStyle(.secondary)

                                        Text(entry.source.rawValue)
                                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                                            .foregroundStyle(sourceColor(entry.source))
                                            .frame(width: 48, alignment: .leading)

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
                    .glassEffect(
                        .regular,
                        in: RoundedRectangle(cornerRadius: 20, style: .continuous)
                    )
                    .onChange(of: supervisor.consoleLogs.count) { _, _ in
                        if let last = filteredEntries.last {
                            withAnimation(.easeOut(duration: 0.18)) {
                                proxy.scrollTo(last.id, anchor: .bottom)
                            }
                        }
                    }
                }
            }
            .padding(20)
        }
    }

    private func filterButton(title: String, source: ConsoleLogEntry.Source?) -> some View {
        let active = selectedSourceFilter == source
        return Button {
            withAnimation(.interactiveSpring(response: 0.28, dampingFraction: 0.82)) {
                selectedSourceFilter = source
            }
        } label: {
            Text(title)
                .font(.system(size: 11.5, weight: active ? .bold : .medium, design: .monospaced))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
        }
        .buttonStyle(.plain)
        .glassEffect(
            active
                ? .regular.tint(MarkovPalette.red.opacity(0.2)).interactive()
                : .regular.interactive(),
            in: Capsule()
        )
    }

    private func sourceColor(_ source: ConsoleLogEntry.Source) -> Color {
        switch source {
        case .system: return MarkovPalette.cyan
        case .agent: return MarkovPalette.red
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
