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
    { key = "RandomizeMonsters", hidden = true },
    { key = "SplitElitePools" },
    { key = "SplitEyePools" },
    { key = "MonsterRandomMode", kind = "choice", values = { 1, 2, 3 }, hidden = true },
    { key = "DebugLogging", advanced = true },
    { key = "RandomizeCriticalItems", critical = true },
    -- Legacy keys stay writable for old configs/tests but have no button;
    -- belt/Trident behavior now follows RandomizeCriticalItems.
    { key = "EaseBeltBasicDagger", ease = true, hidden = true },
    { key = "EaseShopTrident", ease = true, hidden = true },
    { key = "EaseEnergyBatteryShop", ease = true },
}
local DEFAULTS = {
    RandomizeItems = true,
    RandomizeMonsters = true,
    SplitElitePools = false,
    SplitEyePools = false,
    MonsterRandomMode = 1,
    DebugLogging = false,
    RandomizeCriticalItems = false,
    EaseBeltBasicDagger = false,
    EaseEnergyBatteryShop = false,
    EaseShopTrident = false,
}
local KNOWN_OPTIONS = {}
for _, option in ipairs(OPTIONS) do KNOWN_OPTIONS[option.key] = option end

M.OPTIONS = OPTIONS
M.DEFAULTS = DEFAULTS

-- The UI merges the legacy RandomizeMonsters boolean and MonsterRandomMode
-- tier into one three-state cycle: 0 Off, 1 Replacement, 2 Full random.
-- Both underlying config keys stay supported so existing configs and the
-- runtime in main.lua keep working without migration. The old experimental
-- tier 3 is identical to tier 2 and is treated as that single Full random.
M.MONSTER_RANDOMIZATION_KEY = "MonsterRandomization"
function M.monsterRandomState(values)
    if not values or values.RandomizeMonsters ~= true then return 0 end
    local mode = tonumber(values.MonsterRandomMode) or 1
    if mode == 2 or mode == 3 then return 2 end
    return 1
end
function M.nextMonsterRandomState(currentState)
    currentState = tonumber(currentState) or 0
    if currentState == 1 then return 2 end
    if currentState >= 2 then return 0 end
    return 1
end
function M.changesForMonsterRandomState(requestedState)
    requestedState = tonumber(requestedState) or 0
    if requestedState >= 2 then requestedState = 2 end
    if requestedState < 0 then requestedState = 0 end
    return {
        RandomizeMonsters = requestedState ~= 0,
        MonsterRandomMode = requestedState == 0 and 1 or requestedState,
    }
end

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
            SplitElitePools = "精英怪分区随机化",
            SplitEyePools = "眼类分区随机化",
            MonsterRandomMode = "怪物随机模式",
            MonsterRandomization = "怪物随机",
            DebugLogging = "诊断日志",
            RandomizeCriticalItems = "关键道具随机开关",
            EaseBeltBasicDagger = "匕首腰带保底",
            EaseEnergyBatteryShop = "能量武器解锁电池",
            EaseShopTrident = "商店保底三叉戟",
        },
        monsterStates = {
            [0] = "怪物随机：关闭",
            [1] = "怪物随机：替换",
            [2] = "怪物随机：全随机",
        },
        monsterStateTexts = { [0] = "关闭", [1] = "替换", [2] = "全随机" },
        columns = { "玩法", "分区随机化（仅替换模式）" },
        ease = {
            title = "更简单的体验",
            intro = "防卡关辅助 · 默认全部关闭，可按需单独开启或一键切换。",
            enableAll = "一键开启",
            disableAll = "一键关闭",
            allOn = "全部开启",
            allOff = "全部关闭",
            notes = {
                EaseBeltBasicDagger = "匕首腰带的三件投掷物中，至少 1 件固定为初始投掷匕首。",
                EaseEnergyBatteryShop = "捡到任意能量武器后，商店提前出售小型能量电池。",
                EaseShopTrident = "将一把在售武器与三叉戟交换位置；商店必定有 1 把三叉戟。",
            },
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
        intro = "Changes are saved to config.lua; restart the game to apply them.",
        options = {
            RandomizeItems = "Randomize items",
            RandomizeMonsters = "Randomize monsters",
            SplitElitePools = "Elite zone randomization",
            SplitEyePools = "Eye zone randomization",
            MonsterRandomMode = "Monster randomization mode",
            MonsterRandomization = "Monster randomization",
            DebugLogging = "Diagnostic log",
            RandomizeCriticalItems = "Critical item randomization",
            EaseBeltBasicDagger = "Belt dagger safety net",
            EaseEnergyBatteryShop = "Battery shop unlock",
            EaseShopTrident = "Guaranteed shop Trident",
        },
        monsterStates = {
            [0] = "Monster random: Off",
            [1] = "Monster random: Replacement",
            [2] = "Monster random: Full random",
        },
        monsterStateTexts = { [0] = "Off", [1] = "Replacement", [2] = "Full random" },
        columns = { "Gameplay", "Zone randomization (Replacement mode)" },
        ease = {
            title = "Easier Experience",
            intro = "Optional anti-softlock assists. All off by default; enable one, several, or all.",
            enableAll = "Enable assist",
            disableAll = "Disable assist",
            allOn = "All enabled",
            allOff = "All disabled",
            notes = {
                EaseBeltBasicDagger = "The Dagger Belt always includes at least one original Throwing Dagger.",
                EaseEnergyBatteryShop = "After you obtain any energy weapon, the shop sells Small Energy Cells early.",
                EaseShopTrident = "Swaps one shop weapon with the Trident; the shop always has exactly one.",
            },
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
    -- Authoritative live value: the game stores the currently selected language
    -- in the active FS_SystemSave.LanguageCode and that object changes as soon
    -- as the player picks another language in the native Options menu.
    local found, gameInstance = pcall(FindFirstOf, "FS_GameInstance_C")
    if found and gameInstance ~= nil then
        local active, systemSave = pcall(function() return gameInstance.ActiveSystemSave end)
        if active and systemSave ~= nil then
            local valueOk, code = pcall(function() return systemSave.LanguageCode end)
            if valueOk and code ~= nil then
                local text
                for _, method in ipairs({ "ToString", "GetString" }) do
                    local converted, value = pcall(function() return code[method](code) end)
                    if converted and type(value) == "string" and value ~= "" then text = value; break end
                end
                if text == nil and type(code) == "string" and code ~= "" then text = code end
                if text ~= nil then
                    return M.languageFor(text), text, "ActiveSystemSave.LanguageCode"
                end
            end
        end
    end
    local ok, library = pcall(StaticFindObject, "/Script/Engine.Default__KismetInternationalizationLibrary")
    if ok and library ~= nil then
        for _, method in ipairs({ "GetCurrentLanguage", "GetCurrentCultureName", "GetCurrentLocale" }) do
            local called, value = pcall(function() return library[method](library) end)
            if called and type(value) == "string" and value ~= "" then
                return M.languageFor(value), value, method
            end
        end
    end
    -- Startup fallback only: before the game loads ActiveSystemSave the native
    -- options screen always re-detects the live LanguageCode. The engine's
    -- GameUserSettings Culture value may lag behind the in-game selector.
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

local function normalizeValue(option, value)
    if option.kind == "choice" then
        local number = tonumber(value)
        if number then
            for _, allowed in ipairs(option.values) do
                if number == allowed then return allowed end
            end
        end
        return DEFAULTS[option.key]
    end
    return value == true
end

-- Replace a single known option assignment while preserving indentation,
-- spacing, trailing comments and every unrelated line in config.lua.
function M.editConfigText(text, key, value)
    if type(text) ~= "string" then return nil, "config text is unavailable" end
    local option = KNOWN_OPTIONS[key]
    if not option then return nil, "unknown option: " .. tostring(key) end
    local literal
    if option.kind == "choice" then
        if type(value) ~= "number" or value ~= math.floor(value) then
            return nil, "option value must be an integer choice: " .. tostring(key)
        end
        local allowed = false
        for _, choice in ipairs(option.values) do if value == choice then allowed = true end end
        if not allowed then return nil, "choice out of range: " .. tostring(key) end
        literal = tostring(value)
    else
        if type(value) ~= "boolean" then return nil, "option value must be boolean: " .. tostring(key) end
        literal = value and "true" or "false"
    end
    local newline = text:find("\r\n", 1, true) and "\r\n" or "\n"
    local count = 0
    local out = {}
    for lineWithEnding in (text .. newline):gmatch("(.-)" .. newline) do
        local line = trimLineEnding(lineWithEnding)
        local prefix, oldValue, suffix = line:match("^(%s*" .. key .. "%s*=%s*)([^,%s}]+)(.*)$")
        if prefix and oldValue:match("^[%w%.%-]+$") then
            count = count + 1
            line = prefix .. literal .. suffix
        end
        out[#out + 1] = line
    end
    -- gmatch over text..newline yields one trailing empty item in addition to
    -- the real final line; drop only that synthetic item.
    if #out > 0 and out[#out] == "" and text:sub(-#newline) == newline then out[#out] = nil end
    if count > 1 then return nil, "duplicate option assignment: " .. tostring(key) end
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
        result[option.key] = normalizeValue(option, supplied[option.key])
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
    if option.kind == "choice" then
        return strings.monsterStates[value] or tostring(value)
    end
    return strings.options[option.key] .. strings.colon .. (value and strings.on or strings.off)
end

function M.start(ctx)
    if M._started then return true end
    assert(type(ctx) == "table" and type(ctx.configPath) == "string", "missing options context")
    assert(type(ctx.scriptsDir) == "string", "missing Scripts directory")
    local Ease = ctx.ease
    if type(Ease) ~= "table" then
        local okEase, loadedEase = pcall(dofile, ctx.scriptsDir .. "qdr_ease.lua")
        if okEase then Ease = loadedEase end
    end
    assert(type(Ease) == "table" and type(Ease.OPTION_KEYS) == "table", "missing ease option metadata")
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
    for _, option in ipairs(OPTIONS) do state[option.key] = normalizeValue(option, ctx.config[option.key]) end
    state[M.MONSTER_RANDOMIZATION_KEY] = M.monsterRandomState(state)
    local function log(message) if ctx.debug then ctx.debug("[Options] " .. tostring(message)) end end
    local function warn(message) if ctx.warnOnce then ctx.warnOnce("options-ui", message) end end
    local language, rawLanguage, languageSource = M.detectLanguage()
    local strings = M.text(language)
    log("language " .. tostring(rawLanguage) .. " (" .. tostring(languageSource) .. ") -> " .. language)

    local function buildSettingsPage(menu, canvas, pageScope, close)
        local buttons, statusLabel, masterButton = {}, nil, nil
        -- Custom flat button family. The native FS_Button remains underneath
        -- for focus, sounds and activation, but its large carved-stone face is
        -- replaced by two quiet strokes: a thin semantic outline and a dark
        -- inset fill. All roles share the same geometry and typography.
        local skins, skinsByAddress = {}, {}
        local skinHovered, skinFocused = {}, {}
        local skinWarned = false

        local function blendColor(from, to, amount)
            return {
                R = from.R + (to.R - from.R) * amount,
                G = from.G + (to.G - from.G) * amount,
                B = from.B + (to.B - from.B) * amount,
                A = 1,
            }
        end
        local function skinPalette(kind, enabled)
            if kind == "primary" then
                -- Warm amber marks the one-click action for the whole group.
                local border = { R = 0.84, G = 0.63, B = 0.31, A = 1 }
                local fill = { R = 0.155, G = 0.105, B = 0.052, A = 1 }
                if enabled then fill = blendColor(fill, border, 0.18) end
                return border, fill
            elseif kind == "critical" then
                if enabled then
                    return { R = 0.94, G = 0.35, B = 0.24, A = 1 },
                        { R = 0.24, G = 0.06, B = 0.055, A = 1 }
                end
                return { R = 0.48, G = 0.39, B = 0.32, A = 1 },
                    { R = 0.10, G = 0.085, B = 0.075, A = 1 }
            elseif kind == "toggle" then
                -- Active switches get a cool jade tint; inactive remain slate.
                if enabled then
                    return { R = 0.22, G = 0.69, B = 0.63, A = 1 },
                        { R = 0.055, G = 0.155, B = 0.17, A = 1 }
                end
                return { R = 0.25, G = 0.35, B = 0.39, A = 1 },
                    { R = 0.060, G = 0.085, B = 0.105, A = 1 }
            end
            -- Utility / navigation: neutral steel-blue.
            return { R = 0.33, G = 0.44, B = 0.48, A = 1 },
                { R = 0.065, G = 0.095, B = 0.12, A = 1 }
        end
        local function skinEnabled(key)
            if key == M.MONSTER_RANDOMIZATION_KEY then return state[key] ~= 0 end
            if key == "easeMaster" then return Ease.allEnabled(state) end
            if state[key] ~= nil then return state[key] == true end
            return false
        end
        local function repaintSkin(key)
            local skin = skins[key]
            if not skin then return end
            local ok = pcall(function()
                if not skin.outer:IsValid() then return end
                local border, fill = skinPalette(skin.kind, skinEnabled(key))
                local hovered = skinHovered[skin.address] == true
                local focused = skinFocused[skin.address] == true
                if focused then
                    border = { R = 0.98, G = 0.84, B = 0.52, A = 1 }
                    fill = blendColor(fill, border, 0.12)
                elseif hovered then
                    border = blendColor(border, { R = 1, G = 1, B = 1 }, 0.28)
                    fill = blendColor(fill, border, 0.10)
                end
                skin.outer:SetBrushColor(border)
                skin.inner:SetBrushColor(fill)
                if skin.label:IsValid() then
                    local ink = { R = 0.95, G = 0.97, B = 0.96, A = 1 }
                    if skin.kind == "toggle" and not skinEnabled(key) then
                        ink = { R = 0.81, G = 0.87, B = 0.89, A = 1 }
                    end
                    skin.label:SetColorAndOpacity({ SpecifiedColor = ink, ColorUseRule = 0 })
                end
            end)
            if not ok and not skinWarned and ctx.warnOnce then
                skinWarned = true
                ctx.warnOnce("options-skin-paint", "Could not paint a custom options button")
            end
        end
        local function setButtonCaption(key, button, text)
            local ok, err = pcall(function() button.name = FText(text) end)
            if not ok then err = "name: " .. tostring(err) end
            local skin = skins[key]
            local label = skin and skin.label
            if label and label:IsValid() then
                local textOK, textErr = pcall(function() label:SetText(FText(text)) end)
                if not textOK then err = "label: " .. tostring(textErr) end
                pcall(function() label:SetVisibility(3) end)
            elseif button.Label and button.Label:IsValid() then
                local textOK, textErr = pcall(function() button.Label:SetText(FText(text)) end)
                if not textOK then err = "native label: " .. tostring(textErr) end
            end
            repaintSkin(key)
            return ok, err
        end
        local function makeButton(owner, key, caption, kind)
            local button = ui:button(owner, caption)
            buttons[key] = button
            local ok, err = pcall(function()
                local fs = assert(button.FS_Button, "missing native FS_Button face")
                local sub = assert(fs.Subcontent, "missing native Subcontent slot")
                local sample = assert(button.Label, "missing native button label")
                local label = assert(ui:label(owner, sample, caption), "could not clone button label")
                local inner = assert(ui:native(owner, "Border"), "could not allocate button fill")
                inner:SetPadding({ Left = 20, Top = 8, Right = 20, Bottom = 8 })
                inner:SetHorizontalAlignment(2)
                inner:SetVerticalAlignment(2)
                inner:SetContent(label)
                local outer = assert(ui:native(owner, "Border"), "could not allocate button outline")
                outer:SetPadding({ Left = 2, Top = 2, Right = 2, Bottom = 2 })
                outer:SetHorizontalAlignment(0)
                outer:SetVerticalAlignment(0)
                outer:SetContent(inner)
                -- Swap only the visual face. The CommonButton/FS_Button still
                -- owns focus, confirm/click events, sounds and enabled state.
                sub:SetContent(outer)
                pcall(function() sample:SetRenderOpacity(0) end)
                if button.Highlight and button.Highlight:IsValid() then
                    button.Highlight:SetVisibility(1)
                end
                -- The stock Options wrapper starts with its FS_Button faded
                -- out and paints a heavy UIArea stone frame behind it. Show
                -- the native button (so our face is renderable) and fade only
                -- that stock frame, leaving its layout/hit geometry intact.
                fs:SetRenderOpacity(1)
                local stockArea = ui:find(button, "UIArea")
                if stockArea and stockArea:IsValid() then stockArea:SetRenderOpacity(0) end
                local address = fs:GetAddress()
                skins[key] = {
                    key = key, kind = kind or "neutral", address = address,
                    button = button, label = label, inner = inner, outer = outer,
                }
                skinsByAddress[address] = skins[key]
            end)
            if not ok then
                log("custom button skin unavailable for " .. tostring(key) .. ": " .. tostring(err))
                if ctx.warnOnce then ctx.warnOnce("options-skin", "Custom button skin fallback: " .. tostring(err)) end
            else
                repaintSkin(key)
            end
            return button
        end
        -- Two fixed-width option columns. Diagnostic logging is a compact
        -- utility action in the page header instead of a third column. The
        -- zone column keeps its space when hidden so the visible columns never
        -- grow or shrink while cycling the monster random mode.
        local members = {
            { "RandomizeItems", "MonsterRandomization", "RandomizeCriticalItems" },
            { "SplitElitePools", "SplitEyePools" },
        }
        local columns = {}
        for columnIndex, keys in ipairs(members) do
            local colIndex = columnIndex
            local cells = {}
            cells[#cells + 1] = {
                create = function(owner) return ui:text(owner, "emphasis", strings.columns[colIndex]) end,
                slot = function(slot) ui:layout(slot, { padding = { Left = 4, Top = 0, Right = 4, Bottom = 8 } }) end,
            }
            for _, key in ipairs(keys) do
                local option = KNOWN_OPTIONS[key]
                local isMonsterChoice = key == M.MONSTER_RANDOMIZATION_KEY
                if not isMonsterChoice then
                    option = assert(option, "unknown options-page key: " .. tostring(key))
                end
                cells[#cells + 1] = {
                    id = key,
                    create = function(owner)
                        local caption
                        if isMonsterChoice then
                            caption = strings.monsterStates[state[M.MONSTER_RANDOMIZATION_KEY]]
                        else
                            caption = optionLabel(option, state[key], strings)
                        end
                        -- ui:button ultimately passes this to native FText
                        -- code. A missing caption must fail as a catchable Lua
                        -- error, never as a nil native string dereference.
                        assert(type(caption) == "string" and caption ~= "",
                            "missing options-page caption for " .. tostring(key))
                        return makeButton(owner, key, caption, option and option.critical and "critical" or "toggle")
                    end,
                    slot = function(slot) ui:layout(slot, { padding = { Left = 0, Top = 3, Right = 0, Bottom = 3 } }) end,
                }
            end
            columns[#columns + 1] = {
                id = "column" .. tostring(colIndex),
                class = "VerticalBox",
                children = cells,
                slot = function(slot)
                    -- The gameplay column gets extra room for the merged
                    -- monster selector. Hiding the zone column preserves this
                    -- same allocation because it uses Visibility=Hidden.
                    local weight = colIndex == 1 and 1.25 or 1
                    ui:layout(slot, { fill = weight, padding = { Left = 10, Top = 0, Right = 10, Bottom = 0 } })
                end,
            }
        end

        local function easeMasterLabel()
            local allOn = true
            for _, key in ipairs(Ease.OPTION_KEYS) do
                if state[key] ~= true then allOn = false; break end
            end
            return allOn and strings.ease.disableAll or strings.ease.enableAll
        end
        -- Dedicated full-width assist strip below the regular option columns.
        -- A compact title row holds the one-click master action; each option is
        -- a short button with a plain-language note alongside it.
        local easeRows = {}
        easeRows[#easeRows + 1] = {
            class = "HorizontalBox",
            children = {
                {
                    class = "VerticalBox",
                    slot = function(slot)
                        ui:layout(slot, { fill = 1, vAlign = 2, padding = { Left = 2, Top = 0, Right = 10, Bottom = 0 } })
                    end,
                    children = {
                        {
                            create = function(owner) return ui:text(owner, "emphasis", strings.ease.title) end,
                            slot = function(slot)
                                ui:layout(slot, { padding = { Left = 0, Top = 0, Right = 0, Bottom = 0 } })
                            end,
                        },
                        {
                            create = function(owner) return ui:text(owner, "body", strings.ease.intro) end,
                            slot = function(slot)
                                ui:layout(slot, { padding = { Left = 0, Top = 0, Right = 0, Bottom = 0 } })
                            end,
                        },
                    },
                },
                {
                    id = "easeMaster",
                    create = function(owner)
                        masterButton = makeButton(owner, "easeMaster", easeMasterLabel(), "primary")
                        return masterButton
                    end,
                    slot = function(slot)
                        ui:layout(slot, { fill = 0.32, padding = { Left = 4, Top = 0, Right = 0, Bottom = 0 } })
                    end,
                },
            },
        }
        for _, key in ipairs(Ease.OPTION_KEYS) do
            local option = assert(KNOWN_OPTIONS[key], "unknown ease option key: " .. tostring(key))
            easeRows[#easeRows + 1] = {
                class = "HorizontalBox",
                children = {
                    {
                        id = key,
                        create = function(owner)
                            return makeButton(owner, key, optionLabel(option, state[key], strings), "toggle")
                        end,
                        slot = function(slot)
                            ui:layout(slot, {
                                fill = 0.54, vAlign = 2,
                                padding = { Left = 0, Top = 1, Right = 10, Bottom = 1 },
                            })
                        end,
                    },
                    {
                        create = function(owner)
                            local note = ui:text(owner, "body", strings.ease.notes[key])
                            -- Keep annotations on one line. If a translation
                            -- is ever too long it must not wrap and push every
                            -- following row downwards.
                            pcall(function() note:SetAutoWrapText(false) end)
                            return note
                        end,
                        slot = function(slot)
                            ui:layout(slot, {
                                fill = 1, vAlign = 2,
                                padding = { Left = 4, Top = 0, Right = 2, Bottom = 0 },
                            })
                        end,
                    },
                },
            }
        end
        local rows = {}
        rows[#rows + 1] = {
            class = "HorizontalBox",
            children = {
                {
                    class = "VerticalBox",
                    slot = function(slot)
                        ui:layout(slot, { fill = 1, vAlign = 2, padding = { Left = 0, Top = 0, Right = 4, Bottom = 0 } })
                    end,
                    children = {
                        {
                            create = function(owner) return ui:text(owner, "heading", strings.title) end,
                            slot = function(slot)
                                ui:layout(slot, { padding = { Left = 8, Top = 0, Right = 8, Bottom = 4 } })
                            end,
                        },
                        {
                            create = function(owner) return ui:text(owner, "body", strings.intro) end,
                            slot = function(slot)
                                ui:layout(slot, { padding = { Left = 8, Top = 0, Right = 8, Bottom = 2 } })
                            end,
                        },
                    },
                },
                {
                    -- Low-priority utility control, kept small and out of the
                    -- gameplay grid in the page's upper-right corner.
                    id = "DebugLogging",
                    create = function(owner)
                        local option = assert(KNOWN_OPTIONS.DebugLogging, "missing diagnostic logging option")
                        local caption = optionLabel(option, state.DebugLogging, strings)
                        assert(type(caption) == "string" and caption ~= "", "missing diagnostic logging caption")
                        return makeButton(owner, "DebugLogging", caption, "toggle")
                    end,
                    slot = function(slot)
                        ui:layout(slot, { fill = 0.27, vAlign = 2, padding = { Left = 12, Top = 0, Right = 0, Bottom = 0 } })
                    end,
                },
            },
            slot = function(slot) ui:layout(slot, { padding = { Left = 0, Top = 0, Right = 0, Bottom = 2 } }) end,
        }
        rows[#rows + 1] = {
            class = "HorizontalBox",
            children = columns,
            slot = function(slot) ui:layout(slot, { padding = { Left = 0, Top = 2, Right = 0, Bottom = 2 } }) end,
        }
        rows[#rows + 1] = {
            class = "Border",
            setup = function(widget)
                widget:SetBrushColor({ R = 0.065, G = 0.085, B = 0.10, A = 0.94 })
            end,
            children = {{
                class = "VerticalBox",
                slot = function(slot)
                    ui:layout(slot, { padding = { Left = 18, Top = 6, Right = 18, Bottom = 6 } })
                end,
                children = easeRows,
            }},
            slot = function(slot)
                ui:layout(slot, { padding = { Left = 4, Top = 2, Right = 4, Bottom = 6 } })
            end,
        }
        rows[#rows + 1] = {
            id = "status",
            create = function(owner)
                statusLabel = ui:text(owner, "body", strings.statusCurrent)
                return statusLabel
            end,
            slot = function(slot) ui:layout(slot, { padding = { Left = 8, Top = 0, Right = 8, Bottom = 6 } }) end,
        }
        rows[#rows + 1] = {
            class = "HorizontalBox",
            children = {
                {
                    id = "resetDefaults",
                    create = function(owner) return makeButton(owner, "resetDefaults", strings.reset, "neutral") end,
                    slot = function(slot)
                        ui:layout(slot, { fill = 1, padding = { Left = 10, Top = 2, Right = 10, Bottom = 2 } })
                    end,
                },
                {
                    id = "back",
                    create = function(owner) return makeButton(owner, "back", strings.back, "neutral") end,
                    slot = function(slot)
                        ui:layout(slot, { fill = 1, padding = { Left = 10, Top = 2, Right = 10, Bottom = 2 } })
                    end,
                },
            },
        }
        local tree, refs = ui:build(menu, {
            class = "Border",
            setup = function(widget)
                widget:SetBrushColor({ R = 0.025, G = 0.035, B = 0.05, A = 0.96 })
            end,
            children = {{
                class = "VerticalBox",
                slot = function(slot) ui:layout(slot, { padding = { Left = 30, Top = 12, Right = 30, Bottom = 12 } }) end,
                children = rows,
            }},
        })
        pageScope:keep(ui:mount(canvas, "settings.panel", function() return tree end, function(slot)
            ui:layout(slot, {
                anchors = { Minimum = { X = 0.075, Y = 0.03 }, Maximum = { X = 0.925, Y = 0.97 } },
                offsets = { Left = 0, Top = 0, Right = 0, Bottom = 0 },
                alignment = { X = 0, Y = 0 },
            })
        end))

        -- The game UI is large at 16:9/4K. Present the whole sheet at 82%
        -- around its own centre; Slate transforms input hit-testing with it.
        pcall(function()
            tree:SetRenderTransformPivot({ X = 0.5, Y = 0.5 })
            tree:SetRenderTransform({ Translation = { X = 0, Y = 0 }, Scale = { X = 0.82, Y = 0.82 }, Shear = { X = 0, Y = 0 } })
        end)
        -- Repaint our own hover/focus feedback from the native button events.
        -- The activation/watch machinery still lives on the original
        -- FS_Button; only the decorative content inside it has been replaced.
        if ui.watch then
            local skinEvents = {
                { "BP_OnHovered", "hover", true },
                { "BP_OnUnhovered", "hover", false },
                { "OnAddedToFocusPath", "focus", true },
                { "OnRemovedFromFocusPath", "focus", false },
            }
            for _, event in ipairs(skinEvents) do
                local okWatch, watcher = pcall(function()
                    return ui:watch("/Game/UI/UI_Style/FS_Button.FS_Button_C:" .. event[1], function(ref)
                        local address = ref:get():GetAddress()
                        local skin = skinsByAddress[address]
                        if not skin then return end
                        local target = event[2] == "hover" and skinHovered or skinFocused
                        if event[3] then target[address] = true else target[address] = nil end
                        repaintSkin(skin.key)
                    end, true)
                end)
                if okWatch and watcher then pageScope:keep(watcher) end
            end
        end

        local function refreshColumnVisibility()
            -- Zone controls only affect Replacement mode. Hide their entire
            -- column while monsters are Off or in the Full-random mode.
            -- Visibility 2 (Hidden) keeps the column's layout space, unlike 1
            -- (Collapsed), so the gameplay buttons never change width when
            -- this column appears or disappears.
            local zoneVisible = state[M.MONSTER_RANDOMIZATION_KEY] == 1
            local zoneColumn = refs.column2
            if zoneColumn and zoneColumn:IsValid() then
                zoneColumn:SetVisibility(zoneVisible and 0 or 2)
            end
        end
        local function refreshRows()
            for _, option in ipairs(OPTIONS) do
                local button = buttons[option.key]
                if button and button:IsValid() then
                    local text = optionLabel(option, state[option.key], strings)
                    setButtonCaption(option.key, button, text)
                end
            end
            local monsterButton = buttons[M.MONSTER_RANDOMIZATION_KEY]
            if monsterButton and monsterButton:IsValid() then
                local text = strings.monsterStates[state[M.MONSTER_RANDOMIZATION_KEY]]
                setButtonCaption(M.MONSTER_RANDOMIZATION_KEY, monsterButton, text)
            end
            if masterButton and masterButton:IsValid() then
                local text = easeMasterLabel()
                setButtonCaption("easeMaster", masterButton, text)
            end
            refreshColumnVisibility()
        end
        refreshColumnVisibility()
        local function setStatus(text)
            if statusLabel and statusLabel:IsValid() then
                pcall(function() statusLabel:SetText(FText(text)) end)
            end
        end
        for _, option in ipairs(OPTIONS) do
            if not option.hidden then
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
        end
        -- One button cycles the merged monster control through four states.
        pageScope:keep(ui:onActivate(buttons[M.MONSTER_RANDOMIZATION_KEY], function()
            local currentState = M.monsterRandomState(state)
            local nextState = M.nextMonsterRandomState(currentState)
            local changes = M.changesForMonsterRandomState(nextState)
            local ok, err = M.saveOptions(ctx.configPath, state, changes)
            if ok then
                state[M.MONSTER_RANDOMIZATION_KEY] = nextState
                refreshRows()
                setStatus(strings.saved(strings.options.MonsterRandomization, strings.monsterStateTexts[nextState]))
                log("saved MonsterRandomization=" .. tostring(nextState)
                    .. " (RandomizeMonsters=" .. tostring(changes.RandomizeMonsters)
                    .. ", MonsterRandomMode=" .. tostring(changes.MonsterRandomMode) .. ")")
            else
                setStatus(strings.saveFailed .. tostring(err))
                if ctx.warnOnce then ctx.warnOnce("options-monster-save", "Could not save monster randomization state: " .. tostring(err)) end
            end
        end, { optionsMenu = menu }))
        pageScope:keep(ui:onActivate(masterButton, function()
            local requested = not Ease.allEnabled(state)
            local changes = {}
            for _, key in ipairs(Ease.OPTION_KEYS) do changes[key] = requested end
            local ok, err = M.saveOptions(ctx.configPath, state, changes)
            if ok then
                refreshRows()
                setStatus(strings.saved(strings.ease.title, requested and strings.ease.allOn or strings.ease.allOff))
                log("saved Easier Experience all=" .. tostring(requested))
            else
                setStatus(strings.saveFailed .. tostring(err))
                if ctx.warnOnce then ctx.warnOnce("options-ease-save", "Could not save Easier Experience: " .. tostring(err)) end
            end
        end, { optionsMenu = menu }))
        local resetButton = refs.resetDefaults
        pageScope:keep(ui:onActivate(resetButton, function()
            local ok, err = M.saveOptions(ctx.configPath, state, DEFAULTS)
            if ok then
                state[M.MONSTER_RANDOMIZATION_KEY] = M.monsterRandomState(state)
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
        -- The native Options language row updates ActiveSystemSave.LanguageCode
        -- in place without reconstructing OptionsMenu. Poll a few times per
        -- second while the menu is live so the root caption and the page text
        -- follow a language change immediately, with no restart or reopen.
        local tickCount = 0
        if ui.watch then
            local okWatch, watcher = pcall(function()
                return ui:watch("/Game/UI/Menus/OptionsMenu.OptionsMenu_C:Tick", function(ref)
                    tickCount = tickCount + 1
                    if tickCount % 12 ~= 0 then return end
                    local newLanguage, newRaw, newSource = M.detectLanguage()
                    if newLanguage ~= language then
                        language, rawLanguage, languageSource = newLanguage, newRaw, newSource
                        strings = M.text(language)
                        refreshRootCaption()
                        log("language changed live -> " .. tostring(language)
                            .. " (" .. tostring(rawLanguage) .. " via " .. tostring(languageSource) .. ")")
                    end
                end, true)
            end)
            if okWatch and watcher then screen:keep(watcher) end
        end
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
