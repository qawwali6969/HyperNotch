# HyperNotch

Source version: **1.8.1 (build 19)**. Published downloads are versioned separately.

A compact workspace above your Mac desktop: hold files, prepare context for an AI assistant, find recent snippets, run offline OCR, and see your AI limits at a glance.

[Download the latest published release](https://github.com/qawwali6969/HyperNotch/releases/latest) · [Project showcase](https://qawwali6969.github.io/HyperNotch/) · [Русский](#по-русски)

## Start here

1. Open HyperNotch and click the notch. **Orbital** is the refreshed default theme. Use **⌘K** in the panel to find commands, **⌘1–8** to change tabs, and **Esc** to go back. Pin the panel open when switching between apps.
2. Drop files onto **Shelf**. Use **Copy Context** to copy a local, bounded text packet. Review it before pasting it into another app.
3. Open **Clipboard** to find recent snippets or pause clipboard history for 15 minutes or until you resume it. **Shots** captures a selected area and recognizes text through Apple's on-device Vision API.
4. Use **AI Quota**, **Dev Tools**, **Web Apps**, or **Dashboard** for provider-reported limits, price estimates, pinned links, and local tools. If a provider does not report a reset time, HyperNotch does not guess it. Reset alerts are local notifications, not Calendar events.

OCR and context assembly run locally. Provider integrations and explicit Quick AI requests use the selected provider. A filter can catch common secret patterns but cannot guarantee that every sensitive value is detected. Check what you are about to share.

Manual Dashboard credentials belong to one profile and HTTPS origin. Reconnect older manual Dashboard sessions once; an old shared credential is not reused. Unauthenticated loopback dashboards can still use HTTP.

## Appearance

Open **Settings → Appearance** to switch between **Orbital** (default), **Monochrome**, and four new styles:

- **Redline**: warm charcoal, square pixels and a vermilion selection mark.
- **Blueprint**: blue-black surfaces and fine, cool outlines.
- **Acid**: compact type, angular strokes and a lime accent.
- **Matrix**: ivory dots, matte black and a small orange signal.

The full illustrations live in Appearance. Hover over a theme there to see it move. The working panel stays still when idle: empty views show a single task symbol, then get out of the way. On a populated Shelf, the first card is your first file. Counts and estimated text tokens share the header.

The selection stays on your Mac. Switching appearance does not change files, shortcuts, or provider settings. Decorative motion follows macOS **System Settings → Accessibility → Display → Reduce Motion**; the same controls remain available in the static version. See [skin design notes](docs/skin-design.md).

## Build and verify

- macOS 14 or later, with Xcode Command Line Tools.
- Run `./package.sh`, then open `build/HyperNotch.app`.
- Run `swift test` for code-level regression tests. [CI](https://github.com/qawwali6969/HyperNotch/actions) shows native build and check results for specific revisions.

**Updates:** the app checks the latest published GitHub Release, not commits to `main`. A new version in this repository will not appear under **Update** until a newer release and its matching ZIP have been published. See [Changelog](CHANGELOG.md).

## По-русски

HyperNotch держит над рабочим столом то, за чем не хочется открывать другое приложение: полку временных файлов, буфер, OCR, лимиты ИИ и ярлыки.

1. Нажми на вырез. Новый вид по умолчанию называется **Orbital**. В открытой панели **⌘K** ищет команды, **⌘1–8** переключает вкладки, **Esc** возвращает назад. Закрепи панель, если нужно переключаться между окнами.
2. Перетащи файлы на **Полку**. **Копировать контекст** собирает текстовый пакет локально. Перед вставкой его можно проверить.
3. Во вкладке **Буфер** можно найти недавний фрагмент или поставить историю на паузу на 15 минут или до ручного возобновления. **Снимки** распознают выделенную область через Apple Vision без отправки снимка.
4. **Квоты AI**, **Дев**, **Веб** и **Дашборд** показывают лимиты от провайдера, оценку стоимости и закреплённые инструменты. Если провайдер не передал время сброса, HyperNotch его не угадывает. Оповещение о сбросе остаётся локальным и не создаёт событие в календаре.

OCR и сборка контекста работают на Mac. Запросы Quick AI и данные внешних провайдеров идут в выбранный сервис. Фильтр распознаёт распространённые форматы ключей, но не заменяет проверку содержимого перед отправкой.

Старую ручную сессию Dashboard нужно подключить заново: данные входа относятся только к её профилю и HTTPS-адресу. Локальный Dashboard без авторизации может работать по HTTP.

**Темы:** в **Настройки → Оформление** можно выбрать Orbital, монохромный режим, пиксельный Redline, синий Blueprint, лаймовый Acid или точечный Matrix. Иллюстрации остались в галерее и оживают при наведении. На полке первым идёт файл, а количество файлов, изображений и оценка токенов вынесены в заголовок. Выбор сохраняется на Mac; файлы, команды и подключения не меняются. При включённом в macOS уменьшении движения декоративная анимация уступает место статичному рисунку.

**Сборка:** macOS 14+, Xcode Command Line Tools, `./package.sh`. Готовый бандл: `build/HyperNotch.app`.

**Обновления:** кнопка **Update** смотрит на опубликованный GitHub Release, а не на `main`. Мерж без публикации релиза не изменяет версию, которую видит установленное приложение.

[![Approximate README views](https://hits.sh/github.com/qawwali6969/HyperNotch.svg?style=flat-square&label=README%20views&color=69DFFB&labelColor=141C28)](https://hits.sh/github.com/qawwali6969/HyperNotch/)
