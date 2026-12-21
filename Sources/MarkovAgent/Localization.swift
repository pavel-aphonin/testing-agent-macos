import Foundation

public enum AppLanguage: String, CaseIterable, Identifiable, Sendable {
    case ru = "RU"
    case en = "EN"

    public var id: String { rawValue }

    public var displayTitle: String {
        switch self {
        case .ru: return "Русский"
        case .en: return "English"
        }
    }
}

public enum AppAppearanceMode: String, CaseIterable, Identifiable, Sendable {
    case system = "system"
    case light = "light"
    case dark = "dark"

    public var id: String { rawValue }

    public func title(_ lang: AppLanguage) -> String {
        switch (self, lang) {
        case (.system, .ru): return "Системное"
        case (.system, .en): return "System"
        case (.light, .ru): return "Светлое"
        case (.light, .en): return "Light"
        case (.dark, .ru): return "Тёмное"
        case (.dark, .en): return "Dark"
        }
    }

    public var next: AppAppearanceMode {
        switch self {
        case .system: return .light
        case .light: return .dark
        case .dark: return .system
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
        case (.compactAI, .ru): return "Компактный AI"
        case (.compactAI, .en): return "Compact AI"
        case (.fullAI, .ru): return "Только AI"
        case (.fullAI, .en): return "AI Only"
        }
    }

    public func shortTitle(_ lang: AppLanguage) -> String {
        switch (self, lang) {
        case (.coreOnly, .ru): return "Только ядро"
        case (.coreOnly, .en): return "Core Only"
        case (.compactAI, .ru): return "Компактный AI"
        case (.compactAI, .en): return "Compact AI"
        case (.fullAI, .ru): return "Только AI"
        case (.fullAI, .en): return "AI Only"
        }
    }

    public func compactSegmentTitle(_ lang: AppLanguage) -> String {
        switch (self, lang) {
        case (.coreOnly, .ru): return "Ядро"
        case (.coreOnly, .en): return "Core"
        case (.compactAI, .ru): return "Компактный"
        case (.compactAI, .en): return "Compact"
        case (.fullAI, .ru): return "Только AI"
        case (.fullAI, .en): return "AI Only"
        }
    }

    public func pillTitle(_ lang: AppLanguage) -> String {
        switch (self, lang) {
        case (.coreOnly, .ru): return "Только ядро · 16+ ГБ"
        case (.coreOnly, .en): return "Core Only · 16+ GB"
        case (.compactAI, .ru): return "Компактный AI"
        case (.compactAI, .en): return "Compact AI"
        case (.fullAI, .ru): return "Только AI · 13 ролей"
        case (.fullAI, .en): return "AI Only · 13 Roles"
        }
    }

    public func ramTierSubtitle(_ lang: AppLanguage) -> String {
        switch (self, lang) {
        case (.coreOnly, .ru): return "От 16 ГБ"
        case (.coreOnly, .en): return "From 16 GB"
        case (.compactAI, .ru): return "От 16 ГБ"
        case (.compactAI, .en): return "From 16 GB"
        case (.fullAI, .ru): return "От 36 ГБ"
        case (.fullAI, .en): return "From 36 GB"
        }
    }

    public func badgeText(_ lang: AppLanguage) -> String {
        switch (self, lang) {
        case (.coreOnly, .ru):
            return "До 300 МБ ОЗУ"
        case (.coreOnly, .en):
            return "Up to 300 MB RAM"
        case (.compactAI, .ru):
            return "6,1 ГБ на диске"
        case (.compactAI, .en):
            return "6.1 GB on disk"
        case (.fullAI, .ru):
            return "24,1 ГБ на диске"
        case (.fullAI, .en):
            return "24.1 GB on disk"
        }
    }

    public func detailDescription(_ lang: AppLanguage) -> String {
        switch (self, lang) {
        case (.coreOnly, .ru):
            return "Автосценарии без локальных моделей."
        case (.coreOnly, .en):
            return "Automated scenarios without local models."
        case (.compactAI, .ru):
            return "Gemma 4 для работы с экраном и текстом."
        case (.compactAI, .en):
            return "Gemma 4 for screen and text tasks."
        case (.fullAI, .ru):
            return "13 ролей для глубокого тестирования."
        case (.fullAI, .en):
            return "13 roles for deep exploration."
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

    public static func formatDecimal(_ value: Double, decimals: Int = 1, lang: AppLanguage) -> String {
        let str = String(format: "%.\(decimals)f", value)
        return lang == .ru ? str.replacingOccurrences(of: ".", with: ",") : str
    }

    public static func pluralRU(_ count: Int, one: String, few: String, many: String) -> String {
        let n = abs(count) % 100
        let n1 = n % 10
        if n > 10 && n < 20 { return "\(count) \(many)" }
        if n1 > 1 && n1 < 5 { return "\(count) \(few)" }
        if n1 == 1 { return "\(count) \(one)" }
        return "\(count) \(many)"
    }
}
