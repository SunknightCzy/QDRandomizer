-- QDRandomizer optional ESC-menu settings page.
--
-- This module intentionally has no dependency on the randomizer internals. The
-- entry point receives paths, defaults and logger callbacks from main.lua. It
-- edits only persisted boolean values in config.lua; the active run continues
-- to use the settings it loaded at startup, so labels explain that a restart is
-- required. Adding a future player-facing option is one entry in OPTIONS.

local M = {}

local CLIENT_ID = "QDRandomizer.Options"
local OPTIONS = {
    { key = "RandomizeItems" },
    { key = "RandomizeMonsters" },
    { key = "SplitElitePools" },
    { key = "SplitEyePools" },
    { key = "DebugLogging", advanced = true },
}
local DEFAULTS = {
    RandomizeItems = true,
    RandomizeMonsters = true,
    SplitElitePools = false,
    SplitEyePools = false,
    DebugLogging = false,
}
local KNOWN_OPTIONS = {}
for _, option in ipairs(OPTIONS) do KNOWN_OPTIONS[option.key] = true end

M.OPTIONS = OPTIONS

-- Player-facing UI strings. The Chinese mod name is intentionally "随机MOD";
-- the English presentation keeps the original QDRandomizer name. The game's
-- active language/culture chooses the table at runtime.
local STRINGS = {
    zh = {
        entry = "随机MOD",
        title = "随机MOD 设置",
        intro = "在此调整随机MOD的选项。更改会写入 config.lua，重启游戏后生效。",
        options = {
            RandomizeItems = "随机化物品",
            RandomizeMonsters = "随机化怪物",
            SplitElitePools = "精英怪四池随机化",
            SplitEyePools = "眼类四池随机化",
            DebugLogging = "诊断日志（高级）",
        },
        on = "开启",
        off = "关闭",
        colon = "：",
        statusCurrent = "当前为已保存的配置。",
        saved = function(label, stateText) return "已保存：" .. label .. " → " .. stateText .. "。重启游戏后生效。" end,
        saveFailed = "保存失败：",
        restored = "已恢复默认；重启游戏后生效。",
        resetFailed = "恢复默认失败：",
        reset = "恢复默认（重新开启随机）",
        back = "返回",
    },
    en = {
        entry = "QDRandomizer",
        title = "QDRandomizer Settings",
        intro = "Adjust QDRandomizer's options here. Changes are written to config.lua and take effect after restarting the game.",
        options = {
            RandomizeItems = "Randomize items",
            RandomizeMonsters = "Randomize monsters",
            SplitElitePools = "Elite four-pool randomization",
            SplitEyePools = "Eye four-pool randomization",
            DebugLogging = "Diagnostic logging (advanced)",
        },
        on = "On",
        off = "Off",
        colon = ": ",
        statusCurrent = "Showing the saved configuration.",
        saved = function(label, stateText) return "Saved: " .. label .. " → " .. stateText .. ". Takes effect after restarting the game." end,
        saveFailed = "Save failed: ",
        restored = "Defaults restored. Takes effect after restarting the game.",
        resetFailed = "Restoring defaults failed: ",
        reset = "Restore defaults (re-enable randomization)",
        back = "Back",
    },
}
M.STRINGS = STRINGS

function M.languageFor(value)
    local text = tostring(value or ""):lower()
    if text:match("^zh") or text:find("chinese", 1, true)
        or text:find("hans", 1, true) or text:find("hant", 1, true)
        or text:find("简体", 1, true) or text:find("繁體", 1, true) then
        return "zh"
    end
    return "en"
end

function M.detectLanguage()
    local ok, library = pcall(StaticFindObject, "/Script/Engine.Default__KismetInternationalizationLibrary")
    if ok and library ~= nil then
        for _, method in ipairs({ "GetCurrentLanguage", "GetCurrentCultureName", "GetCurrentLocale" }) do
            local called, value = pcall(function() return library[method](library) end)
            if called and type(value) == "string" and value ~= "" then
                return M.languageFor(value), value, method
            end
        end
    end
    -- The native reflection class is not always constructed this early.
    -- The game saves its chosen language in GameUserSettings.ini, so read the
    -- same persisted value the native selector writes.
    local localAppData = os.getenv("LOCALAPPDATA")
    local candidates = {}
    if localAppData and localAppData ~= "" then
        for _, flavor in ipairs({ "WindowsNoEditor", "Windows" }) do
            candidates[#candidates + 1] = localAppData .. "\\QueensDomain\\Saved\\Config\\"
                .. flavor .. "\\GameUserSettings.ini"
        end
    end
    local appData = os.getenv("APPDATA")
    if appData and appData ~= "" then
        candidates[#candidates + 1] = appData .. "\\QueensDomain\\Saved\\Config\\WindowsNoEditor\\GameUserSettings.ini"
    end
    for _, path in ipairs(candidates) do
        local file = io.open(path, "rb")
        if file then
            local content = file:read("a") or ""
            file:close()
            local culture = content:match("Culture%s*=%s*([^\r\n]+)")
                or content:match("Language%s*=%s*([^\r\n]+)")
            if culture and culture ~= "" then
                return M.languageFor(culture), culture, "GameUserSettings.ini"
            end
        end
    end
    return "en", "<unavailable>", "fallback"
end

function M.text(language)
    return STRINGS[M.languageFor(language)]
end

local function trimLineEnding(line)
    return line:match("^(.-)\r?$")
end

-- Replace a single boolean assignment while preserving indentation, spacing,
-- trailing comments and every unrelated line in the user's config.lua.
function M.editConfigText(text, key, value)
    if type(text) ~= "string" then return nil, "config text is unavailable" end
    if type(value) ~= "boolean" then return nil, "option value must be boolean" end
    if not KNOWN_OPTIONS[key] then return nil, "unknown option: " .. tostring(key) end
    local literal = value and "true" or "false"
    local newline = text:find("\r\n", 1, true) and "\r\n" or "\n"
    local changed, count = 0, 0
    local out = {}
    for lineWithEnding in (text .. newline):gmatch("(.-)" .. newline) do
        local line = trimLineEnding(lineWithEnding)
        local prefix, oldValue, suffix = line:match("^(%s*" .. key .. "%s*=%s*)(%a+)(.*)$")
        if prefix and (oldValue == "true" or oldValue == "false") then
            count = count + 1
            line = prefix .. literal .. suffix
            changed = changed + 1
        end
        out[#out + 1] = line
    end
    -- gmatch over text..newline yields one trailing empty item in addition to
    -- the real final line; drop only that synthetic item.
    if #out > 0 and out[#out] == "" and text:sub(-#newline) == newline then out[#out] = nil end
    if count > 1 then return nil, "duplicate boolean option: " .. tostring(key) end
    if count == 0 then
        -- Older config.lua files (for example upgraded from v1.3.14) do not
        -- contain newly introduced switches yet. Add them inside the returned
        -- table, leaving comments and all existing values untouched.
        local inserted = false
        for i, line in ipairs(out) do
            if line:match("^%s*return%s*{") then
                local indent = (line:match("^(%s*)") or "") .. "    "
                table.insert(out, i + 1, indent .. key .. " = " .. literal .. ",")
                inserted = true
                break
            end
        end
        if not inserted then return nil, "config table not found for new option: " .. tostring(key) end
    end
    return table.concat(out, newline) .. newline
end

local function parseConfig(text)
    local chunk, err = load(text, "@config.lua", "t", {})
    if not chunk then return nil, err end
    local ok, supplied = pcall(chunk)
    if not ok then return nil, supplied end
    if type(supplied) ~= "table" then return nil, "config.lua must return a table" end
    local result = {}
    for _, option in ipairs(OPTIONS) do
        result[option.key] = supplied[option.key] == true
    end
    return result
end

local function readFile(path)
    local file, err = io.open(path, "rb")
    if not file then return nil, err end
    local text = file:read("a")
    file:close()
    if type(text) ~= "string" then return nil, "config.lua could not be read" end
    return text
end

local function writeFile(path, text)
    local file, err = io.open(path, "wb")
    if not file then return false, err end
    local ok, writeErr = file:write(text)
    file:close()
    if not ok then return false, writeErr end
    return true
end

function M.saveOptions(path, current, changes)
    local text, readErr = readFile(path)
    if not text then return false, readErr end
    local updated = text
    for key, value in pairs(changes) do
        local found = false
        for _, option in ipairs(OPTIONS) do
            if option.key == key then found = true; break end
        end
        if not found then return false, "unknown option: " .. tostring(key) end
        local edited, editErr = M.editConfigText(updated, key, value)
        if not edited then return false, editErr end
        updated = edited
    end
    local parsed, parseErr = parseConfig(updated)
    if not parsed then return false, parseErr end
    for key, value in pairs(changes) do
        if parsed[key] ~= value then return false, "config verification failed for " .. tostring(key) end
    end
    -- Validate the complete edited text before replacing the user's file.
    local tmp = path .. ".qdr.tmp"
    local wrote, writeErr = writeFile(tmp, updated)
    if not wrote then return false, writeErr end
    local check = loadfile(tmp, "t", {})
    if not check then os.remove(tmp); return false, "edited config.lua is invalid" end
    os.remove(path)
    local renamed, renameErr = os.rename(tmp, path)
    if not renamed then
        os.remove(tmp)
        wrote, writeErr = writeFile(path, updated)
        if not wrote then return false, renameErr or writeErr end
    end
    for key, value in pairs(changes) do current[key] = value end
    return true
end

local function optionLabel(option, value, strings)
    return strings.options[option.key] .. strings.colon .. (value and strings.on or strings.off)
end

function M.start(ctx)
    if M._started then return true end
    assert(type(ctx) == "table" and type(ctx.configPath) == "string", "missing options context")
    assert(type(ctx.scriptsDir) == "string", "missing Scripts directory")
    local apiPath = ctx.scriptsDir .. "../../VanillaUILibrary/Scripts/api.lua"
    local api, loadErr = dofile(apiPath)
    if type(api) ~= "table" or type(api.client) ~= "function" then
        error("Vanilla UI Library API not found at " .. tostring(apiPath) .. ": " .. tostring(loadErr))
    end
    if type(ModRef) ~= "table" and type(ModRef) ~= "userdata" then
        error("UE4SS ModRef is unavailable")
    end
    local hasFlag = function()
        local ok, flag = pcall(function() return ModRef:GetSharedVariable("VanillaUILibrary.api") end)
        return ok and flag ~= nil and flag ~= false
    end
    if not hasFlag() then
        -- UE4SS starts mods alphabetically when using enabled.txt, so QDRandomizer
        -- can initialize before VanillaUILibrary's main.lua sets its API flag.
        -- Wait for it briefly instead of giving up on this load order.
        if not M._waiting and ExecuteInGameThreadWithDelay then
            M._waiting = true
            M._attempts = 0
            local function retry()
                M._attempts = M._attempts + 1
                local ok, err = pcall(M.start, ctx)
                if ok and M._started then M._waiting = false; return end
                if M._attempts >= 100 then
                    M._waiting = false
                    if ctx.warnOnce then ctx.warnOnce("options-ui", "Vanilla UI Library 1.0.4+ is not enabled; ESC options disabled: " .. tostring(err)) end
                    return
                end
                ExecuteInGameThreadWithDelay(100, retry)
            end
            ExecuteInGameThreadWithDelay(100, retry)
            return true
        elseif M._waiting then
            return true
        end
        error("Vanilla UI Library 1.0.4+ is not enabled")
    end
    local ui = api.client(CLIENT_ID)
    local state = {}
    for _, option in ipairs(OPTIONS) do state[option.key] = ctx.config[option.key] == true end
    local function log(message) if ctx.debug then ctx.debug("[Options] " .. tostring(message)) end end
    local function warn(message) if ctx.warnOnce then ctx.warnOnce("options-ui", message) end end
    local language, rawLanguage, languageSource = M.detectLanguage()
    local strings = M.text(language)
    log("language " .. tostring(rawLanguage) .. " (" .. tostring(languageSource) .. ") -> " .. language)

    local function buildSettingsPage(menu, canvas, pageScope, close)
        local buttons, statusLabel = {}, nil
        local rows = {}
        rows[#rows + 1] = {
            create = function(owner) return ui:text(owner, "heading", strings.title) end,
            slot = function(slot) ui:layout(slot, { padding = { Left = 8, Top = 0, Right = 8, Bottom = 8 } }) end,
        }
        rows[#rows + 1] = {
            create = function(owner) return ui:text(owner, "body", strings.intro) end,
            slot = function(slot) ui:layout(slot, { padding = { Left = 8, Top = 0, Right = 8, Bottom = 10 } }) end,
        }
        for _, option in ipairs(OPTIONS) do
            rows[#rows + 1] = {
                id = option.key,
                create = function(owner)
                    local button = ui:button(owner, optionLabel(option, state[option.key], strings))
                    buttons[option.key] = button
                    return button
                end,
                slot = function(slot) ui:layout(slot, { padding = { Left = 8, Top = 2, Right = 8, Bottom = 2 } }) end,
            }
        end
        rows[#rows + 1] = {
            create = function(owner) return ui:text(owner, "body", " " ) end,
            slot = function(slot) ui:layout(slot, { padding = { Left = 8, Top = 2, Right = 8, Bottom = 0 } }) end,
        }
        rows[#rows + 1] = {
            id = "status",
            create = function(owner)
                statusLabel = ui:text(owner, "body", strings.statusCurrent)
                return statusLabel
            end,
            slot = function(slot) ui:layout(slot, { padding = { Left = 8, Top = 0, Right = 8, Bottom = 8 } }) end,
        }
        rows[#rows + 1] = {
            id = "resetDefaults",
            create = function(owner) return ui:button(owner, strings.reset) end,
            slot = function(slot) ui:layout(slot, { padding = { Left = 8, Top = 2, Right = 8, Bottom = 2 } }) end,
        }
        rows[#rows + 1] = {
            id = "back",
            create = function(owner) return ui:button(owner, strings.back) end,
            slot = function(slot) ui:layout(slot, { padding = { Left = 8, Top = 2, Right = 8, Bottom = 2 } }) end,
        }
        local tree, refs = ui:build(menu, {
            class = "Border",
            setup = function(widget)
                widget:SetBrushColor({ R = 0.025, G = 0.035, B = 0.05, A = 0.96 })
            end,
            children = {{
                class = "VerticalBox",
                slot = function(slot) ui:layout(slot, { padding = { Left = 48, Top = 24, Right = 48, Bottom = 24 } }) end,
                children = rows,
            }},
        })
        pageScope:keep(ui:mount(canvas, "settings.panel", function() return tree end, function(slot)
            ui:layout(slot, {
                anchors = { Minimum = { X = 0.20, Y = 0.025 }, Maximum = { X = 0.80, Y = 0.98 } },
                offsets = { Left = 0, Top = 0, Right = 0, Bottom = 0 },
                alignment = { X = 0, Y = 0 },
            })
        end))

        local function refreshRows()
            for _, option in ipairs(OPTIONS) do
                local button = buttons[option.key]
                if button and button:IsValid() then
                    local text = optionLabel(option, state[option.key], strings)
                    pcall(function() button.name = FText(text) end)
                    pcall(function() button.Label:SetText(FText(text)) end)
                end
            end
        end
        local function setStatus(text)
            if statusLabel and statusLabel:IsValid() then
                pcall(function() statusLabel:SetText(FText(text)) end)
            end
        end
        for _, option in ipairs(OPTIONS) do
            local button = buttons[option.key]
            pageScope:keep(ui:onActivate(button, function()
                local requested = not state[option.key]
                local ok, err = M.saveOptions(ctx.configPath, state, { [option.key] = requested })
                if ok then
                    refreshRows()
                    setStatus(strings.saved(strings.options[option.key], requested and strings.on or strings.off))
                    log("saved " .. option.key .. "=" .. tostring(requested))
                else
                    setStatus(strings.saveFailed .. tostring(err))
                    if ctx.warnOnce then ctx.warnOnce("options-save", "Could not save option: " .. tostring(err)) end
                end
            end, { optionsMenu = menu }))
        end
        local resetButton = refs.resetDefaults
        pageScope:keep(ui:onActivate(resetButton, function()
            local ok, err = M.saveOptions(ctx.configPath, state, DEFAULTS)
            if ok then
                refreshRows()
                setStatus(strings.restored)
                log("restored default options")
            else
                setStatus(strings.resetFailed .. tostring(err))
                if ctx.warnOnce then ctx.warnOnce("options-reset", "Could not restore default options: " .. tostring(err)) end
            end
        end, { optionsMenu = menu }))
        pageScope:keep(ui:onActivate(refs.back, function() close() end, { optionsMenu = menu }))
        M._pageRefs = refs
        return refs
    end

    ui:onScreen("OptionsMenu", function(owner, screen)
        -- Re-read the active language whenever a fresh OptionsMenu becomes
        -- visible, so changing language in the native selector updates our
        -- root entry and the page text the next time Options is opened.
        language, rawLanguage, languageSource = M.detectLanguage()
        strings = M.text(language)
        log("language " .. tostring(rawLanguage) .. " (" .. tostring(languageSource)
            .. ") -> " .. language .. " (OptionsMenu)")
        local action = assert(ui:rootAction(owner, "qdr.settings", strings.entry))
        screen:keep(action)
        -- rootAction is mounted during the native OptionsMenu tick. Force the
        -- newly attached caption to paint without waiting for a pointer hover
        -- to invalidate Slate.
        local function refreshRootCaption()
            if not action:alive() then return end
            pcall(function() action.label:SetText(FText(strings.entry)) end)
            pcall(function() action.label:SetVisibility(3) end)
            pcall(function() action.label:SetRenderOpacity(1) end)
            pcall(function() action.button:InvalidateLayoutAndVolatility() end)
            pcall(function() action.widget:InvalidateLayoutAndVolatility() end)
        end
        refreshRootCaption()
        if ExecuteInGameThreadWithDelay then
            pcall(ExecuteInGameThreadWithDelay, 100, refreshRootCaption)
        end
        local panel
        local function openSettings()
            if panel and panel:alive() then return end
            local ok, result = pcall(function()
                return ui:optionsPanel(owner, "qdr.settings.panel", function(menu, canvas, pageScope)
                    buildSettingsPage(menu, canvas, pageScope, function()
                        if panel and panel:alive() then panel:remove() end
                    end)
                end, action.button)
            end)
            if not ok then
                if ctx.warnOnce then ctx.warnOnce("options-open", "Could not open settings page: " .. tostring(result)) end
                return
            end
            panel = result
            if not panel then
                if ctx.warnOnce then ctx.warnOnce("options-open", "Could not open settings page") end
                return
            end
            -- Move keyboard focus from the root Options row into our page once
            -- the library has made the page the active switcher child.
            if ExecuteInGameThreadWithDelay then
                pcall(ExecuteInGameThreadWithDelay, 50, function()
                    if panel and panel:alive() and M._pageRefs and M._pageRefs[OPTIONS[1].key] then
                        local firstButton = M._pageRefs[OPTIONS[1].key]
                        local focusTarget = firstButton.FS_Button or firstButton
                        local focused = pcall(function() focusTarget:SetKeyboardFocus() end)
                        local hasFocus = false
                        pcall(function() hasFocus = focusTarget:HasKeyboardFocus() == true end)
                        if focused and hasFocus then
                            log("settings page focused")
                        else
                            log("settings page focus was not retained")
                        end
                    end
                end)
            end
        end
        screen:keep(ui:onActivate(action, openSettings))
        screen:defer(function()
            if panel and panel:alive() then panel:remove() end
            panel = nil
        end)
    end)
    M._started = true
    if ctx.debug then ctx.debug("[Options] ESC settings subscriber ready") end
    return true
end

return M
