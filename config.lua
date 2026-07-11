--[[
    ███╗   ██╗███████╗██╗  ██╗     ███████╗ ██████╗ █████╗ ██╗     ███████╗
    ████╗  ██║██╔════╝╚██╗██╔╝     ██╔════╝██╔════╝██╔══██╗██║     ██╔════╝
    ██╔██╗ ██║█████╗   ╚███╔╝█████╗███████╗██║     ███████║██║     █████╗
    ██║╚██╗██║██╔══╝   ██╔██╗╚════╝╚════██║██║     ██╔══██║██║     ██╔══╝
    ██║ ╚████║███████╗██╔╝ ██╗     ███████║╚██████╗██║  ██║███████╗███████╗
    ╚═╝  ╚═══╝╚══════╝╚═╝  ╚═╝     ╚══════╝ ╚═════╝╚═╝  ╚═╝╚══════╝╚══════╝
]]

return {
    locale = "en", -- loads locales/<code>.json (en, es, or your own)

    commands = {
        openMenu = { enabled = true, command = "scale" },
        resetScale = { enabled = true, command = "resetscale" },
    },

    scaling = {
        height = { min = 0.25, max = 2.0 },
        body   = { min = 0.75, max = 1.30 },
        scaleSpeed = {
            enabled = false,
            inverse = true,
        },
        -- Hitbox
        hitbox = {
            enabled = true,
            baseRadius = 0.35,  -- freemode capsule at 1.0 scale
            minRadius  = 0.28,  -- floor for small scales
            maxRadius  = 0.52,  -- cap for Giant scales
        },
    },

    -- Cinematic camera while the menu is open
    camera = {
        enabled = true,
        distance = 3.0,
        height = 0.4,
        lookAtHeight = 0.2,
        lookAtSide = 0.0,
        fov = 50.0,
        inDuration = 500,
        outDuration = 400,
    },

    -- Lock the menu to specific ped genders
    gender = {
        male = true,
        female = true,
    },

    -- Disable weapon controls while the menu is open
    blockWeapons = true,

    permissions = {
        enabled = true,

        -- Granted to everyone when permissions.enabled = false, or as a baseline
        defaultPermissions = {
            openSelf = true,
            openOther = false,
            resetSelf = true,
            resetOther = false,
        },

        -- FiveM ACE permissions
        ace = {
            ["nex_scalemenu.admin"] = {
                openSelf = true,
                openOther = true,
                resetSelf = true,
                resetOther = true,
            },
        },

        -- Whitelist any identifier prefix the player has: license, steam, discord, ip, fivem, live, xbl
        --   ["license:abcdef1234567890"] = { openSelf = true, openOther = true, resetSelf = true, resetOther = true },
        whitelist = {
        },

        -- Discord role-based permissions.
        --   Bot token goes in server.cfg (not here): set nex_scalemenu_discord_bot_token "..."
        --   Requires a Discord bot in your guild with the "View Server Members" intent.
        --   Guild ID:  enable Developer Mode in Discord, right-click your server icon, "Copy Server ID"
        --   Role IDs:  right-click a role in Server Settings → Roles → "Copy Role ID"
        --   Roles are checked top-to-bottom; first match wins.
        discord = {
            enabled = false,
            guildId  = "",
            cacheSeconds = 300,
            roles = {
                -- ["123456789012345678"] = { openSelf = true, openOther = true, resetSelf = true, resetOther = true },
            },
        },
    },

    -- UI tokens forwarded to the NUI via config_data
    ui = {
        -- Title/subtitle come from the locale (`title` / `subtitle` keys).
        -- Uncomment to override them for your server regardless of language:
        -- title = "Character Scale",
        -- subtitle = "Adjust your character's height and build",
        brand = "#becfff",
        panelBg = "#0B0E13",
        surfaceBg = "#10141B",
        -- Presets affect height only. Body slider is left alone when a preset is applied.
        -- Names are translated via the locale when a `preset_<name>` key exists
        -- (lowercased, spaces to underscores); otherwise they display as written.
        presets = {
            { name = "Child",    height = 0.65 },
            { name = "Petite",   height = 0.88 },
            { name = "Default",  height = 1.00 },
            { name = "Tall",     height = 1.12 },
            { name = "Towering", height = 1.25 },
            { name = "Giant",    height = 1.40 },
        },
    },
}
