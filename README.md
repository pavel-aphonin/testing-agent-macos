# Марков Агент (`MarkovAgent.app`, v0.16.1)

Ультралёгкий нативный macOS 27.3 клиент и Menu Bar агент на **Swift 6.4 / SwiftUI Liquid Glass** (`< 1.5 МБ` бинарник, 0 сторонних зависимостей, без Electron, Docker и Redis).

## Ключевые возможности

- **macOS 27.3 Liquid Glass UI**: Двойная сцена (`MenuBarExtra` `360×440` + Центр управления `Window("Марков Агент")`) на нативных API `GlassEffectContainer`, `.glassEffect(.regular, in: ...)`, `.buttonStyle(.glass)` / `.buttonStyle(.glassProminent)` и `.containerBackground(.ultraThinMaterial, for: .window)`, мгновенное переключение `RU / EN`.
- **Сопряжение в 1 клик (`markov://`)**: Обработка ссылок `markov://connect?server=...&token=mkv_live_...&name=...&workspace=...` с сохранением токена в **macOS Keychain** (`Security.framework`) и живой проверкой `POST /api/internal/runs/heartbeat`.
- **Три аппаратных профиля (от базовых 16 ГБ Mac до 96+ ГБ станций)**:
  1. **Только ядро (`core_only`)** — `0 ГБ моделей · Мгновенный старт · < 300 МБ ОЗУ` (PUCT + Go-Explore + сценарии, скачивание моделей не требуется).
  2. **Компактный ИИ (`compact_ai`)** — `Gemma 4 E4B Q4_K_M + mmproj (~5.8 ГБ)` с докачиваемой загрузкой из HuggingFace.
  3. **Полный ИИ · 13 агентов (`full_ai`)** — полный стек из 11 западных моделей (`Google Gemma 4 E4B/E2B`, `Mistral Ministral 3 8B/3B`, `Shieldstral 1.0 3B`, `IBM Granite 4.1 3B`, `Nomic Embed v2`, `OmniParser v2`, `SigLIP 2`, `DeBERTa v3`, ~24 ГБ) для Mac от 36 ГБ объединённой памяти.
- **Локальные симуляторы и эмуляторы**: Автообнаружение iOS симуляторов (`xcrun simctl list devices available -j` со строгой изоляцией стендов `QA Еда` / `QA Food`), Android AVD и `SimMirror` (`ScreenCaptureKit` на `127.0.0.1:9999`).
- **Супервизор процессов (`EngineSupervisor`)**: Запуск `python3 -m explorer.mac_agent --json-events` с `TA_BUS_MODE=memory`, опциональный `llama-server` (`-ngl 99` Metal GPU) и `SimMirror`, живой JSON-журнал и чистое завершение дочерних процессов при выходе.

## Сборка и упаковка

```bash
bash scripts/build_app.sh
```

Артефакты сборки:
- `dist/MarkovAgent.app` (подписанный ad-hoc бандл с `AppIcon.icns` и схемой `markov://`)
- `dist/MarkovAgent-macos-arm64.zip` (готовый архив для дистрибуции)
