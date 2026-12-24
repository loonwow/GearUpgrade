-- One look for every GearUpgrade window: dark flat panels, one gold accent, thin 1px lines.
-- Colors and sizes are the shared "Golden look" (design/GoldenTheme.lua, v1) also used by the sister add-ons: change them in T.
-- Loaded first, so the windows can use R.UI while they are built. Drawing only: nothing here reads or changes the game.
local ADDON, R = ...
local WHITE = "Interface\\Buttons\\WHITE8X8"
local T = {
    bg     = { 0.063, 0.067, 0.090, 0.97 },   -- window
    head   = { 0.094, 0.102, 0.137, 1 },      -- title bar, footer
    raised = { 0.129, 0.141, 0.188, 1 },      -- buttons, inputs, the current step
    line   = { 0.196, 0.212, 0.278, 1 },      -- borders and dividers
    text   = { 0.925, 0.914, 0.882, 1 },
    muted  = { 0.604, 0.604, 0.678, 1 },      -- labels, hints
    gold   = { 0.949, 0.757, 0.306, 1 },      -- accent: title, open tab, main button
    good   = { 0.373, 0.816, 0.541, 1 },
    bad    = { 0.941, 0.443, 0.420, 1 },
    info   = { 0.435, 0.702, 0.949, 1 },
    warn   = { 0.910, 0.580, 0.298, 1 },
    xp     = { 0.620, 0.400, 0.860, 1 },
    stripe = { 1, 1, 1, 0.030 },              -- every second row
    hover  = { 0.949, 0.757, 0.306, 0.10 },
    PAD = 12, HEAD_H = 28, BTN_H = 20,
}
local U = { T = T }
R.UI = U

function U.Paint(tex, c, alpha) tex:SetColorTexture(c[1], c[2], c[3], alpha or c[4] or 1) return tex end
function U.Color(fs, c) fs:SetTextColor(c[1], c[2], c[3], c[4] or 1) return fs end

--- a flat fill with a 1px line around it (the frame needs "BackdropTemplate"; without it nothing is drawn)
function U.Box(f, fill, edge, alpha)
    if not f.SetBackdrop then return end
    fill, edge = fill or T.bg, edge or T.line
    f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    f:SetBackdropColor(fill[1], fill[2], fill[3], alpha or fill[4])
    f:SetBackdropBorderColor(edge[1], edge[2], edge[3], edge[4])
end

--- a 1px divider
function U.Line(parent, layer) local t = parent:CreateTexture(nil, layer or "ARTWORK") U.Paint(t, T.line) t:SetHeight(1) return t end

--- the hover tint of rows and links
function U.Hover(b) local t = b:CreateTexture(nil, "HIGHLIGHT") U.Paint(t, T.hover) t:SetAllPoints() return t end

--- a small X, drawn as text so it needs no artwork
function U.Close(f, onClick, size)
    local x = CreateFrame("Button", nil, f)
    x:SetSize(size or T.HEAD_H, size or T.HEAD_H)
    x:SetPoint("TOPRIGHT", -1, -1)
    x.text = x:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    x.text:SetPoint("CENTER") x.text:SetText("X")
    U.Color(x.text, T.muted)
    x:SetScript("OnEnter", function() U.Color(x.text, T.bad) end)
    x:SetScript("OnLeave", function() U.Color(x.text, T.muted) end)
    x:SetScript("OnClick", onClick or function() f:Hide() end)
    return x
end

--- the title strip across the top, with the gold edge that marks the add-on. Returns the strip and the gold edge.
function U.Head(f, height)
    height = height or T.HEAD_H
    local bar = f:CreateTexture(nil, "BORDER")
    U.Paint(bar, T.head)
    bar:SetPoint("TOPLEFT", 1, -1) bar:SetPoint("TOPRIGHT", -1, -1) bar:SetHeight(height)
    local mark = f:CreateTexture(nil, "ARTWORK")
    U.Paint(mark, T.gold)
    mark:SetPoint("TOPLEFT", 1, -1) mark:SetSize(3, height)
    local under = U.Line(f)
    under:SetPoint("TOPLEFT", bar, "BOTTOMLEFT") under:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT")
    return bar, mark
end

--- a flat button. Works like the game's own: SetText, SetEnabled. Call b:Paint() after SetEnabled when `on` marks the open view.
function U.Button(parent, label, width, height)
    local b = CreateFrame("Button", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    b:SetSize(width, height or T.BTN_H)
    U.Box(b, T.raised, T.line)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.text:SetPoint("CENTER")
    b:SetFontString(b.text)
    b:SetText(label or "")
    U.Hover(b)
    function b:Paint(on)
        U.Color(self.text, on and T.gold or T.text)
        if self.SetBackdropBorderColor then
            local c = on and T.gold or T.line
            self:SetBackdropBorderColor(c[1], c[2], c[3], 1)
        end
    end
    b:Paint(false)
    return b
end

--- a flat text box
function U.Edit(parent, width, height)
    local e = CreateFrame("EditBox", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    e:SetSize(width, height or 18)
    e:SetFontObject("GameFontHighlightSmall")
    e:SetTextInsets(5, 5, 0, 0)
    U.Box(e, T.raised, T.line)
    return e
end
--- a gold edge while you type in it (call after the box's own scripts are set)
function U.EditFocus(e)
    local function edge(c) if e.SetBackdropBorderColor then e:SetBackdropBorderColor(c[1], c[2], c[3], 1) end end
    e:HookScript("OnEditFocusGained", function() edge(T.gold) end)
    e:HookScript("OnEditFocusLost", function() edge(T.line) end)
end

--- a plus or minus sign for things that fold, drawn from two lines
function U.Fold(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(9, 9)
    f.h = f:CreateTexture(nil, "ARTWORK") U.Paint(f.h, T.muted) f.h:SetSize(7, 1) f.h:SetPoint("CENTER")
    f.v = f:CreateTexture(nil, "ARTWORK") U.Paint(f.v, T.muted) f.v:SetSize(1, 7) f.v:SetPoint("CENTER")
    function f:Set(folded) self.v:SetShown(folded and true or false) end
    return f
end

--- a section heading you can click to fold: "- COMING UP   8"
function U.Section(parent, height)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(height or 16)
    b.fold = U.Fold(b)
    b.fold:SetPoint("LEFT", 0, 0)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.text:SetPoint("LEFT", b.fold, "RIGHT", 5, 0)
    b.text:SetJustifyH("LEFT")
    U.Color(b.text, T.muted)
    b:RegisterForClicks("LeftButtonUp")
    return b
end

--- a thin progress bar: bar:Set(0.4, color)
function U.Bar(parent, height)
    local f = CreateFrame("Frame", nil, parent)
    f:SetHeight(height or 4)
    f.bg = f:CreateTexture(nil, "BACKGROUND") U.Paint(f.bg, T.line) f.bg:SetAllPoints()
    f.fill = f:CreateTexture(nil, "ARTWORK")
    f.fill:SetPoint("TOPLEFT") f.fill:SetPoint("BOTTOMLEFT")
    function f:Set(part, c)
        part = math.max(0, math.min(1, part or 0))
        U.Paint(self.fill, c or T.good)
        self.part = part
        self.fill:SetWidth(math.max(0.01, (self:GetWidth() or 0) * part))
        self.fill:SetShown(part > 0)
    end
    f:SetScript("OnSizeChanged", function(self, w) if self.part then self.fill:SetWidth(math.max(0.01, (w or 0) * self.part)) end end)
    return f
end

--- a "?" that explains a page when you point at it: lines = { "text", ... } or a function returning them
function U.Help(parent, title, lines)
    local b = U.Button(parent, "?", 20)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(title)
        for _, l in ipairs(type(lines) == "function" and lines() or lines) do GameTooltip:AddLine(l, 1, 1, 1, true) end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

--- an on/off switch: t:Set(true). The knob sits right and gold when on. t.OnFlip(now) is called with the new state on a click.
function U.Toggle(parent)
    local b = CreateFrame("Button", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    b:SetSize(36, 18)
    U.Box(b, T.raised, T.line)
    b.fill = b:CreateTexture(nil, "ARTWORK") b.fill:SetPoint("TOPLEFT", 1, -1) b.fill:SetPoint("BOTTOMRIGHT", -1, 1)
    b.knob = b:CreateTexture(nil, "OVERLAY") b.knob:SetSize(14, 12)
    U.Hover(b)
    function b:Set(on)
        self.on = on and true or false
        U.Paint(self.fill, T.gold, on and 0.30 or 0)
        U.Paint(self.knob, on and T.gold or T.muted)
        self.knob:ClearAllPoints()
        self.knob:SetPoint(on and "RIGHT" or "LEFT", on and -3 or 3, 0)
        if self.SetBackdropBorderColor then local c = on and T.gold or T.line self:SetBackdropBorderColor(c[1], c[2], c[3], 1) end
    end
    b:SetScript("OnClick", function(self) if self.OnFlip then self.OnFlip(not self.on) end end)
    b:Set(false)
    return b
end

--- a slider: s:Range(lo, hi, step), s:Put(value). s.OnMove(value) is called while you drag it (never by Put).
function U.Slider(parent, width)
    local s = CreateFrame("Slider", nil, parent)
    s:SetOrientation("HORIZONTAL")
    s:SetSize(width, 16)
    s:SetHitRectInsets(-4, -4, -4, -4)
    s.track = s:CreateTexture(nil, "BACKGROUND") U.Paint(s.track, T.line) s.track:SetPoint("LEFT") s.track:SetPoint("RIGHT") s.track:SetHeight(4)
    s.fill = s:CreateTexture(nil, "BORDER") U.Paint(s.fill, T.gold) s.fill:SetPoint("LEFT") s.fill:SetHeight(4)
    s.knob = s:CreateTexture(nil, "ARTWORK") U.Paint(s.knob, T.gold) s.knob:SetSize(8, 14)
    s:SetThumbTexture(WHITE)                       -- the game's own handle does the dragging; ours is the one you see
    local thumb = s.GetThumbTexture and s:GetThumbTexture()
    if thumb then thumb:SetSize(8, 14) thumb:SetAlpha(0) end
    local function draw(v)
        local part = s.hi > s.lo and math.max(0, math.min(1, (v - s.lo) / (s.hi - s.lo))) or 0
        local x = part * (width - 8)
        s.fill:SetWidth(math.max(0.01, x + 4))
        s.knob:ClearAllPoints() s.knob:SetPoint("LEFT", x, 0)
    end
    s.lo, s.hi, s.step = 0, 1, 0.1
    function s:Range(lo, hi, step)
        self.quiet = true
        self.lo, self.hi, self.step = lo, hi, step
        self:SetMinMaxValues(lo, hi) self:SetValueStep(step)
        if self.SetObeyStepOnDrag then self:SetObeyStepOnDrag(true) end
        self.quiet = nil
    end
    function s:Put(v) self.quiet = true self.last = v self:SetValue(v) self.quiet = nil draw(v) end
    s:SetScript("OnValueChanged", function(self, v)
        if self.quiet then return end
        v = math.floor(v / self.step + 0.5) * self.step
        draw(v)
        if v == self.last then return end
        self.last = v
        if self.OnMove then self.OnMove(v) end
    end)
    return s
end
