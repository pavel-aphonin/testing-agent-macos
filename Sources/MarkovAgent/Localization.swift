import Foundation

public enum AppLanguage: String, CaseIterable, Identifiable, Sendable {
    case ru = "RU"
    case en = "EN"

    public var id: String { rawValue }

    public var displayTitle: String {
        switch self {
        case .ru: return "Русский (RU)"
        case .en: return "English (EN)"
        }
    }
}

public enum AgentProfile: String, CaseIterable, Identifiable, Codable, Sendable {
    case coreOnly = "core_only"
    case compactAI = "compact_ai"
    case fullAI = "full_ai"

    public var id: String { rawValue }

    public func title(_ lang: AppLanguage) -> String {
        switch (self, lang) {
        case (.coreOnly, .ru): return "Только ядро"
        case (.coreOnly, .en): return "Core Only"
        case (.compactAI, .ru): return "Компактный ИИ"
        case (.compactAI, .en): return "Compact AI"
        case (.fullAI, .ru): return "Полный ИИ · 13 ролей"
        case (.fullAI, .en): return "Full AI · 13 Roles"
        }
    }

    public func shortTitle(_ lang: AppLanguage) -> String {
        switch (self, lang) {
        case (.coreOnly, .ru): return "Только ядро"
        case (.coreOnly, .en): return "Core Only"
        case (.compactAI, .ru): return "Компактный ИИ"
        case (.compactAI, .en): return "Compact AI"
        case (.fullAI, .ru): return "Полный ИИ · 13 ролей"
        case (.fullAI, .en): return "Full AI · 13 Roles"
        }
    }

    public func pillTitle(_ lang: AppLanguage) -> String {
        switch (self, lang) {
        case (.coreOnly, .ru): return "Только ядро · 16+ ГБ"
        case (.coreOnly, .en): return "Core Only · 16+ GB"
        case (.compactAI, .ru): return "Компактный ИИ"
        case (.compactAI, .en): return "Compact AI"
        case (.fullAI, .ru): return "Полный ИИ · 13 ролей"
        case (.fullAI, .en): return "Full AI · 13 Roles"
        }
    }

    public func ramTierSubtitle(_ lang: AppLanguage) -> String {
        switch (self, lang) {
        case (.coreOnly, .ru): return "От 16 ГБ памяти"
        case (.coreOnly, .en): return "16+ GB Memory"
        case (.compactAI, .ru): return "16–24 ГБ памяти"
        case (.compactAI, .en): return "16–24 GB Memory"
        case (.fullAI, .ru): return "36+ ГБ памяти"
        case (.fullAI, .en): return "36+ GB Memory"
        }
    }

    public func badgeText(_ lang: AppLanguage) -> String {
        switch (self, lang) {
        case (.coreOnly, .ru):
            return "0 ГБ моделей · < 300 МБ ОЗУ"
        case (.coreOnly, .en):
            return "0 GB Models · < 300 MB RAM"
        case (.compactAI, .ru):
            return "Gemma 4 E4B · 6.1 ГБ"
        case (.compactAI, .en):
            return "Gemma 4 E4B · 6.1 GB"
        case (.fullAI, .ru):
            return "11 моделей ИИ · ~24 ГБ"
        case (.fullAI, .en):
            return "11 AI Models · ~24 GB"
        }
    }

    public func detailDescription(_ lang: AppLanguage) -> String {
        switch (self, lang) {
        case (.coreOnly, .ru):
            return "Быстрый алгоритмический движок и автосценарии без загрузки нейросетей и без нагрузки на память."
        case (.coreOnly, .en):
            return "Fast algorithmic exploration engine and automated scenarios with zero neural network downloads."
        case (.compactAI, .ru):
            return "Гибридное и визуальное исследование экранов на мультимодальной модели Gemma 4 E4B (Apple Metal)."
        case (.compactAI, .en):
            return "Hybrid and visual screen exploration powered by multimodal Gemma 4 E4B on Apple Metal."
        case (.fullAI, .ru):
            return "Локальные модели ИИ (Apple Metal) для 13 специализированных ролей: Gemma 4, Ministral 3, Shieldstral, Granite 4.1 и Nomic."
        case (.fullAI, .en):
            return "Local AI models on Apple Metal across 13 specialized roles: Gemma 4, Ministral 3, Shieldstral, Granite 4.1, and Nomic."
        }
    }

    public var symbolName: String {
        switch self {
        case .coreOnly: return "bolt.horizontal.circle"
        case .compactAI: return "sparkles"
        case .fullAI: return "cpu"
        }
    }

    public var requiresLLM: Bool {
        self != .coreOnly
    }
}

public enum ControlTab: String, CaseIterable, Identifiable, Sendable {
    case connection
    case models
    case devices
    case console

    public var id: String { rawValue }

    public func title(_ lang: AppLanguage) -> String {
        switch (self, lang) {
        case (.connection, .ru): return "Подключение"
        case (.connection, .en): return "Connection"
        case (.models, .ru): return "Режим и модели"
        case (.models, .en): return "Mode & Models"
        case (.devices, .ru): return "Симуляторы"
        case (.devices, .en): return "Simulators"
        case (.console, .ru): return "Журнал событий"
        case (.console, .en): return "Event Log"
        }
    }

    public func windowTitle(_ lang: AppLanguage) -> String {
        switch (self, lang) {
        case (.devices, .ru): return "Симуляторы и эмуляторы"
        case (.devices, .en): return "Simulators & Emulators"
        default: return title(lang)
        }
    }

    public var symbolName: String {
        switch self {
        case .connection: return "arrow.left.arrow.right"
        case .models: return "cpu"
        case .devices: return "iphone"
        case .console: return "terminal"
        }
    }
}

public struct L10n {
    public static func tr(_ lang: AppLanguage, ru: String, en: String) -> String {
        lang == .ru ? ru : en
    }
}
