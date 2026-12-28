-- GearUpgrade core: saved settings, helpers the gear files share, the slash command and the minimap button.
-- Nothing here plays for you: it shows information and advice only. Buying is always your own click.
local ADDON, R = ...
local format, floor = string.format, math.floor

local function db()
    GearUpgradeDB = GearUpgradeDB or {}
    return GearUpgradeDB
end
R.db = db
-- settings that differ per character (stat weights): stored in the per-character saved variable
function R.cdb() GearUpgradeCharDB = GearUpgradeCharDB or {} return GearUpgradeCharDB end

local function short(s, n) s = tostring(s or "") if #s > n then return s:sub(1, n - 3) .. "..." end return s end
local function money(c)
    if not c or c <= 0 then return "" end
    if TSM_API and TSM_API.FormatMoneyString then
        local ok, s = pcall(TSM_API.FormatMoneyString, floor(c))
        if ok then return s end
    end
    local g, s, cc = floor(c / 10000), floor(c / 100) % 100, floor(c % 100)
    return g > 0 and format("%dg %ds", g, s) or (s > 0 and format("%ds %dc", s, cc) or format("%dc", cc))
end
R.Money, R.Short = money, short
R.MarkDirty = function() end        -- (the shopping list asks the main window to redraw: nothing to do here)

local function say(s) print("|cfff2c14eGearUpgrade:|r " .. s) end

-- ----------------------------------------------------------------- slash ---
SLASH_GEARUPGRADE1 = "/gearup"
SlashCmdList.GEARUPGRADE = function(msg)
    local rest = (msg or ""):lower()
    local d = db()
    local cmd = rest:match("^%s*(%S*)") or ""
    if cmd == "help" then
        say("/gearup - show or hide the window     /gearup buy | 60 | plan | swap - open a view     /gearup compare - the compare window")
        say("/gearup budget 25 - spend at most 25g     /gearup reserve 10 - keep 10g back     /gearup offspec 5 - other spec cheap buys budget")
        say("/gearup value 5 - at most 5g for each 1% an item adds     /gearup unhide - bring back hidden items     /gearup shop - the auction house shopping list on or off     /gearup minimap - the minimap button on or off     /gearup weights - choose where stat weights come from")
        return
    end
    if rest:find("unhide") then R.GearUnhideAll() say("every hidden gear item is back in the list") end
    local b = rest:match("budget%s*(%S*)")
    if b == "" then say(d.gearBudget and format("gear budget: %dg (0 switches it off)", d.gearBudget) or "no gear budget set (all but your reserve)")
    elseif b then
        d.gearBudget = (tonumber(b) or 0) > 0 and tonumber(b) or nil
        say(d.gearBudget and format("gear budget: %dg", d.gearBudget) or "gear budget off (all but your reserve)")
    end
    local ob = tonumber(rest:match("offspec%s+(%d+)"))
    if ob then
        d.offspecBudget = ob
        if R.OffSpecScan then R.OffSpecScan.state = "idle" end
        say(format("other spec cheap buys: up to %dg in all", ob))
    end
    local n = tonumber(rest:match("reserve%s+(%d+)"))
    if n then d.gearReserve = n say(format("keeping %dg back when choosing gear", n)) end
    if cmd == "shop" then d.shop = d.shop == false say("auction house shopping list " .. (d.shop and "on" or "off")) return end
    if cmd == "market" then
        d.gearPrice = d.gearPrice ~= "market" and "market" or nil
        say("pricing gear at " .. (d.gearPrice == "market" and "TSM market value" or "the lowest listing"))
        if R.GearStart then R.GearStart() end
        return
    end
    if cmd == "value" then
        local v = tonumber(rest:match("value%s+([%d%.]+)"))
        d.gearGoldPerPct = (v and v > 0) and v or nil
        say(format("an upgrade may cost up to %.1fg for each 1%% it adds", R.GearGoldPerPct()))
        if R.GearChanged then R.GearChanged() end
        return
    end
    if cmd == "stats" then R.StatReport(say) return end
    if cmd == "minimap" then d.noMinimap = not d.noMinimap if R.UpdateMinimap then R.UpdateMinimap() end say("minimap button " .. (d.noMinimap and "off" or "on")) return end
    if cmd == "compare" then
        local links = {}
        for l in (msg or ""):gmatch("|H(item:[^|]+)|h") do links[#links + 1] = l end
        R.ShowCompare(links[1], links[2])
        return
    end
    local tl = tonumber(rest:match("target%s+(%d+)"))
    if tl then d.targetLevel = (tl ~= 60) and tl or nil if R.PrepStart then R.PrepStart() end say("target level for the plan view: " .. R.TargetLevel()) R.ShowWindow("60") return end
    if cmd == "weights" then R.ShowWeights() return end
    if cmd == "buy" or cmd == "now" then R.ShowWindow("now") return end
    if cmd == "60" then R.ShowWindow("60") if R.Prep and R.Prep.state == "idle" then R.PrepStart() end return end
    if cmd == "plan" then R.ShowWindow("plan") return end
    if cmd == "swap" then R.ShowWindow("swap") return end
    if cmd == "" and rest == "" then R.ToggleWindow() return end
    R.ShowWindow()
end

-- ---------------------------------------------------------- minimap button ---
local mb = CreateFrame("Button", "GearUpgradeMinimapButton", Minimap)
mb:SetSize(31, 31)
mb:SetFrameStrata("MEDIUM") mb:SetFrameLevel(8)
mb:RegisterForClicks("LeftButtonUp", "RightButtonUp")
mb:RegisterForDrag("LeftButton")
local ring = mb:CreateTexture(nil, "OVERLAY")
ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder") ring:SetSize(53, 53) ring:SetPoint("TOPLEFT")
local ic = mb:CreateTexture(nil, "ARTWORK")
ic:SetTexture("Interface\\Icons\\INV_Chest_Plate06") ic:SetSize(20, 20) ic:SetPoint("CENTER", 0, 1)
mb:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
local function place()
    local a = math.rad(db().minimapAngle or 215)
    mb:ClearAllPoints()
    mb:SetPoint("CENTER", Minimap, "CENTER", 80 * math.cos(a), 80 * math.sin(a))
end
function R.UpdateMinimap() place() mb:SetShown(not db().noMinimap) end
mb:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", function()
        local mx, my = Minimap:GetCenter()
        local cx, cy = GetCursorPosition()
        local s = Minimap:GetEffectiveScale()
        db().minimapAngle = math.deg(math.atan2(cy / s - my, cx / s - mx))
        place()
    end)
end)
mb:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
mb:SetScript("OnClick", function(_, button)
    if button == "RightButton" then R.ShowWindow("swap") else R.ToggleWindow() end
end)
mb:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("GearUpgrade")
    GameTooltip:AddLine("Click: show or hide the gear window", 1, 1, 1)
    GameTooltip:AddLine("Right-click: gear swap view", 1, 1, 1)
    GameTooltip:AddLine("Drag: move this button", 0.7, 0.7, 0.7)
    GameTooltip:Show()
end)
mb:SetScript("OnLeave", function() GameTooltip:Hide() end)

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function()
    R.UpdateMinimap()
    if db().gearShown and R.ShowWindow then R.ShowWindow() end
end)
