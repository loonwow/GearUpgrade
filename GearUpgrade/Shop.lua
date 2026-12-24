-- Gear shopping list at the auction house.
-- When you open the auction house, a small window lists the upgrades in your gear plan with their size and about what they cost
-- (your price add-on's lowest listing). GearUpgrade never searches or buys by itself: shift-click a row to put the item's name in
-- the auction house's search box, then search and buy it there yourself.
local ADDON, R = ...
local format, floor, min, max = string.format, math.floor, math.min, math.max

R.boughtSlots = R.boughtSlots or {}   -- slot key -> item link, bought this session (waiting in the mailbox)

local function secret(v) return issecretvalue and issecretvalue(v) end
local function money(c) return R.Money and R.Money(c) or tostring(c) end
local function db() return R.db() end

-- ------------------------------------------------------------------- window ---
local f = CreateFrame("Frame", "GearUpgradeShop", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
f:SetSize(380, 100)
f:SetFrameStrata("HIGH")
f:SetClampedToScreen(true)
f:SetMovable(true)
f:EnableMouse(true)
f:RegisterForDrag("LeftButton")
f:SetScript("OnDragStart", f.StartMoving)
f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint(1)
    db().shopPos = { p, rp, x, y }
end)
f:Hide()
local U = R.UI
U.Box(f)
U.Head(f)
R.ShopFrame = f

local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
title:SetPoint("TOPLEFT", 12, -10)
U.Color(title, U.T.gold)
title:SetText("GearUpgrade: upgrades to buy")
local close = U.Close(f)
local sub = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -15)
sub:SetPoint("RIGHT", f, "RIGHT", -10, 0)
sub:SetJustifyH("LEFT")
local foot = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
foot:SetJustifyH("LEFT")
foot:SetPoint("RIGHT", f, "RIGHT", -10, 0)
foot:SetText("|cff9a9aadShift-click an item to search for it in the auction house.|r")
-- TradeSkillMaster: every item on the list as one search, to copy into TSM's Shopping tab (one search, your clicks)
local tsmBox = U.Edit(f, 100, 18)
tsmBox:SetAutoFocus(false)
tsmBox:SetFontObject("GameFontHighlightSmall")
tsmBox:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
tsmBox:SetScript("OnMouseUp", function(self) self:SetFocus() self:HighlightText() end)
tsmBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
tsmBox:SetScript("OnTextChanged", function(self, user) if user and self.text then self:SetText(self.text) self:HighlightText() end end)
local tsmLabel = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
tsmLabel:SetJustifyH("LEFT")
tsmLabel:SetText("|cff9a9aadAll of them in TSM: click the box, Ctrl+C, paste into TSM's Shopping search.|r")
tsmBox:Hide() tsmLabel:Hide()

-- ------------------------------------------------------------------- state ---
local list = {}          -- { pick, state = "idle" or "bought" }
local waiting            -- the gear list was still being worked out when the window opened

local rows = {}
local render

local function makeRow(i)
    local r = CreateFrame("Frame", nil, f)
    r:SetHeight(20)
    r:SetPoint("LEFT", 10, 0)
    r:SetPoint("RIGHT", -10, 0)
    if i == 1 then r:SetPoint("TOP", sub, "BOTTOM", 0, -8) else r:SetPoint("TOP", rows[i - 1], "BOTTOM", 0, -2) end
    r.icon = r:CreateTexture(nil, "ARTWORK") r.icon:SetSize(18, 18) r.icon:SetPoint("LEFT")
    r.price = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.price:SetPoint("RIGHT")
    r.price:SetJustifyH("RIGHT")
    r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.name:SetPoint("LEFT", r.icon, "RIGHT", 5, 0)
    r.name:SetPoint("RIGHT", r.price, "LEFT", -6, 0)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    local hover = CreateFrame("Frame", nil, r)
    hover:SetPoint("TOPLEFT") hover:SetPoint("BOTTOMRIGHT", r.price, "BOTTOMRIGHT")
    hover:EnableMouse(true)
    hover:SetScript("OnEnter", function(self)
        local e = r.entry
        if not e then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        local link = e.pick.item.link
        if link then GameTooltip:SetHyperlink(link) end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(format("Planned at %s (%s lowest price)", money(e.pick.item.cost), R.HasPrices and R.HasPrices() or "auction"), 0.7, 0.7, 0.7)
        if e.state == "bought" then GameTooltip:AddLine("Bought: it's in your mailbox.", 1, 0.8, 0.3, true) end
        GameTooltip:AddLine("Shift-click: search for it in the auction house", 0.4, 0.8, 1)
        GameTooltip:Show()
    end)
    hover:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- shift-click: the item's name into the auction house search box (or a link into chat), like in your bags
    hover:SetScript("OnMouseUp", function(_, button)
        local e = r.entry
        if not (e and button == "LeftButton" and IsShiftKeyDown and IsShiftKeyDown()) then return end
        local link = e.pick.item.link
        if not link then return end
        local name = ((C_Item and C_Item.GetItemInfo) or GetItemInfo)(link) or link:match("%[(.-)%]")
        local AHF = rawget(_G, "AuctionHouseFrame")
        local box = AHF and AHF:IsShown() and AHF.SearchBar and AHF.SearchBar.SearchBox
        if box and name then
            box:SetText(name)
            box:SetFocus()
            box:HighlightText(0, 0)
        elseif ChatEdit_InsertLink then
            ChatEdit_InsertLink(link)
        end
    end)
    rows[i] = r
    return r
end

-- --------------------------------------------------------------------- drawing ---

render = function()
    local spend = R.GearSpendable and R.GearSpendable() or 0
    local left = 0
    for _, e in ipairs(list) do if e.state ~= "bought" then left = left + e.pick.item.cost end end
    local scan = R.GearScan or {}
    if #list > 0 then sub:SetText(format("Upgrades from your gear plan. Budget %s, about %s for all.", money(spend), money(left)))
    elseif waiting then
        sub:SetText(scan.phase == "load" and (scan.total or 0) > 0 and format("Working out your upgrades: %d%%", (scan.done or 0) / scan.total * 100)
            or "Working out your upgrades...")
    elseif scan.state == "blocked" then sub:SetText("No list: " .. tostring(scan.why))
    else sub:SetText("Nothing in your gear plan to buy right now.") end
    foot:SetShown(#list > 0)
    for i, e in ipairs(list) do
        local r = rows[i] or makeRow(i)
        r.entry = e
        local it = e.pick.item
        r.icon:SetTexture(it.icon)
        r.name:SetText((it.link or ("item " .. it.id)):gsub("|h%[(.-)%]|h", "|h%1|h") ..
            (e.state == "bought" and " |cff5fd08abought|r" or ""))
        -- how big an upgrade, and about what it costs (your price add-on's lowest listing)
        local total = R.TotalScore and R.TotalScore() or 0
        local pct = (total > 0 and (e.pick.value or it.gain)) and (e.pick.value or it.gain) / total * 100 or nil
        local cost = it.cost or 0
        r.price:SetText((pct and format("|cff5fd08a+%.1f%%|r  ", pct) or "") ..
            (cost > spend and "|cfff0716b" or "|cfff2c14e") .. money(cost) .. "|r")
        r:Show()
    end
    for i = #list + 1, #rows do rows[i]:Hide() end
    local last = list[#list] and rows[#list] or sub
    foot:ClearAllPoints()
    foot:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -8)
    foot:SetPoint("RIGHT", f, "RIGHT", -10, 0)
    local bottomRegion = foot
    if TSM_API and #list > 0 then
        local names = {}
        for _, e in ipairs(list) do
            local it = e.pick.item
            local nm = it.link and (((C_Item and C_Item.GetItemInfo) or GetItemInfo)(it.link) or it.link:match("%[(.-)%]"))
            if nm then names[#names + 1] = nm .. "/exact" end
        end
        tsmBox.text = table.concat(names, ";")
        tsmBox:SetText(tsmBox.text)
        tsmBox:SetCursorPosition(0)
        tsmLabel:ClearAllPoints()
        tsmLabel:SetPoint("TOPLEFT", foot, "BOTTOMLEFT", 0, -8)
        tsmLabel:SetPoint("RIGHT", f, "RIGHT", -10, 0)
        tsmBox:ClearAllPoints()
        tsmBox:SetPoint("TOPLEFT", tsmLabel, "BOTTOMLEFT", 6, -2)
        tsmBox:SetPoint("RIGHT", f, "RIGHT", -12, 0)
        tsmLabel:Show() tsmBox:Show()
        bottomRegion = tsmBox
    else
        tsmLabel:Hide() tsmBox:Hide()
    end
    local top, bottom = f:GetTop(), bottomRegion:GetBottom()
    f:SetHeight((top and bottom) and (top - bottom + 10) or (60 + 22 * #list))
end
R.ShopList = function() return list end

--- fill the list from the gear plan's "buy now" picks
function R.ShopOpen()
    -- never looked yet this session: this is where the list is needed, so work it out now (in small steps, out of combat)
    if R.GearScan and R.GearScan.state == "idle" and R.GearStart then R.GearStart() end
    waiting = R.GearScan and R.GearScan.state == "scanning"
    wipe(list)
    local picks = R.GearPicks and R.GearPicks() or {}
    for _, p in ipairs(picks) do
        if p.kind == "buy" then list[#list + 1] = { pick = p, state = "idle" } end
    end
    f:ClearAllPoints()
    local pos = db().shopPos
    if pos then f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else f:SetPoint("LEFT", UIParent, "LEFT", 40, 60) end
    f:Show()
    render()
end

-- the list fills in when the gear plan is ready
local tick = 0
f:SetScript("OnUpdate", function(_, dt)
    if not waiting then return end
    tick = tick + dt
    if tick < 0.5 then return end
    tick = 0
    if R.GearScan.state == "scanning" then render() else R.ShopOpen() end
end)

--- the game's own "You won an auction for X" line: X is taken care of (and its slot, until you put something on)
function R.ShopWon(text)
    local won = rawget(_G, "ERR_AUCTION_WON_S")
    if type(won) ~= "string" or type(text) ~= "string" then return end
    local name = text:match("^" .. won:gsub("[%(%)%.%+%-%*%?%[%]%^%$]", "%%%0"):gsub("%%s", "(.+)") .. "$")
    if not name then return end
    for _, e in ipairs(list) do
        local mine = e.pick.item.name or (e.pick.item.link or ""):match("%[(.-)%]")
        if e.state ~= "bought" and mine and name:find(mine, 1, true) then
            e.state = "bought"
            R.boughtSlots[tostring(e.pick.key)] = e.pick.item.link or true
            if R.GearChanged then R.GearChanged() end
            if f:IsShown() then render() end
            return e
        end
    end
end

-- ---------------------------------------------------------------------- events ---
local ev = CreateFrame("Frame")
for _, name in ipairs({ "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "CHAT_MSG_SYSTEM", "PLAYER_EQUIPMENT_CHANGED" }) do
    pcall(ev.RegisterEvent, ev, name)
end
ev:SetScript("OnEvent", function(_, event, a)
    if event == "AUCTION_HOUSE_SHOW" then
        if db().shop ~= false then R.ShopOpen() end
    elseif event == "AUCTION_HOUSE_CLOSED" then
        f:Hide() waiting = nil
    elseif event == "CHAT_MSG_SYSTEM" then
        if #list > 0 and not secret(a) then R.ShopWon(a) end
    elseif event == "PLAYER_EQUIPMENT_CHANGED" then
        -- you put something on: that slot is no longer waiting on a purchase
        if not secret(a) and a then
            R.boughtSlots[tostring(a)] = nil
            local link = GetInventoryItemLink and GetInventoryItemLink("player", a)
            local worn = type(link) == "string" and link:match("item:(%d+)")
            for k, v in pairs(R.boughtSlots) do
                if worn and type(v) == "string" and v:match("item:(%d+)") == worn then R.boughtSlots[k] = nil end
            end
        end
    end
end)
