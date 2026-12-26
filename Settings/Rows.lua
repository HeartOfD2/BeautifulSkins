-- Short words for the option rows of a pack (row types: Settings.lua). ns.RowKit(pack, changed) gives the helpers bound
-- to the pack's settings (pack.db) and texts (pack.L); changed(opt) runs after every change with the row's own options, so
-- a pack can react to some of them (default: pack.RefreshAll). Texts and tips are keys of the pack's locale.
local _, ns = ...

function ns.RowKit(pack, changed)
    local kit = {}
    local L = pack.L
    changed = changed or function() pack.RefreshAll() end

    function kit.Values(map, order)
        return function()
            local labels = {}
            for k, v in pairs(map) do labels[k] = v end
            return labels, order
        end
    end

    -- kind: toggle | slider | dropdown. opt: min, max, step, values and order (or choices, made with kit.Values), tip, enabled, cond, get/set (value
    -- transforms), page (other rows depend on it), and whatever changed() looks at.
    function kit.Row(section, key, kind, text, opt)
        opt = opt or {}
        local row = {
            type = kind, text = L[text], tip = opt.tip and L[opt.tip] or nil,
            min = opt.min, max = opt.max, step = opt.step,
            enabled = opt.enabled, cond = opt.cond, refresh = opt.page,
            get = function()
                local v = pack.db[section][key]
                if opt.get then return opt.get(v) end
                if kind == "toggle" then return v and true or false end
                return v
            end,
            set = function(v)
                if opt.set then v = opt.set(v) end
                pack.db[section][key] = v
                changed(opt)
            end,
        }
        if kind == "dropdown" then row.values = opt.choices or kit.Values(opt.values, opt.order) end
        return row
    end

    -- r, g, b of a stored color, or of the default { r, g, b }.
    function kit.ColorOf(c, default)
        if type(c) == "table" and type(c.r) == "number" and type(c.g) == "number" and type(c.b) == "number" then
            return c.r, c.g, c.b
        end
        return default[1], default[2], default[3]
    end

    function kit.ColorRow(text, get, set, opt)
        opt = opt or {}
        return {
            type = "color", text = L[text], tip = opt.tip and L[opt.tip] or nil, enabled = opt.enabled, cond = opt.cond,
            get = get,
            set = function(r, g, b)
                set(r, g, b)
                changed(opt)
            end,
        }
    end

    function kit.Header(text, cond)
        return { type = "header", text = L[text], cond = cond }
    end

    -- text is already in the user's language
    function kit.Note(text, cond)
        return { type = "text", text = text, cond = cond }
    end

    -- get and set of a slider that shows a stored 0-1 value as percent
    function kit.Percent(default)
        return function(v) return math.floor((type(v) == "number" and v or default) * 100 + 0.5) end,
            function(v) return v / 100 end
    end

    return kit
end
