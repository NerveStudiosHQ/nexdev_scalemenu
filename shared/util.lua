--[[ Shared helpers used on both client and server. ]]

function LoadLocale(lang)
    if not lang or lang == '' then return {} end
    local path = ('locales/%s.json'):format(lang)
    local raw = LoadResourceFile(GetCurrentResourceName(), path)
    if not raw then
        print(('^1[nexdev_scalemenu] locale not found: %s^7'):format(path))
        return {}
    end
    local ok, data = pcall(json.decode, raw)
    if not ok or type(data) ~= 'table' then
        print(('^1[nexdev_scalemenu] locale parse error in %s^7'):format(path))
        return {}
    end
    return data
end

function LoadConfig()
    local chunk = LoadResourceFile(GetCurrentResourceName(), 'config.lua')
    if not chunk then
        print('^1[nexdev_scalemenu] config.lua not found^7')
        return {}
    end
    local fn, err = load(chunk, '@config.lua', 't')
    if not fn then
        print(('^1[nexdev_scalemenu] config.lua parse error: %s^7'):format(err))
        return {}
    end
    local ok, result = pcall(fn)
    if not ok then
        print(('^1[nexdev_scalemenu] config.lua exec error: %s^7'):format(result))
        return {}
    end
    result = result or {}
    -- `locale = "en"` in config is just a language code; resolve it to the
    -- translation table here. A table is kept as-is (old LoadLocale() style).
    if type(result.locale) ~= 'table' then
        local lang = type(result.locale) == 'string' and result.locale or 'en'
        result.locale = LoadLocale(lang)
    end
    return result
end

-- Accepts: nil, number (legacy = height-only), or table { height, body }
function NormalizeScale(v)
    if v == nil then return nil end
    if type(v) == 'number' then
        return { height = v, body = 1.0 }
    end
    return {
        height = tonumber(v.height) or 1.0,
        body   = tonumber(v.body)   or 1.0,
    }
end

function IsDefaultScale(scale)
    if scale == nil then return true end
    local n = NormalizeScale(scale)
    return math.abs(n.height - 1.0) < 0.001 and math.abs(n.body - 1.0) < 0.001
end
