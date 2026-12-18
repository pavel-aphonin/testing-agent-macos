import Foundation

public enum AppLanguage: String, CaseIterable, Sendable {
    case ru = "RU"
    case en = "EN"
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
        case (.fullAI, .ru): return "Полный ИИ · 13 агентов"
        case (.fullAI, .en): return "Full AI · 13 Agents"
        }
    }

    public func pillTitle(_ lang: AppLanguage) -> String {
        switch (self, lang) {
        case (.coreOnly, .ru): return "Только ядро · 16 ГБ"
        case (.coreOnly, .en): return "Core Only · 16 GB"
        case (.compactAI, .ru): return "Компактный ИИ"
        case (.compactAI, .en): return "Compact AI"
        case (.fullAI, .ru): return "Полный ИИ · 13 агентов"
        case (.fullAI, .en): return "Full AI · 13 Agents"
        }
    }

    public func ramTierSubtitle(_ lang: AppLanguage) -> String {
        switch (self, lang) {
        case (.coreOnly, .ru): return "Для Mac от 16 ГБ ОЗУ"
        case (.coreOnly, .en): return "For Macs with 16 GB+ RAM"
        case (.compactAI, .ru): return "16–24 ГБ объединённой памяти"
        case (.compactAI, .en): return "16–24 GB Unified Memory"
        case (.fullAI, .ru): return "36–96+ ГБ объединённой памяти"
        case (.fullAI, .en): return "36–96+ GB Unified Memory"
        }
    }

    public func badgeText(_ lang: AppLanguage) -> String {
        switch (self, lang) {
        case (.coreOnly, .ru):
            return "0 ГБ моделей · Мгновенный старт · < 300 МБ ОЗУ"
        case (.coreOnly, .en):
            return "0 GB Models · Instant Start · < 300 MB RAM"
        case (.compactAI, .ru):
            return "1 мультимодальная модель (Gemma 4 E4B) · ~5.8 ГБ"
        case (.compactAI, .en):
            return "1 Multimodal Model (Gemma 4 E4B) · ~5.8 GB"
        case (.fullAI, .ru):
            return "Полный конвейер 13 ролей · Gemma 4 + Ministral 3 + Granite 4.1 · ~24 ГБ"
        case (.fullAI, .en):
            return "Full 13-Role Pipeline · Gemma 4 + Ministral 3 + Granite 4.1 · ~24 GB"
        }
    }

    public func detailDescription(_ lang: AppLanguage) -> String {
        switch (self, lang) {
        case (.coreOnly, .ru):
            return "Работает быстрый алгоритмический движок PUCT + Go-Explore и выполнение детерминированных сценариев без загрузки нейросетей и без нагрузки на память — идеально для базовых Mac на 16 ГБ."
        case (.coreOnly, .en):
            return "Runs the fast algorithmic PUCT + Go-Explore engine and scenario execution with zero local LLM memory overhead — ideal for base 16 GB Macs."
        case (.compactAI, .ru):
            return "Загружается по запросу. Поддерживает гибридный и ИИ-режимы исследования экранов на Mac с 16–24 ГБ памяти благодаря компактной мультимодальной модели Gemma 4 E4B на Metal GPU."
        case (.compactAI, .en):
            return "Downloadable on demand. Enables Hybrid & AI visual screen exploration on 16–24 GB Macs powered by Gemma 4 E4B on Apple Metal GPU."
        case (.fullAI, .ru):
            return "Максимальная глубина автономного тестирования: полный конвейер из 13 ролей на западных моделях (Google Gemma 4, Mistral Ministral 3 и Shieldstral, IBM Granite 4.1, Nomic Embed v2)."
        case (.fullAI, .en):
            return "Maximum autonomous testing depth: full 13-role pipeline powered exclusively by Western models (Google Gemma 4, Mistral Ministral 3 & Shieldstral, IBM Granite 4.1, Nomic Embed v2)."
        }
    }

    public var symbolName: String {
        switch self {
        case .coreOnly: return "bolt.horizontal.circle.fill"
        case .compactAI: return "sparkles.rectangle.stack.fill"
        case .fullAI: return "brain.head.profile.fill"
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
        case (.devices, .ru): return "Устройства"
        case (.devices, .en): return "Devices"
        case (.console, .ru): return "Журнал"
        case (.console, .en): return "Console"
        }
    }

    public var symbolName: String {
        switch self {
        case .connection: return "link.icloud.fill"
        case .models: return "cpu.fill"
        case .devices: return "iphone.gen3"
        case .console: return "terminal.fill"
        }
    }
}

public struct L10n {
    public static func tr(_ lang: AppLanguage, ru: String, en: String) -> String {
        lang == .ru ? ru : en
    }
}
