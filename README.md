# nexdev_scalemenu

A FiveM resource that lets players adjust their character's **height** and **build** in real-time through a modern NUI, with a cinematic camera, drag-to-rotate, presets, and a permissions stack covering ACE, identifier whitelist, and Discord roles.

The UI is **pre-built and shipped ready to use** — there is no build step, no Node/npm/Bun, no dependencies to install beyond `oxmysql`. Drop the folder in, ensure it, done.

## Features

- **Two-axis scaling** — independent `height` and `body` axes; width and depth scale with `body`, vertical with `height`.
- **Cinematic camera** — smooth fly-in / fly-out around the ped, vertical tracking that follows the height slider.
- **Drag-to-rotate** — click anywhere outside the menu and drag to spin the ped 360°.
- **Preset palette** — Child · Petite · Default · Athletic · Bodybuilder · Giant (fully configurable in `config.lua`).
- **Live preview** — sliders update the ped immediately; nothing persists until **Confirm**.
- **Multiplayer sync** — other players see your scale; new joiners get all current scales on connect.
- **Per-character persistence (MySQL)** — saved via `oxmysql` in the `nexdev_scalemenu` table (auto-created on first start). Keyed by your framework's character identifier (QBCore/Qbox `citizenid`, ESX `identifier`, license for standalone).
- **Tiered permissions** — disabled by default; when enabled, layered as `defaultPermissions → ACE → identifier whitelist → Discord roles`. Discord roles are looked up live via a bot token (5-minute cache per player).
- **Gender lock** — restrict to male / female / either.
- **Weapon block** — disables attack, aim, melee, and weapon-wheel controls while the menu is open.
- **Drag-and-drop** — single folder, single `ensure`, no build, no schema setup.

## Requirements

- FiveM server
- [`oxmysql`](https://overextended.dev/oxmysql) running before this resource
- (Optional) ESX / QBCore / Qbox — automatically detected; falls back to standalone

## Installation

1. Drop the `nexdev_scalemenu` folder into your `resources/` tree (any subfolder, e.g. `resources/[nex]/`).
2. In `server.cfg`, ensure it **after** `oxmysql` and your framework:
   ```cfg
   ensure oxmysql
   ensure qbx_core           # or es_extended / qb-core / nothing for standalone
   ensure nexdev_scalemenu
   ```
3. (Optional) Open `config.lua` and adjust ranges, presets, permissions, UI tokens.

That's it. The MySQL table is created automatically the first time the resource starts.

## Commands

| Command | Description |
| --- | --- |
| `/scale` | Open the menu for yourself |
| `/scale <id>` | Open the menu for another player (requires `openOther` permission) |
| `/resetscale` | Reset your scale to default |
| `/resetscale <id>` | Reset another player's scale (requires `resetOther` permission) |

Command names are configurable in `config.lua`.

## Configuration

`config.lua` returns a Lua table. All knobs in one place.

```lua
return {
    scaling = {
        height = { min = 0.25, max = 2.0 },   -- ped vertical scale range
        body   = { min = 0.75, max = 1.30 },  -- ped width/depth multiplier range
    },
    gender = { male = true, female = true },  -- restrict who can use the menu
    blockWeapons = true,                       -- disable weapons while open
    camera = {                                 -- cinematic camera tuning
        enabled = true,
        distance = 3.0,
        height = 0.4,
        lookAtHeight = 0.2,
        lookAtSide = 0.7,
        fov = 50.0,
        inDuration = 500,
        outDuration = 400,
    },
    permissions = {
        enabled = false,                       -- off by default — everyone can use it
        defaultPermissions = { openSelf = true, resetSelf = true, ... },
        ace = {
            ["nexdev_scalemenu.admin"] = { openOther = true, resetOther = true, ... },
        },
        whitelist = {
            -- ["license:abcdef..."] = { openSelf = true, ... },
        },
        discord = {
            enabled  = false,
            botToken = "",
            guildId  = "",
            cacheSeconds = 300,
            roles = {
                -- ["<discord-role-id>"] = { openSelf = true, openOther = true, ... },
            },
        },
    },
    ui = {
        title    = "Character Scale",
        subtitle = "Adjust your character's height and build",
        brand    = "#3ECBFF",
        panelBg  = "#0B0E13",
        surfaceBg = "#10141B",
        presets = {
            { name = "Default", height = 1.00, body = 1.00 },
            -- ...
        },
    },
}
```

### Granting admin via ACE

```cfg
add_ace group.admin nexdev_scalemenu.admin allow
```

### Granting via Discord role

1. Create a Discord application + bot at <https://discord.com/developers/applications>, copy the **Bot Token**.
2. Enable the **Server Members Intent** in the bot's settings.
3. Invite the bot to your guild with at least the *View Server Members* permission.
4. In `server.cfg` (not `config.lua` — keeps the token out of the resource folder):
   ```cfg
   set nexdev_scalemenu_discord_bot_token "your-bot-token-here"
   ```
5. In `config.lua`:
   ```lua
   discord = {
       enabled  = true,
       guildId  = "your-guild-id",
       roles = {
           ["123456789012345678"] = {
               openSelf  = true, openOther  = true,
               resetSelf = true, resetOther = true,
           },
       },
   },
   ```

## Localization

Locale strings live in `locales/<lang>.json`. To switch language, change one line in `config.lua`:

```lua
locale = "es",  -- en, es, or your own
```

To add a new language, drop `locales/<code>.json` in the folder with the same keys as `en.json` and set `locale` to its code.

Every user-facing string is covered: menu labels and buttons (`title`, `subtitle`, `height`, `build`, `body`, `scale`, `presets`, `reset`, `confirm`, `close`), units (`unit_cm`, `unit_lbs`, `unit_kg`), build descriptors (`build_skinny` … `build_heavy`), preset names (`preset_child` … `preset_giant`), and notifications (`not_allowed_gender`). Missing keys fall back to English, so partial locale files still work.

Custom presets defined in `config.lua` are translated when the locale has a matching `preset_<name>` key (name lowercased, spaces as underscores); otherwise the configured name is shown as-is. `ui.title` / `ui.subtitle` in `config.lua`, when set, override the locale's `title` / `subtitle`.

## Persistence (MySQL)

Stored in MySQL via `oxmysql`. The `nexdev_scalemenu` table is auto-created on first start:

```sql
CREATE TABLE `nexdev_scalemenu` (
    `identifier` VARCHAR(64) NOT NULL,
    `height`     DECIMAL(5,3) NOT NULL DEFAULT 1.000,
    `body`       DECIMAL(5,3) NOT NULL DEFAULT 1.000,
    `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (`identifier`)
);
```

- **Reads** on player join (`PlayerLoaded`) and on the `/scale` open path.
- **Writes** on Confirm (`INSERT … ON DUPLICATE KEY UPDATE`).
- **Deletes** on `/resetscale` and whenever a player confirms a default-scale (`1.0/1.0`) — the table doesn't fill with no-op rows.

`oxmysql` must be started **before** this resource (`ensure oxmysql` first in `server.cfg`).

## Support

For issues, custom changes, or feature requests, contact the developer.

---

© NEX.dev. All rights reserved. Redistribution or resale of this resource is prohibited.
