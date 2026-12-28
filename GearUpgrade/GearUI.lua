-- GearUpgrade window: Buy / Lv 60 / Swap views, plus the compare window. Ported from GearUpgrade's Gear tab.
local ADDON, R = ...
local format, floor, min, max = string.format, math.floor, math.min, math.max
local db = R.db
local GOLD, GREY, DIM, WHITE = "|cffffd100", "|cffa0a0a0", "|cff707070", "|cffffffff"
local BORDER = { 0.75, 0.6, 0.25 }
local PAD = 10
local money, short = R.Money, R.Short

local panel = CreateFrame("Frame", "GearUpgradeFrame", UIParent, "BackdropTemplate")
panel:SetSize(420, 300)
panel:SetPoint("CENTER", -200, 0)
panel:SetFrameStrata("MEDIUM")
panel:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                    edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
panel:SetBackdropColor(0.06, 0.06, 0.09, 0.95)
panel:SetBackdropBorderColor(BORDER[1], BORDER[2], BORDER[3], 1)
panel:EnableMouse(true) panel:SetMovable(true) panel:SetClampedToScreen(true)
panel:RegisterForDrag("LeftButton")
panel:SetScript("OnDragStart", panel.StartMoving)
panel:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    db().pos = { p, rp, x, y }
end)
panel:Hide()
if UISpecialFrames then tinsert(UISpecialFrames, "GearUpgradeFrame") end
local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
title:SetPoint("TOPLEFT", 12, -10) title:SetText("GearUpgrade")
local closeBtn = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
closeBtn:SetPoint("TOPRIGHT", -2, -2)
local GP = CreateFrame("Frame", nil, panel)
GP:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD + 2, -30)
GP:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -(PAD + 2), -30)
GP:SetHeight(10)

local fitRegion, fitQueued
local function fitHeight()
    fitQueued = false
    if not fitRegion then return end
    local top, bottom = panel:GetTop(), fitRegion:GetBottom()
    if top and bottom then panel:SetHeight(max(120, top - bottom + 14)) end
end
local function fitPanel(width, lastRegion)
    panel:SetWidth(max(380, min(460, width)))
    fitRegion = lastRegion
    fitHeight()
    if not fitQueued and C_Timer and C_Timer.After then fitQueued = true C_Timer.After(0, fitHeight) end
end

local function makeRows(parent, n, anchor, gap)
    local rows = {}
    for i = 1, n do
        local r = CreateFrame("Button", nil, parent)
        r:SetHeight(16)
        r:SetPoint("LEFT", parent, "LEFT", 0, 0)
        r:SetPoint("RIGHT", parent, "RIGHT", 0, 0)
        if i == 1 then r:SetPoint("TOP", anchor, "BOTTOM", 0, -(gap or 4)) else r:SetPoint("TOP", rows[i - 1], "BOTTOM", 0, -2) end
        r.icon = r:CreateTexture(nil, "ARTWORK") r.icon:SetSize(14, 14) r.icon:SetPoint("LEFT")
        r.left = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.left:SetPoint("LEFT", r.icon, "RIGHT", 5, 0) r.left:SetJustifyH("LEFT") r.left:SetWordWrap(false)
        r.right = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        r.right:SetPoint("RIGHT") r.right:SetJustifyH("RIGHT")
        r.mid = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.mid:SetPoint("RIGHT", r.right, "LEFT", -8, 0) r.mid:SetJustifyH("RIGHT")
        r.left:SetPoint("RIGHT", r.mid, "LEFT", -6, 0)
        local hl = r:CreateTexture(nil, "HIGHLIGHT")
        hl:SetColorTexture(1, 1, 1, 0.05)
        hl:SetAllPoints()
        r:SetScript("OnEnter", function(self)
            if not (self.link or self.bag or self.tip) then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            -- plain item info only: bag-slot tooltips are left to Blizzard's own bag buttons, so
            -- nothing GearUpgrade does can get in the way of using an item from your bags
            if self.link then GameTooltip:SetHyperlink(self.link)
            else GameTooltip:AddLine(self.tip, 1, 1, 1, true) end
            if self.lines then for _, l in ipairs(self.lines) do GameTooltip:AddLine(l[1], l[2], l[3], l[4], l[5]) end end
            if self.extra then GameTooltip:AddLine(self.extra, 0.7, 0.7, 0.7, true) end
            if self.link then GameTooltip:AddLine("Alt-click: compare with another item", 0.4, 0.8, 1) end
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", function() GameTooltip:Hide() end)
        r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        r:SetScript("OnClick", function(self, button)
            if self.link and IsModifiedClick and IsModifiedClick("CHATLINK") and ChatEdit_InsertLink then ChatEdit_InsertLink(self.link) return end
            if self.link and IsAltKeyDown and IsAltKeyDown() and R.AddToCompare then R.AddToCompare(self.link) return end
            if self.onClick then self.onClick(self, button) end
        end)
        r:Hide()
        rows[i] = r
    end
    return rows
end
-- a row is one line (name, middle, right) while that fits; in a narrow panel it becomes two (name on top, the
-- middle and right text under it) so nothing is cut off
local function layoutRow(r, two)
    if (r.two or false) == two then return end
    r.two = two
    r.icon:ClearAllPoints() r.left:ClearAllPoints() r.mid:ClearAllPoints() r.right:ClearAllPoints()
    if two then
        r:SetHeight(30)
        r.icon:SetPoint("TOPLEFT", r, "TOPLEFT", 0, -1)
        r.left:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 5, 1)
        r.left:SetPoint("TOPRIGHT", r, "TOPRIGHT", 0, 1)
        r.right:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", 0, 1)
        r.mid:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 19, 1)
        r.mid:SetPoint("BOTTOMRIGHT", r.right, "BOTTOMLEFT", -8, 0)
        r.mid:SetJustifyH("LEFT") r.mid:SetWordWrap(false)
    else
        r:SetHeight(16)
        r.icon:SetPoint("LEFT")
        r.left:SetPoint("LEFT", r.icon, "RIGHT", 5, 0)
        r.right:SetPoint("RIGHT")
        r.mid:SetPoint("RIGHT", r.right, "LEFT", -8, 0)
        r.left:SetPoint("RIGHT", r.mid, "LEFT", -6, 0)
        r.mid:SetJustifyH("RIGHT")
    end
end
local function setRow(r, icon, left, mid, right, link, extra)
    r.mid:SetWidth(0) r.right:SetWidth(0)
    layoutRow(r, false)
    if r.headerRow then r.left:SetPoint("LEFT", r.icon, "RIGHT", 5, 0) r.headerRow = nil end
    r.icon:SetTexture(icon) r.left:SetText(left or "") r.mid:SetText(mid or "") r.right:SetText(right or "")
    if (mid and mid ~= "") or (right and right ~= "") then
        local rowW = (panel:GetWidth() or 300) - 2 * (PAD or 12)
        local need = r.mid:GetStringWidth() + r.right:GetStringWidth() + 14 + 90 + (icon and 19 or 0)
        if need > rowW then layoutRow(r, true) end
    end
    r.link, r.extra, r.bag, r.slot, r.tip, r.lines, r.onClick = link, extra, nil, nil, nil, nil, nil
    r:Show()
end
local function hideRows(rows, from) for i = from or 1, #rows do rows[i]:Hide() end end
local function lastShown(rows, fallback) local l = fallback for _, r in ipairs(rows) do if r:IsShown() then l = r end end return l end

-- budget box: how much gold the plan may spend (blank = everything above your reserve)
local budgetLabel = GP:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
budgetLabel:SetPoint("TOPLEFT", 0, -29)      -- second row: the view buttons are above
budgetLabel:SetText("Budget")
local budgetBox = CreateFrame("EditBox", nil, GP, "InputBoxTemplate")
budgetBox:SetSize(46, 16)
budgetBox:SetPoint("LEFT", budgetLabel, "RIGHT", 10, 0)
budgetBox:SetAutoFocus(false)
budgetBox:SetNumeric(true)
budgetBox:SetMaxLetters(6)
local budgetHint = GP:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
budgetHint:SetPoint("LEFT", budgetBox, "RIGHT", 4, 0)
local function budgetText()
    local b = db().gearBudget
    budgetBox:SetText(b and tostring(b) or "")
    budgetHint:SetText("g")
end
-- the most gold an upgrade may cost per 1% it adds (blank: the default for your level)
local valueLabel = GP:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
valueLabel:SetPoint("LEFT", budgetHint, "RIGHT", 14, 0)
valueLabel:SetText("Max per 1%")
local valueBox = CreateFrame("EditBox", nil, GP, "InputBoxTemplate")
valueBox:SetSize(34, 16)
valueBox:SetPoint("LEFT", valueLabel, "RIGHT", 8, 0)
valueBox:SetAutoFocus(false)
valueBox:SetMaxLetters(5)
local valueHint = GP:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
valueHint:SetPoint("LEFT", valueBox, "RIGHT", 4, 0)
local function valueText()
    local v = db().gearGoldPerPct
    valueBox:SetText(v and tostring(v) or "")
    valueHint:SetText(v and "g" or format("g %s(%.1f)|r", DIM, R.GearGoldPerPct and R.GearGoldPerPct() or 0))
end
valueBox:SetScript("OnEnterPressed", function(self)
    local n = tonumber(self:GetText())
    db().gearGoldPerPct = (n and n > 0) and n or nil
    self:ClearFocus()
    valueText()
    if R.GearChanged then R.GearChanged() end
end)
valueBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() valueText() end)
valueBox:SetScript("OnEditFocusLost", function() valueText() end)
valueBox:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine("Worth it?")
    GameTooltip:AddLine("The most gold an upgrade may cost for each 1% it adds to your gear. Pricier ones aren't listed: while leveling, gear is replaced again soon. Leave it blank for the default (a tenth of your level).", 1, 1, 1, true)
    GameTooltip:Show()
end)
valueBox:SetScript("OnLeave", function() GameTooltip:Hide() end)
R.ValueBoxText = valueText
budgetBox:SetScript("OnEnterPressed", function(self)
    local n = tonumber(self:GetText())
    db().gearBudget = (n and n > 0) and n or nil
    self:ClearFocus()
    budgetText()
    if R.GearChanged then R.GearChanged() end
end)
budgetBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() budgetText() end)
budgetBox:SetScript("OnEditFocusLost", function() budgetText() end)
budgetBox:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine("Gear budget")
    GameTooltip:AddLine("The most gold the plan will spend. Type a number and press Enter. Leave it blank to use everything above your reserve.", 1, 1, 1, true)
    GameTooltip:Show()
end)
budgetBox:SetScript("OnLeave", function() GameTooltip:Hide() end)

local gearHead = GP:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
gearHead:SetPoint("TOPLEFT", budgetLabel, "BOTTOMLEFT", 0, -8) gearHead:SetPoint("RIGHT") gearHead:SetJustifyH("LEFT")
local gearRows = makeRows(GP, 30, gearHead, 6)
local gearOpen = {}     -- slot key -> showing its alternatives
local gearFoot = GP:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
gearFoot:SetJustifyH("LEFT")
gearFoot:SetWordWrap(true)
gearFoot:SetText("|cff33ff33Green|r buy now  -  |cffffd100Gold|r a quest in your log rewards it  -  |cffff7777Red|r save up  -  Gray: later level. The auction house opens a shopping list for the green ones. Prices: lowest listing (TradeSkillMaster, or Auctionator's last scan).")
local rescan = CreateFrame("Button", nil, GP, "UIPanelButtonTemplate")
rescan:SetSize(70, 18)
rescan:SetText("Rescan")
rescan:SetScript("OnClick", function()
    local planning = db().gearMode == "60" or db().gearMode == "plan"
    if not planning and R.GearScan.state == "scanning" then return end     -- already scanning
    if planning then R.PrepStart() else R.GearStart() end
    R.RenderTab()
end)
-- three views: Buy (upgrades to buy now), Lv 60 (what to work toward), Swap (your other spec's gear)
local MODES = {
    { "now", "Buy", "Upgrades you can buy now, within your budget" },
    { "60", "Lv 60", "The best gear to work toward for level 60, per slot, scored for your spec at 60: dungeon drops and dungeon quests (Dungeon Journal addon) and the auction house" },
    { "plan", "Plan", "Every slot at your target level: the best item found, and the best enchant or armor kit for it by your stat weights" },
    { "swap", "Swap", "The best gear you already own (worn, bags, bank) for each of your specs, and what to change when you switch" },
}
local modeButtons = {}
for i, m in ipairs(MODES) do
    local b = CreateFrame("Button", nil, GP, "UIPanelButtonTemplate")
    b:SetSize(50, 20)
    b:SetText(m[2])
    b:SetScript("OnClick", function()
        db().gearMode = m[1]
        if (m[1] == "60" or m[1] == "plan") and R.Prep.state == "idle" then R.PrepStart() end
        R.RenderTab()
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(m[2])
        GameTooltip:AddLine(m[3], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    modeButtons[i] = b
end
local targetLabel = GP:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
targetLabel:SetText("Target level")
local targetBox = CreateFrame("EditBox", nil, GP, "InputBoxTemplate")
targetBox:SetSize(28, 16) targetBox:SetAutoFocus(false) targetBox:SetNumeric(true) targetBox:SetMaxLetters(2)
targetBox:SetPoint("TOPRIGHT", GP, "TOPRIGHT", -80, -2)
targetLabel:SetPoint("RIGHT", targetBox, "LEFT", -6, 0)
local function targetText() targetBox:SetText(tostring(R.TargetLevel())) end
targetBox:SetScript("OnEnterPressed", function(self)
    local n = tonumber(self:GetText())
    db().targetLevel = (n and n >= 1 and n <= 80 and n ~= 60) and n or nil
    self:ClearFocus() targetText()
    if R.Prep then R.PrepStart() end
    R.RenderTab()
end)
targetBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() targetText() end)
targetBox:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine("Target level")
    GameTooltip:AddLine("The level this view plans gear for: 60 by default. A twink stuck at level 19 types 19 to see the best gear it can get for that level, from dungeons near it and the auction house.", 1, 1, 1, true)
    GameTooltip:Show()
end)
targetBox:SetScript("OnLeave", function() GameTooltip:Hide() end)
local modeBtn = modeButtons[1]          -- the left-most, for anchoring

-- one gear row: the item, what it adds, its price, and a tooltip comparing it with what you wear
-- a short price for gear rows: 54g 70s, 5g, 70s
local function coin(c)
    if not c or c <= 0 then return "" end
    local g, sv = floor(c / 10000), floor(c / 100) % 100
    if g >= 100 then return format("%dg", g) end
    if g >= 1 then return sv > 0 and format("%dg %ds", g, sv) or format("%dg", g) end
    return sv > 0 and format("%ds", sv) or format("%dc", floor(c % 100))
end

local function fillGearRow(row, it, val, kind, priceColor, hitAfter, prefix, hint)
    local p = { hitAfter = hitAfter }
    local total = R.TotalScore and R.TotalScore() or 0
    local pct = total > 0 and val / total * 100 or nil
    local up = pct and format("|cff33ff33+%.1f%%|r", pct) or format("|cff33ff33+%d|r", floor(val + 0.5))
    local price = priceColor .. coin(it.cost) .. "|r"
    if kind == "later" then price = price .. format(" |cffa0a0a0L%d|r", it.minLevel or 0) end
    setRow(row, it.icon, (prefix or "") .. (it.link or ("item " .. it.id)), up, price, it.link, hint)
    row.mid:SetWidth(44)
    row.right:SetWidth(kind == "later" and 70 or 52)
    -- tooltip: what it adds to you as a whole, what it replaces, and the stat-by-stat difference
    local L = { { " " } }
    L[#L + 1] = { format("GearUpgrade: +%d points%s%s", floor(val + 0.5),
        pct and format(" (+%.1f%% of your gear's %d)", pct, floor(total + 0.5)) or "", it.empty and ", fills an empty slot" or ""), 0.2, 1, 0.2 }
    if R.HitNow and (it.dh or 0) ~= 0 then
        local cap = R.HitCap()
        local now = R.HitNow()
        local planHit = R.gearPlan and R.PlanHit(R.gearPlan) or now
        local function hc(h) return h >= cap and "|cff33ff33" or "|cffff7777" end
        L[#L + 1] = { format("Hit: this item %s%s%%. You: %s%.0f%%|r now, %s%.0f%%|r with %s (need %.1f%% to stop missing)",
            it.dh > 0 and "+" or "", floor(it.dh * 10 + 0.5) / 10, hc(now), now, hc(p.hitAfter or now), p.hitAfter or now,
            kind == "buy" and "the whole plan" or "this and the plan", cap), 1, 1, 1, true }
        -- the planned items that make up lost hit
        if it.dh < 0 and kind == "buy" then
            local help = {}
            for _, q in pairs(R.gearPlan or {}) do if q ~= it and (q.dh or 0) > 0 then help[#help + 1] = (q.link or "?") .. format(" +%s%%", floor(q.dh * 10 + 0.5) / 10) end end
            if #help > 0 then L[#L + 1] = { "Made up by " .. table.concat(help, ", "), 0.4, 1, 0.4, true } end
        end
        if now >= cap and it.dh > 0 then L[#L + 1] = { "You're already at the cap, so this hit adds little.", 1, 0.8, 0.3, true } end
    end
    local ok, replaced, lines = pcall(R.ScoreBreakdown, it.link, it.slot)
    if ok and replaced then
        L[#L + 1] = { #replaced > 0 and ("Replaces " .. table.concat(replaced, " + ")) or "Fills an empty slot", 1, 1, 1 }
        for j, l in ipairs(lines) do
            if j > 8 then break end
            local good = l[3] > 0.05 or (l[3] >= -0.05 and l[2] > 0)
            L[#L + 1] = { format("  %s%s %s  =  %s%.1f pts", l[2] > 0 and "+" or "", (l[2] % 1 == 0) and format("%d", l[2]) or format("%.1f", l[2]),
                l[1], l[3] >= 0 and "+" or "", l[3]), good and 0.4 or 1, good and 1 or 0.4, 0.4 }
        end
        L[#L + 1] = { "Points use RestedXP's weights, with hit past the cap worth little. On-hit and \"Equip:\" effects aren't counted.", 0.6, 0.6, 0.6, true }
    end
    local src = it.id and R.ItemSources and R.ItemSources(it.id)
    if src then L[#L + 1] = { src, 0.7, 0.7, 1, true } end
    row.lines = L
end

local renderGear
local prepOpen = {}
local function prepTotal(w)
    local t = 0
    for slot = 1, 18 do
        local l = slot ~= 4 and GetInventoryItemLink("player", slot)
        if l then t = t + (R.WithWeights(w, R.ItemScore, l) or 0) end
    end
    return t
end

local function renderPrep()
    local P = R.Prep
    if P.state == "idle" then R.PrepStart() end
    hideRows(gearRows)
    budgetLabel:Hide() budgetBox:Hide() budgetHint:Hide() valueLabel:Hide() valueBox:Hide() valueHint:Hide()
    gearHead:ClearAllPoints()
    gearHead:SetPoint("TOPLEFT", GP, "TOPLEFT", 0, -28) gearHead:SetPoint("RIGHT", GP, "RIGHT", 0, 0)
    if P.state == "scanning" then
        gearHead:SetText(format("Level %d prep: looking through %d / %d items...", R.TargetLevel(), P.done, P.total))
    elseif P.state == "blocked" then
        gearHead:SetText("|cffff5555Can't build the level " .. R.TargetLevel() .. " list:|r " .. (P.why or "?"))
    else
        local w = P.weights
        gearHead:SetText(format("Level " .. R.TargetLevel() .. " prep for %s%s", w and (w.Spec or "your spec") or "?",
            P.why and ("\n|cffffaa33" .. P.why .. "|r") or "") .. format("\n%sBest per slot vs what you wear, scored at level " .. R.TargetLevel() .. ". Click a slot for more.|r", GREY))
    end
    local total = P.weights and prepTotal(P.weights) or 0
    local n = 0
    for _, s in ipairs(R.PrepPicks()) do
        local open = prepOpen[s.slot]
        for i, it in ipairs(s.items) do
            if i > 1 and not open then break end
            n = n + 1
            if n > #gearRows then break end
            local row = gearRows[n]
            local pct = total > 0 and it.gain / total * 100 or nil
            local up = pct and format("|cff33ff33+%.1f%%|r", pct) or ""
            local src = it.source or ""
            local short = src == "Auction house" and (R.Money(it.cost or 0) ~= "" and ("AH " .. R.Money(it.cost)) or "AH")
                          or src:match("^Quest") and (src:match("bring help") and "|cffffd100quest, help|r" or "|cffffd100quest|r") or ("|cffa0a0ff" .. R.Short(src:match("^([^:]+)") or src, 18) .. "|r")
            local label = i == 1 and format("%s%-9s|r ", GREY, s.name) or "            |cffa0a0a0or|r "
            setRow(row, it.icon, label .. (it.link or it.name or ("item " .. it.id)), up, short, it.link,
                src .. ((it.minLevel or 0) > UnitLevel("player") and format("  (level %d)", it.minLevel) or ""))
            if type(row.vs) == "table" then row.vs:Hide() row.vsArrow:Hide() end
            row.onClick = function(_, button)
                if button == "LeftButton" then prepOpen[s.slot] = not prepOpen[s.slot] or nil renderGear() end
            end
        end
    end
    if n == 0 and P.state == "done" then
        gearHead:SetText(gearHead:GetText() .. "\n" .. WHITE .. "Nothing found that beats what you wear.|r")
    end
    gearFoot:SetText("Sources: quest rewards (built-in classic list, Forever may differ), dungeon loot (Dungeon Journal addon, if installed) and the auction house. Hover an item for where it comes from.")
    gearFoot:ClearAllPoints()
    gearFoot:SetPoint("TOPLEFT", lastShown(gearRows, gearHead), "BOTTOMLEFT", 0, -8)
    gearFoot:SetPoint("RIGHT", GP, "RIGHT", 0, 0)
    fitPanel(420 * (db().textScale or 1), gearFoot)
end
-- the Plan view: one item per slot (the best found, else what you wear) and the best enchant for it
local function renderPlan()
    local P = R.Prep
    if P.state == "idle" then R.PrepStart() end
    hideRows(gearRows)
    budgetLabel:Hide() budgetBox:Hide() budgetHint:Hide() valueLabel:Hide() valueBox:Hide() valueHint:Hide()
    gearHead:ClearAllPoints()
    gearHead:SetPoint("TOPLEFT", GP, "TOPLEFT", 0, -28) gearHead:SetPoint("RIGHT", GP, "RIGHT", 0, 0)
    if P.state == "scanning" then
        gearHead:SetText(format("Level %d plan: looking through %d / %d items...", R.TargetLevel(), P.done, P.total))
    elseif P.state == "blocked" then
        gearHead:SetText("|cffff5555Can't build the plan:|r " .. (P.why or "?"))
    else
        gearHead:SetText(format("Level %d plan, best item and enchant per slot.", R.TargetLevel()))
    end
    local best = {}
    for _, s in ipairs(R.PrepPicks()) do best[s.slot] = s.items end
    -- a two-hander takes both hands: plan it, or the best pair, whichever adds more
    local two, one, off
    for _, r in ipairs(P.results or {}) do
        if r.slot == 17 then if not off or r.gain > off.gain then off = r end
        elseif r.slot == 16 then
            local _, _, _, _, _, _, _, _, loc = ((C_Item and C_Item.GetItemInfo) or GetItemInfo)(r.link)
            if loc == "INVTYPE_2HWEAPON" then if not two or r.gain > two.gain then two = r end
            elseif not one or r.gain > one.gain then one = r end
        end
    end
    local bothHands = two and two.gain > (one and one.gain or 0) + (off and off.gain or 0)
    if two then best[16] = { bothHands and two or one } end
    if bothHands then best[17] = nil end
    local n = 0
    local function nextRow() n = n + 1 return gearRows[n] end
    local info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    for _, slot in ipairs({ 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 13, 16, 17, 18 }) do
        local it = best[slot] and best[slot][1]
        local link = it and it.link or not (bothHands and slot == 17) and GetInventoryItemLink("player", slot) or nil
        local row = nextRow()
        if not row then break end
        local src = it and (it.source or "") or "worn now"
        local short = not it and "|cffa0a0a0worn|r" or (src:match("^Quest") and "|cffffd100quest|r")
            or (src == "Auction house" and "AH") or "|cffa0a0ffdungeon|r"
        setRow(row, link and ((C_Item and C_Item.GetItemIconByID) and C_Item.GetItemIconByID(tonumber(link:match("item:(%d+)")) or 0)),
            format("%s%-9s|r ", GREY, R.SLOT_NAMES[slot] or "?") .. (link or (GREY .. (bothHands and slot == 17 and "taken by the two-hander|r" or "empty|r"))), "", link and short or "", link, link and src or nil)
        local ilvl, loc
        if link then
            local _, _, _, level, _, _, _, _, equipLoc = info(link)
            ilvl, loc = level, equipLoc
        end
        local list, note = R.BestEnchants(slot, ilvl, loc, P.weights)
        if link and list[1] then
            local er = nextRow()
            if not er then break end
            local e = list[1]
            setRow(er, nil, "            |cff66ccff+ " .. e.name .. "|r", "", e.src == "F" and "" or GREY .. "classic|r")
            local tip = { { "Scored with your stat weights: +" .. floor(e.points + 0.5) .. " points", 0.4, 1, 0.4 } }
            for i = 2, math.min(#list, 3) do tip[#tip + 1] = { "Next: " .. list[i].name, 1, 1, 1 } end
            tip[#tip + 1] = { e.src == "F" and "From a WoW Forever guide, not checked in game."
                or "Classic value: check the tooltip in game, Forever may differ.", 1, 0.8, 0.3, true }
            if note then tip[#tip + 1] = { note, 0.6, 0.6, 0.6, true } end
            er.tip, er.lines = e.name, tip
        end
    end
    gearFoot:SetText("Enchant numbers are partly classic values and may differ on Forever. Hover a line for details. Items: built-in quest list, Dungeon Journal (if installed), auction house.")
    gearFoot:ClearAllPoints()
    gearFoot:SetPoint("TOPLEFT", lastShown(gearRows, gearHead), "BOTTOMLEFT", 0, -8)
    gearFoot:SetPoint("RIGHT", GP, "RIGHT", 0, 0)
    fitPanel(440 * (db().textScale or 1), gearFoot)
end

local function renderSwap()
    hideRows(gearRows)
    budgetLabel:Hide() budgetBox:Hide() budgetHint:Hide() valueLabel:Hide() valueBox:Hide() valueHint:Hide()
    gearHead:ClearAllPoints()
    gearHead:SetPoint("TOPLEFT", GP, "TOPLEFT", 0, -28) gearHead:SetPoint("RIGHT", GP, "RIGHT", 0, 0)
    local mine, other = R.MySpec and R.MySpec(), R.OtherSpec and R.OtherSpec()
    local n = 0
    local function section(spec, title)
        local list, hasBank, _, loading = R.SwapList(spec)
        n = n + 1
        if n > #gearRows then return end
        local h = gearRows[n]
        setRow(h, nil, GOLD .. title .. "|r", "", loading and "|cffffaa33loading items...|r" or #list == 0 and "|cff33ff33nothing to change|r" or format("%d change%s", #list, #list > 1 and "s" or ""))
        if type(h.vs) == "table" then h.vs:Hide() h.vsArrow:Hide() end
        for _, c in ipairs(list) do
            n = n + 1
            if n > #gearRows then return end
            local r = gearRows[n]
            local where = c.item.where == "bank" and "|cffffaa33bank|r" or (c.item.where == "bags" and "bags" or "worn")
            setRow(r, (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(tonumber(c.item.link:match("item:(%d+)")) or 0)),
                format("%s%-9s|r ", GREY, R.SLOT_NAMES[c.slot] or "?") .. (c.item.link or "?"), "", where, c.item.link,
                c.worn and ("Instead of " .. c.worn) or "Fills an empty slot")
            if type(r.vs) == "table" then r.vs:Hide() r.vsArrow:Hide() end
        end
        return hasBank
    end
    local hasBank = mine and section(mine, format("Now (%s): better gear you own", mine))
    if other then section(other, format("If you switch to %s", other)) end
    -- cheap auction house buys for the other spec, on their own small budget
    local os = R.OffSpecScan
    if other and os then
        if os.state == "idle" then R.OffSpecStart() end
        n = n + 1
        if n <= #gearRows then
            local h = gearRows[n]
            local picks, spent, cap = R.OffSpecPicks()
            local right = os.state == "scanning" and format("looking... %d/%d", os.done, os.total)
                or os.state == "blocked" and ("|cffff5555" .. (os.why or "?") .. "|r")
                or (#picks == 0 and "nothing cheap" or format("%s of %s", money(spent), money(cap)))
            setRow(h, nil, GOLD .. format("Cheap buys for %s", other) .. "|r", "", right, nil,
                format("Auction house upgrades for %s over the best you own for it, planned on %s (/gearup gear offspec N to change).",
                    other, money(cap)))
            if type(h.vs) == "table" then h.vs:Hide() h.vsArrow:Hide() end
            for _, r in ipairs(picks) do
                n = n + 1
                if n > #gearRows then break end
                local row = gearRows[n]
                setRow(row, r.icon, format("%s%-9s|r ", GREY, R.SLOT_NAMES[r.slot] or "?") .. (r.link or "?"),
                    "", "|cff33ff33" .. money(r.cost) .. "|r", r.link,
                    r.empty and "Fills an empty slot for this spec." or "Better than the best you own for this spec.")
                if type(row.vs) == "table" then row.vs:Hide() row.vsArrow:Hide() end
            end
        end
    end
    gearHead:SetText(format("Gear swap for your specs, from what you wear, your bags and your bank.%s",
        hasBank == nil and "\n|cffffaa33No bank copy yet: open your bank once.|r" or ""))
    gearFoot:SetText("Bank items: get them out before you need them. Nothing is moved or equipped for you.")
    gearFoot:ClearAllPoints()
    gearFoot:SetPoint("TOPLEFT", lastShown(gearRows, gearHead), "BOTTOMLEFT", 0, -8)
    gearFoot:SetPoint("RIGHT", GP, "RIGHT", 0, 0)
    fitPanel(400 * (db().textScale or 1), gearFoot)
end


renderGear = function()
    rescan:ClearAllPoints()
    rescan:SetPoint("TOPRIGHT", GP, "TOPRIGHT", 0, 0)
    -- the three views sit together on the left of the top row, Rescan on the right; the budget has the row below
    rescan:SetSize(70, 20)
    for i = 1, #modeButtons do
        local b = modeButtons[i]
        b:ClearAllPoints()
        if i == 1 then b:SetPoint("TOPLEFT", GP, "TOPLEFT", 0, 0) else b:SetPoint("LEFT", modeButtons[i - 1], "RIGHT", 3, 0) end
        b:SetEnabled(MODES[i][1] ~= (db().gearMode or "now"))
    end
    rescan:SetShown(db().gearMode ~= "swap")
    local planning = db().gearMode == "60" or db().gearMode == "plan"
    targetLabel:SetShown(planning) targetBox:SetShown(planning)
    if not targetBox:HasFocus() then targetText() end
    modeButtons[2]:SetText("Lv " .. R.TargetLevel())
    if db().gearMode == "60" then return renderPrep() end
    if db().gearMode == "plan" then return renderPlan() end
    if db().gearMode == "swap" then return renderSwap() end
    budgetLabel:Show() budgetBox:Show() budgetHint:Show() valueLabel:Show() valueBox:Show() valueHint:Show()
    gearHead:ClearAllPoints()
    gearHead:SetPoint("TOPLEFT", budgetLabel, "BOTTOMLEFT", 0, -8) gearHead:SetPoint("RIGHT")
    local scan = R.GearScan
    if scan.state == "idle" then R.GearStart() end
    hideRows(gearRows)
    local w = R.Weights and R.Weights()
    local scored = w and format("%sScored for %s (%s)|r", GREY, w.Spec or "your class", w.Title or w.Kind or "?") or ""
    if scan.state == "scanning" then
        -- while it scans, just the progress: planning a list from half the results every half second is the slow part
        if scan.phase == "filter" then
            gearHead:SetText(format("Narrowing the auction house list to what you could use...\n%s", scored))
        else
            gearHead:SetText(format("Checking %d auction house items you could use...  %d / %d\n%s", scan.total, scan.done, scan.total, scored))
        end
        gearFoot:SetText("")
        gearFoot:ClearAllPoints()
        gearFoot:SetPoint("TOPLEFT", gearHead, "BOTTOMLEFT", 0, -8)
        gearFoot:SetPoint("RIGHT", GP, "RIGHT", 0, 0)
        if not budgetBox:HasFocus() then budgetText() end
        if not valueBox:HasFocus() then valueText() end
        fitPanel(390 * (db().textScale or 1), gearFoot)
        return
    end
    local picks, budget, planned = R.GearPicks()
    if scan.state == "blocked" then
        gearHead:SetText("|cffff5555Can't build the list:|r " .. (scan.why or "?"))
    else
        gearHead:SetText(scored .. (R.GearBudget() and "" or format("%s, keeping %s back|r", GREY, coin(R.GearReserve())))
            .. "\n|cff66ccffAlt-click two items to compare them|r")
    end
    local tagColor = { buy = "|cff33ff33", save = "|cffff7777", later = "|cffa0a0a0", quest = "|cffffd100", owned = "|cff66ccff" }
    local hidden = 0
    for _ in pairs(R.GearHidden()) do hidden = hidden + 1 end
    local n = 0
    local function nextRow() n = n + 1 return gearRows[n] end
    -- the list in groups, each under a short heading
    local counts = {}
    for _, p in ipairs(picks) do counts[p.kind] = (counts[p.kind] or 0) + 1 end
    local HEAD = {
        owned = function() return "Put these on", "you own them" end,
        buy   = function() return "Buy now", format("%s of %s", coin(planned) ~= "" and coin(planned) or "0", coin(budget) ~= "" and coin(budget) or "0g") end,
        quest = function() return "From quests in your log", "" end,
        save  = function() return "Save up for", "" end,
        later = function() return "Later levels", "" end,
    }
    -- each group folds up under its heading (click it); the "save up" and "later" groups start folded, since they're
    -- the far-off pieces
    local FOLD_DEFAULT = { save = true, later = true }
    local function isFolded(kind)
        local f
        if type(db().gearFold) == "table" then f = db().gearFold[kind] end
        if f == nil then return FOLD_DEFAULT[kind] or false end
        return f
    end
    local lastKind, folded
    for _, p in ipairs(picks) do
        if n >= #gearRows - 1 then break end
        if p.kind ~= lastKind and HEAD[p.kind] then
            lastKind = p.kind
            local title, right = HEAD[p.kind]()
            local h = nextRow()
            local fk = p.kind
            folded = isFolded(fk)
            setRow(h, nil, (folded and "|cffa0a0a0+|r " or "|cffa0a0a0-|r ") .. (tagColor[p.kind] or GOLD) .. format("%s (%d)", title, counts[p.kind] or 0) .. "|r", "", GREY .. right .. "|r",
                nil, folded and "Click to show these." or "Click to fold these away.")
            h.left:SetPoint("LEFT", h.icon, "LEFT", 0, 0)
            h.headerRow = true
            h.onClick = function()
                if type(db().gearFold) ~= "table" then db().gearFold = {} end
                db().gearFold[fk] = not isFolded(fk)
                renderGear()
            end
        end
        if not folded then
        local it, key = p.item, p.key
        local alts = p.alts or {}
        local pinned = R.gearPins[key] == it.id
        local open = gearOpen[key]
        local prefix = #alts > 0 and (open and "|cffa0a0a0- |r" or "|cffa0a0a0+ |r") or "   "
        local hint = (#alts > 0 and (open and "Click: hide the alternatives." or format("Click: the next %d best for this slot.", math.min(#alts, 2))) or "No other upgrades for this slot.")
            .. (pinned and "  Right-click: let GearUpgrade choose again." or "  Right-click: hide this item from the list.")
        local row = nextRow()
        if p.kind == "owned" then
            hint = (it.owned == "bank" and "You have this in your bank (as of your last visit): put it on, no need to buy. " or
                    "You have this in your bags: put it on, no need to buy. ") .. hint
        end
        if p.kind == "quest" then
            prefix, hint = "   ", p.notTaken
                and format("Reward of \"%s\", a quest the route has you pick up here: no need to buy this slot.", p.quest or "?")
                or format("Reward%s from your quest \"%s\": no need to buy this slot.", p.choice and " (one of the choices)" or "", p.quest or "?")
        end
        fillGearRow(row, it, p.value or it.gain or 0, p.kind, tagColor[p.kind], p.hitAfter,
            prefix .. (pinned and "|cff66ccff*|r " or ""), hint)
        if p.kind == "quest" then row.right:SetText("|cffffd100quest|r") end
        if p.kind == "owned" then row.right:SetText(it.owned == "bank" and "|cff66ccffbank|r" or "|cff66ccffbags|r") end
        row.onClick = function(_, button)
            if button == "RightButton" then
                if pinned then R.GearUnpin(key) else R.GearHide(it.id) end
            else
                gearOpen[key] = not gearOpen[key] or nil
                renderGear()
            end
        end
        if open then
            -- what's left to spend if this slot's pick were swapped for an alternative
            local room = budget - planned + (p.kind == "buy" and it.cost or 0)
            for ai_i, a in ipairs(alts) do
                if n >= #gearRows or ai_i > 2 then break end      -- the top three for the slot: the pick and two more
                local ar = nextRow()
                local ai = a.item
                fillGearRow(ar, ai, a.value, "alt", ai.cost <= room and "|cff33ff33" or "|cffff7777", nil, "      |cffa0a0a0or|r ",
                    "Click: use this one for the slot instead (the rest of the plan adjusts).")
                ar.onClick = function(_, button)
                    if button == "LeftButton" then gearOpen[key] = nil R.GearPin(key, ai.id) end
                end
            end
        end
        end
    end
    gearFoot:SetText(GREY .. "Click a heading to fold it  -  Click an item: the next best for its slot  -  Right-click: hide  -  Hover: why"
        .. (hidden > 0 and format("\n%d hidden: /gearup gear unhide", hidden) or "")
        .. ((counts.buy or 0) > 0 and "\nThe Buy now items open as a shopping list at the auction house." or "") .. "|r")
    local last = lastShown(gearRows, gearHead)
    gearFoot:ClearAllPoints()
    gearFoot:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -8)
    gearFoot:SetPoint("RIGHT", GP, "RIGHT", 0, 0)
    rescan:ClearAllPoints()
    rescan:SetPoint("TOPRIGHT", GP, "TOPRIGHT", 0, 0)
    if not budgetBox:HasFocus() then budgetText() end
    fitPanel(390 * (db().textScale or 1), gearFoot)
end

R.GearChanged = function() if panel:IsShown() then renderGear() end end
R.PrepChanged = function() if panel:IsShown() and (db().gearMode == "60" or db().gearMode == "plan") then renderGear() end end
R.RenderTab = function() renderGear() end
local gearAcc = 0
local ticker = CreateFrame("Frame")
ticker:SetScript("OnUpdate", function(_, dt)
    gearAcc = gearAcc + dt
    if gearAcc < 1 or not panel:IsShown() then return end
    gearAcc = 0
    local scanning = (R.GearScan and R.GearScan.state == "scanning") or ((db().gearMode == "60" or db().gearMode == "plan") and R.Prep and R.Prep.state == "scanning")
    if R.GearDone and R.GearScan.state == "done" then R.GearDone() end
    if scanning then pcall(renderGear) end
end)

-- ------------------------------------------------------------ weights window ---
-- where "is it better" comes from: your Pawn scale, RestedXP, the built-in estimates, or numbers you type
local WW
local CUSTOM_STATS = {
    { "ITEM_MOD_STRENGTH_SHORT", "Strength" }, { "ITEM_MOD_AGILITY_SHORT", "Agility" }, { "ITEM_MOD_STAMINA_SHORT", "Stamina" },
    { "ITEM_MOD_INTELLECT_SHORT", "Intellect" }, { "ITEM_MOD_SPIRIT_SHORT", "Spirit" }, { "RESISTANCE0_NAME", "Armor" },
    { "ITEM_MOD_DAMAGE_PER_SECOND_SHORT", "Weapon DPS" }, { "ITEM_MOD_ATTACK_POWER_SHORT", "Attack power" },
    { "ITEM_MOD_CRIT_RATING_SHORT", "Crit %" }, { "ITEM_MOD_HIT_RATING_SHORT", "Hit %" },
    { "STAT_SPELLDAMAGE", "Spell damage" }, { "ITEM_MOD_SPELL_HEALING_DONE", "Healing" }, { "ITEM_MOD_POWER_REGEN0_SHORT", "Mana per 5" },
}
local SOURCES = {
    { "pawn", "Pawn", "Use one of your Pawn scales (set its numbers in Pawn, for example from WoWSims)" },
    { "auto", "RestedXP", "RestedXP's stat weights for your class, spec and level (built-in estimates if RestedXP isn't installed)" },
    { "builtin", "Built-in", "GearUpgrade's own rough estimates for your class and spec" },
    { "custom", "Custom", "Your own numbers, typed below (a stat worth 1 = one point of that stat)" },
}
local function buildWeights()
    WW = CreateFrame("Frame", "GearUpgradeWeights", UIParent, "BackdropTemplate")
    WW:SetSize(300, 340)
    WW:SetPoint("CENTER", 220, 0)
    WW:SetFrameStrata("DIALOG")
    WW:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                     edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    WW:SetBackdropColor(0.06, 0.06, 0.09, 0.98)
    WW:SetBackdropBorderColor(BORDER[1], BORDER[2], BORDER[3], 1)
    WW:EnableMouse(true) WW:SetMovable(true) WW:SetClampedToScreen(true)
    WW:RegisterForDrag("LeftButton")
    WW:SetScript("OnDragStart", WW.StartMoving) WW:SetScript("OnDragStop", WW.StopMovingOrSizing)
    if UISpecialFrames then tinsert(UISpecialFrames, "GearUpgradeWeights") end
    local t = WW:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    t:SetPoint("TOPLEFT", 12, -10) t:SetText("Stat weights")
    CreateFrame("Button", nil, WW, "UIPanelCloseButton"):SetPoint("TOPRIGHT", -2, -2)
    WW.btns = {}
    for i, s in ipairs(SOURCES) do
        local b = CreateFrame("Button", nil, WW, "UIPanelButtonTemplate")
        b:SetSize(66, 20)
        b:SetPoint("TOPLEFT", 10 + (i - 1) * 70, -32)
        b:SetText(s[2])
        b:SetScript("OnClick", function() R.cdb().weightSource = s[1] R.WeightsChanged() R.RefreshWeights() end)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM") GameTooltip:AddLine(s[2]) GameTooltip:AddLine(s[3], 1, 1, 1, true) GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        WW.btns[i] = b
    end
    WW.info = WW:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    WW.info:SetPoint("TOPLEFT", 12, -58) WW.info:SetWidth(276) WW.info:SetJustifyH("LEFT")
    WW.scale = CreateFrame("Button", nil, WW, "UIPanelButtonTemplate")
    WW.scale:SetSize(276, 20) WW.scale:SetPoint("TOPLEFT", 12, -96)
    WW.scale:SetScript("OnClick", function()
        local list = R.PawnScales()
        if #list == 0 then return end
        local cur = 0
        for i, e in ipairs(list) do if e.name == (R.cdb().pawnScale or R.pawnUsed) then cur = i end end
        R.cdb().pawnScale = list[cur % #list + 1].name
        R.WeightsChanged() R.RefreshWeights()
    end)
    WW.boxes = {}
    for i, st in ipairs(CUSTOM_STATS) do
        local lab = WW:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        lab:SetPoint("TOPLEFT", 14 + ((i - 1) % 2) * 140, -124 - floor((i - 1) / 2) * 22)
        lab:SetText(st[2])
        local eb = CreateFrame("EditBox", nil, WW, "InputBoxTemplate")
        eb:SetSize(44, 16) eb:SetPoint("LEFT", lab, "LEFT", 76, 0) eb:SetAutoFocus(false) eb:SetMaxLetters(7)
        eb.key = st[1]
        eb:SetScript("OnEnterPressed", function(self)
            local d = R.cdb()
            d.customWeights = d.customWeights or {}
            d.customWeights[self.key] = tonumber(self:GetText())
            self:ClearFocus()
            d.weightSource = "custom"
            R.WeightsChanged() R.RefreshWeights()
        end)
        eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() R.RefreshWeights() end)
        WW.boxes[#WW.boxes + 1] = { lab = lab, eb = eb }
    end
    WW.copy = CreateFrame("Button", nil, WW, "UIPanelButtonTemplate")
    WW.copy:SetSize(276, 20) WW.copy:SetPoint("BOTTOMLEFT", 12, 10)
    WW.copy:SetText("Copy the current weights into Custom")
    WW.copy:SetScript("OnClick", function()
        local w = R.Weights and R.Weights()
        if not w then return end
        local d = R.cdb()
        d.customWeights = {}
        for _, st in ipairs(CUSTOM_STATS) do if type(w[st[1]]) == "number" then d.customWeights[st[1]] = w[st[1]] end end
        d.weightSource = "custom"
        R.WeightsChanged() R.RefreshWeights()
    end)
    WW:Hide()
end
function R.RefreshWeights()
    if not WW then return end
    local src = R.WeightSource()
    for i, s in ipairs(SOURCES) do WW.btns[i]:SetEnabled(s[1] ~= src) end
    local w = R.Weights and R.Weights()
    local lines = { "Using: " .. WHITE .. (w and (w.Title or w.Kind or "?") or "nothing") .. "|r" }
    if src == "pawn" then
        local n = #R.PawnScales()
        if n == 0 then lines[#lines + 1] = "|cffff7777Pawn isn't installed, or has no scale for your class. Using RestedXP / built-in instead.|r"
        else lines[#lines + 1] = GREY .. "Weights are read from the Pawn scale below. Change them in Pawn and they follow." .. "|r" end
    end
    WW.info:SetText(table.concat(lines, "\n"))
    WW.scale:SetShown(src == "pawn")
    WW.scale:SetText("Pawn scale: " .. (R.cdb().pawnScale or R.pawnUsed or "none") .. "  (click for the next)")
    local cw = R.cdb().customWeights or {}
    for _, b in ipairs(WW.boxes) do
        b.lab:SetShown(src == "custom") b.eb:SetShown(src == "custom")
        if not b.eb:HasFocus() then b.eb:SetText(cw[b.eb.key] and tostring(cw[b.eb.key]) or "") end
    end
    WW.copy:SetShown(src ~= "custom" or true)
end
function R.ShowWeights()
    if not WW then buildWeights() end
    WW:SetShown(not WW:IsShown())
    R.RefreshWeights()
end
local wbtn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
wbtn:SetSize(66, 18) wbtn:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -28, -8) wbtn:SetText("Weights")
wbtn:SetScript("OnClick", function() R.ShowWeights() end)
wbtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM") GameTooltip:AddLine("Stat weights")
    GameTooltip:AddLine("Choose where the numbers come from: your Pawn scale, RestedXP, built-in estimates or your own.", 1, 1, 1, true) GameTooltip:Show()
end)
wbtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

function R.ShowWindow(mode)
    if mode then db().gearMode = mode end
    local p = db().pos
    if p and not panel.placed then panel:ClearAllPoints() panel:SetPoint(p[1], UIParent, p[2], p[3], p[4]) panel.placed = true end
    panel:Show()
    renderGear()
end
function R.ToggleWindow()
    if panel:IsShown() then panel:Hide() else R.ShowWindow() end
end
panel:SetScript("OnShow", function() db().gearShown = true end)
panel:SetScript("OnHide", function() db().gearShown = false end)

-- ------------------------------------------------------------------ compare ---
-- Two items side by side: what each adds over what you wear (the Gear tab's score), stat by stat, price, and the
-- hit cap. /gearup compare, then shift-click the two items into the chat line.
local CMP
local CMP_ROWS = 16
local function buildCompare()
    CMP = CreateFrame("Frame", "GearUpgradeCompare", UIParent, "BackdropTemplate")
    CMP:SetSize(460, 200)
    CMP:SetPoint("CENTER", 0, 80)
    CMP:SetFrameStrata("DIALOG")
    CMP:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                      edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    CMP:SetBackdropColor(0.06, 0.06, 0.09, 0.98)
    CMP:SetBackdropBorderColor(BORDER[1], BORDER[2], BORDER[3], 1)
    CMP:EnableMouse(true) CMP:SetMovable(true) CMP:SetClampedToScreen(true)
    CMP:RegisterForDrag("LeftButton")
    CMP:SetScript("OnDragStart", CMP.StartMoving)
    CMP:SetScript("OnDragStop", CMP.StopMovingOrSizing)
    if UISpecialFrames then tinsert(UISpecialFrames, "GearUpgradeCompare") end
    local close = CreateFrame("Button", nil, CMP, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -2, -2)
    CMP.title = CMP:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    CMP.title:SetPoint("TOPLEFT", 14, -12) CMP.title:SetText("Compare")
    -- the two items: alt-click one in the Gear or Vendor/AH list, or drop one from your bags onto a slot
    CMP.slots = {}
    for i = 1, 2 do
        local b = CreateFrame("Button", nil, CMP)
        b:SetSize(110, 30)
        b:SetPoint("TOPLEFT", CMP, "TOPLEFT", 8 + 196 + (i - 1) * 114, -8)
        b.bg = b:CreateTexture(nil, "BACKGROUND") b.bg:SetAllPoints() b.bg:SetColorTexture(1, 1, 1, 0.06)
        b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        b.text:SetPoint("TOPLEFT", 3, -3) b.text:SetPoint("BOTTOMRIGHT", -3, 3) b.text:SetJustifyH("CENTER")
        b.text:SetWordWrap(true)
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        local function take(self)
            local kind, _, link = GetCursorInfo()
            if kind == "item" and link then
                ClearCursor()
                CMP.links[self.idx] = link
                R.ShowCompare()
            end
        end
        b:SetScript("OnReceiveDrag", take)
        b:SetScript("OnClick", function(self, button)
            if GetCursorInfo() then return take(self) end
            if button == "RightButton" then CMP.links[self.idx] = nil R.ShowCompare() end
        end)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            local l = CMP.links[self.idx]
            if l then GameTooltip:SetHyperlink(l) GameTooltip:AddLine("Right-click: clear", 0.4, 0.8, 1)
            else GameTooltip:SetText("Empty") GameTooltip:AddLine("Alt-click gear in your bags or in the Gear or Vendor/AH list, or drop one from your bags here.", 1, 1, 1, true) end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        b.idx = i
        CMP.slots[i] = b
    end
    CMP.links = {}
    local function cell(parent, w, just)
        local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fs:SetWidth(w) fs:SetJustifyH(just) fs:SetWordWrap(false)
        return fs
    end
    CMP.rows = {}
    for r = 1, CMP_ROWS do
        local row = CreateFrame("Frame", nil, CMP)
        row:SetHeight(17)
        row:SetPoint("TOPLEFT", CMP, "TOPLEFT", 8, -44 - (r - 1) * 17)
        row:SetPoint("RIGHT", CMP, "RIGHT", -8, 0)
        row.bg = row:CreateTexture(nil, "BACKGROUND") row.bg:SetAllPoints()
        row.a = cell(row, 190, "LEFT") row.a:SetPoint("LEFT", 6, 0)
        row.b = cell(row, 110, "RIGHT") row.b:SetPoint("LEFT", row.a, "RIGHT", 4, 0)
        row.c = cell(row, 110, "RIGHT") row.c:SetPoint("LEFT", row.b, "RIGHT", 4, 0)
        CMP.rows[r] = row
    end
    CMP.foot = CMP:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    CMP.foot:SetJustifyH("LEFT") CMP.foot:SetWidth(430)
    CMP:Hide()
end

-- Alt-click a piece of gear in your bags (Blizzard's or Bagnon's) or on your character to add it to the comparison.
-- A post-hook on the game's modified-click handler: it only reads the link, the click itself goes on as normal.
-- Skipped while a trade, mail, vendor or auction window is open, where a modified click may mean something else.
if hooksecurefunc and rawget(_G, "HandleModifiedItemClick") then
    hooksecurefunc("HandleModifiedItemClick", function(link)
        if not (IsAltKeyDown and IsAltKeyDown()) or (IsShiftKeyDown and IsShiftKeyDown())
           or (IsControlKeyDown and IsControlKeyDown()) then return end
        if type(link) ~= "string" or not link:find("item:", 1, true) then return end
        for _, n in ipairs({ "TradeFrame", "MailFrame", "SendMailFrame", "MerchantFrame", "AuctionHouseFrame", "AuctionFrame" }) do
            local f = rawget(_G, n)
            if f and f.IsShown and f:IsShown() then return end
        end
        local equip = (C_Item and C_Item.IsEquippableItem) or rawget(_G, "IsEquippableItem")
        if equip and not equip(link) then return end
        if R.AddToCompare then pcall(R.AddToCompare, link) end
    end)
end

--- add an item to the comparison (the first empty side, else it replaces the older one) and show it
function R.AddToCompare(link)
    if not CMP then buildCompare() end
    local L = CMP.links
    if not L[1] then L[1] = link elseif not L[2] then L[2] = link else L[1], L[2] = L[2], link end
    R.ShowCompare()
end

function R.ShowCompare(la, lb)
    if not CMP then buildCompare() end
    if la then CMP.links[1] = la end
    if lb then CMP.links[2] = lb end
    la, lb = CMP.links[1], CMP.links[2]
    for i = 1, 2 do
        local l = CMP.links[i]
        local nm = l and ((C_Item and C_Item.GetItemInfo) or GetItemInfo)(l)
        CMP.slots[i].text:SetText(l and (nm or "item") or (GREY .. (i == 1 and "first item" or "second item") .. "|r"))
    end
    if not (la and lb) then
        for _, row in ipairs(CMP.rows) do row:Hide() end
        CMP.foot:ClearAllPoints()
        CMP.foot:SetPoint("TOPLEFT", CMP, "TOPLEFT", 14, -50)
        CMP.foot:SetText("Alt-click gear in your bags, on your character, or in the Gear or Vendor/AH list (or drop one on a slot above) to add it. " ..
            "Two items: they're compared side by side.")
        CMP:SetHeight(110)
        CMP:Show()
        return
    end
    local total = R.TotalScore and R.TotalScore() or 0
    local function info(link)
        local name, _, quality = ((C_Item and C_Item.GetItemInfo) or GetItemInfo)(link)
        local ratio, slot, _, gain = R.CompareToWorn(link)
        local _, lines = R.ScoreBreakdown(link, nil)
        local id = tonumber(link:match("item:(%d+)"))
        local cost = id and R.GearPrice and R.HasPrices and R.HasPrices() and R.GearPrice(id) or nil
        local hit = R.ItemStats and (R.ItemStats(link) or {}).ITEM_MOD_HIT_RATING_SHORT or 0
        local color = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality] and ITEM_QUALITY_COLORS[quality].hex or WHITE
        return { name = name and (color .. name .. "|r") or link, gain = gain, slot = slot, lines = lines or {}, cost = cost, hit = hit or 0,
                 pct = (gain and total > 0) and gain / total * 100 or nil, ratio = ratio }
    end
    local A, B = info(la), info(lb)
    -- every stat either has, with each item's points (stat x its weight)
    local rows, byName = {}, {}
    for side, it in ipairs({ A, B }) do
        for _, l in ipairs(it.lines) do
            local e = byName[l[1]]
            if not e then e = { name = l[1] } byName[l[1]] = e rows[#rows + 1] = e end
            e[side] = l
        end
    end
    table.sort(rows, function(x, y)
        local function m(e) return math.max(math.abs(e[1] and e[1][3] or 0), math.abs(e[2] and e[2][3] or 0)) end
        return m(x) > m(y)
    end)
    local list = { { head = true, a = GREY .. "Stat (points to you)|r", b = "", c = "" } }
    local function fmtLine(l)
        if not l then return GREY .. "-|r" end
        local v = l[2]
        local vs = (math.abs(v - math.floor(v)) > 0.01) and format("%.1f", v) or tostring(math.floor(v + 0.5))
        return format("%s %s(%+.1f)|r", vs, GREY, l[3])
    end
    for _, e in ipairs(rows) do
        if #list >= CMP_ROWS - 4 then break end
        list[#list + 1] = { a = e.name, b = fmtLine(e[1]), c = fmtLine(e[2]) }
    end
    local function pctTxt(it) return it.pct and format("%s%+.1f%%|r", it.pct > 0 and "|cff33ff33" or "|cffff5555", it.pct) or (GREY .. "?|r") end
    list[#list + 1] = { sep = true, a = GOLD .. "Upgrade over what you wear|r", b = pctTxt(A), c = pctTxt(B) }
    list[#list + 1] = { a = "Auction price", b = A.cost and coin(A.cost) or (GREY .. "-|r"), c = B.cost and coin(B.cost) or (GREY .. "-|r") }
    local per = R.GearGoldPerPct and R.GearGoldPerPct()
    local function perTxt(it)
        if not (it.cost and it.pct and it.pct > 0) then return GREY .. "-|r" end
        local g = it.cost / 10000 / it.pct
        return format("%s%.1fg|r", (per and g <= per) and "|cff33ff33" or "|cffff9933", g)
    end
    list[#list + 1] = { a = "Gold per 1% gained", b = perTxt(A), c = perTxt(B) }
    for r = 1, CMP_ROWS do
        local row, e = CMP.rows[r], list[r]
        if e then
            row.a:SetText(e.a) row.b:SetText(e.b) row.c:SetText(e.c)
            row.bg:SetColorTexture(1, 1, 1, (e.head or e.sep) and 0.08 or (r % 2 == 0 and 0.03 or 0))
            row:Show()
        else row:Hide() end
    end
    -- the verdict, and the hit cap (hit past the melee cap is worth little while questing)
    local notes = {}
    if A.pct and B.pct then
        local better, worse = A, B
        if B.pct > A.pct then better, worse = B, A end
        notes[#notes + 1] = format("%s is the bigger upgrade, by %.1f%% of your gear.", better.name, better.pct - worse.pct)
    end
    if R.HitNow and R.HitCap then
        local now, cap = R.HitNow(), R.HitCap()
        for _, it in ipairs({ A, B }) do
            if it.hit > 0 and now + it.hit > cap then
                notes[#notes + 1] = format("%s: %.1f%% of its hit would be past your %.1f%% melee cap: worth little while questing "
                    .. "(spells against bosses and higher-level mobs still use some).", it.name, now + it.hit - cap, cap)
            end
        end
        if #notes < 3 then notes[#notes + 1] = format("%sYour hit now: %.1f%% of %.1f%%. Hit and crit are per 1%%; points = stat x weight.|r", GREY, now, cap) end
    end
    local shown = math.min(CMP_ROWS, #list)
    CMP.foot:ClearAllPoints()
    CMP.foot:SetPoint("TOPLEFT", CMP, "TOPLEFT", 14, -50 - shown * 17)
    CMP.foot:SetText(table.concat(notes, "\n"))
    CMP:SetHeight(50 + shown * 17 + (CMP.foot:GetStringHeight() or 30) + 20)
    CMP:Show()
end
