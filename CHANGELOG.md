# Changelog

All notable changes to **nexdev_scalemenu** are documented here.
This project follows [Semantic Versioning](https://semver.org/).

## v1.0.4

### Fixed
- **Localization actually works now.** The menu fetched the locale but never rendered it —
  every label was hardcoded English, so switching languages did nothing. All UI text,
  preset names, build descriptors and notifications now come from `locales/<code>.json`,
  with English fallbacks so partial translations never show blanks.
- Locale delivery no longer races the NUI page load; the menu re-fetches its config
  (including fresh slider values) every time it opens.

### Changed
- **Language selection simplified.** `config.lua` now takes a plain code:
  `locale = "en"` instead of `locale = LoadLocale("en")`. The old style keeps working.
- Locale files rewritten with the full key set (`en`, `es`).
- `ui.title` / `ui.subtitle` in `config.lua` now default to the locale's `title` /
  `subtitle` strings — set them only to override the translation.

### Notes
- If you customized `config.lua`, switch `locale = LoadLocale("xx")` to `locale = "xx"`
  (optional — both forms work).

## v1.0.3

### Fixed
- **Teleporting on Roofs while walking into shadows / under objects.**
- **Scale Sync**
- **Hitboxes match your size better.** Shorter and taller presets stay easier to hit
  without the collision box feeling wildly off.

### Changed
- **Discord bot token moved to `server.cfg` ** Add
  `set nexdev_scalemenu_discord_bot_token "token"`
  
## v1.0.2

### Fixed
- **Scaling no longer affects the wrong player.** A scaled player who was outside your
  streaming scope resolved to `GetPlayerPed(-1)`, which returns your *own* ped — so
  shrinking yourself (or anyone going out of range) could resize the wrong character,
  and the per-frame loop kept re-applying it. Target peds are now resolved from the
  server id on every frame, so a scale only ever lands on the player it belongs to —
  and on nobody while they're out of scope.

> Update note: this is a client-side fix, so **every player must update the resource**.
> An out-of-date client can still mis-apply scales on its own screen.

## v1.0.1

### Added
- NEX version-check notifier in the server console (compares the local version against
  the published release).

## v1.0.0

- Initial release.
