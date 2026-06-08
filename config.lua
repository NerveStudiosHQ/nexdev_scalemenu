--[[
    ███╗   ██╗███████╗██╗  ██╗     ███████╗ ██████╗ █████╗ ██╗     ███████╗
    ████╗  ██║██╔════╝╚██╗██╔╝     ██╔════╝██╔════╝██╔══██╗██║     ██╔════╝
    ██╔██╗ ██║█████╗   ╚███╔╝█████╗███████╗██║     ███████║██║     █████╗
    ██║╚██╗██║██╔══╝   ██╔██╗╚════╝╚════██║██║     ██╔══██║██║     ██╔══╝
    ██║ ╚████║███████╗██╔╝ ██╗     ███████║╚██████╗██║  ██║███████╗███████╗
    ╚═╝  ╚═══╝╚══════╝╚═╝  ╚═╝     ╚══════╝ ╚═════╝╚═╝  ╚═╝╚══════╝╚══════╝
]]

return {
    locale = LoadLocale("en"),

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
    },

    -- Cinematic camera while the menu is open
    camera = {
        enabled = true,
        distance = 3.0,
        height = 0.4,
        lookAtHeight = 0.2,
        lookAtSide = 0.7, -- > 0 shifts the ped to the left of frame (menu is on the right)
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
        enabled = false,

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
        --   Requires a Discord bot in your guild with the "View Server Members" intent.
        --   Bot token: https://discord.com/developers/applications
        --   Guild ID:  enable Developer Mode in Discord, right-click your server icon, "Copy Server ID"
        --   Role IDs:  right-click a role in Server Settings → Roles → "Copy Role ID"
        --   Roles are checked top-to-bottom; first match wins.
        discord = {
            enabled = false,
            botToken = "",
            guildId  = "",
            cacheSeconds = 300,
            roles = {
                -- ["123456789012345678"] = { openSelf = true, openOther = true, resetSelf = true, resetOther = true },
            },
        },
    },

    -- UI tokens forwarded to the NUI via config_data
    ui = {
        title = "Character Scale",
        subtitle = "Adjust your character's height and build",
        brand = "#ffffff",
        panelBg = "#0B0E13",
        surfaceBg = "#10141B",
        presets = {
            { name = "Child",       height = 0.65, body = 0.90 },
            { name = "Petite",      height = 0.88, body = 0.92 },
            { name = "Default",     height = 1.00, body = 1.00 },
            { name = "Athletic",    height = 1.05, body = 1.10 },
            { name = "Bodybuilder", height = 1.05, body = 1.25 },
            { name = "Giant",       height = 1.40, body = 1.15 },
        },
    },
}
