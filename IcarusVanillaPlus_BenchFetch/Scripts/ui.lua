-- Small helpers for building widgets in the style of the game's own panels.

local Fonts = require("fonts")

local UI = { log = function(_) end }

function UI.valid(o) return o ~= nil and o.IsValid ~= nil and o:IsValid() end
local valid = UI.valid

local function linear(v)
    v = v / 255
    return v <= 0.04045 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4
end
function UI.color(r, g, b, a) return { R = linear(r), G = linear(g), B = linear(b), A = a or 1 } end

UI.AMBER, UI.INK = UI.color(252, 184, 38), UI.color(20, 18, 14)
UI.BACK, UI.ROW, UI.HOVER = UI.color(20, 20, 20, 0.94), UI.color(48, 48, 46), UI.color(74, 74, 68)
UI.CLEAR, UI.SHORT = UI.color(0, 0, 0, 0), UI.color(176, 26, 14, 0.85)
UI.GLOW = UI.color(222, 224, 190, 0.10)
UI.CREAM, UI.MUTED = UI.color(222, 224, 190), UI.color(150, 150, 130)

UI.VISIBLE, UI.COLLAPSED = 0, 1                     -- ESlateVisibility
UI.STRETCH, UI.CENTER = 0, 2                                       -- EVerticalAlignment and EHorizontalAlignment
UI.FILL = { Value = 1, SizeRule = 1 }

local count = 0
function UI.construct(class, outer)
    count = count + 1
    local cls = StaticFindObject("/Script/UMG." .. class)
    if not valid(cls) then error("missing UMG class " .. class) end
    return StaticConstructObject(cls, outer, FName("IcarusBenchFetch_" .. class .. "_" .. count))
end

function UI.pad(l, t, r, b) return { Left = l, Top = t, Right = r, Bottom = b } end
local pad = UI.pad

function UI.setColor(textBlock, c) textBlock:SetColorAndOpacity({ SpecifiedColor = c, ColorUseRule = 0 }) end

function UI.label(tree, str, use, size, c)
    local tb = UI.construct("TextBlock", tree)
    Fonts.apply(tb, use, size)
    UI.setColor(tb, c)
    tb:SetText(FText(str))
    return tb
end

-- A box of one colour around some content.
function UI.block(tree, c, padding, content)
    local b = UI.construct("Border", tree)
    b:SetBrushColor(c)
    b:SetPadding(padding)
    if content then b:AddChild(content) end
    return b
end

-- Adds a widget to a horizontal box, centred on the line. fill: take the free space.
function UI.addTo(line, child, padding, fill)
    local slot = line:AddChildToHorizontalBox(child)
    slot:SetVerticalAlignment(UI.CENTER)
    if padding then slot:SetPadding(padding) end
    if fill then slot:SetSize(UI.FILL) end
end

function UI.pathOf(object) return object:GetFullName():match("^%S+%s+(.+)$") end

-- The object with this path if the game still has it, or nil.
function UI.find(path)
    local object = path and StaticFindObject(path)
    return valid(object) and object or nil
end

local STYLE_IMAGES = {
    "UncheckedImage", "UncheckedHoveredImage", "UncheckedPressedImage",
    "CheckedImage", "CheckedHoveredImage", "CheckedPressedImage",
}

-- A checkbox without the engine's pictures. It is used for everything that can be clicked,
-- because a checkbox keeps a click until it is read.
local function clickable(tree, content)
    local cb = UI.construct("CheckBox", tree)
    cb.IsFocusable = false                                                      -- leaves the keyboard alone
    local ok, err = pcall(function()
        cb.WidgetStyle.CheckBoxType = 1                                         -- toggle button
        for _, name in ipairs(STYLE_IMAGES) do cb.WidgetStyle[name].DrawAs = 0 end
    end)
    if not ok then UI.log("could not restyle a button: " .. tostring(err)) end
    cb:AddChild(content)
    return cb
end

-- A small square with a text behind it. The square is amber while the option is on.
function UI.option(tree, str, size, s)
    local square = UI.construct("SizeBox", tree)
    square:SetWidthOverride(size)
    square:SetHeightOverride(size)
    local mark = UI.block(tree, UI.HOVER, pad(0, 0, 0, 0))
    square:AddChild(mark)
    local text = UI.label(tree, str, "body", size, UI.CREAM)
    local line = UI.construct("HorizontalBox", tree)
    UI.addTo(line, square, pad(0, 0, 7 * s, 0))
    UI.addTo(line, text)
    -- The back catches clicks between the letters too.
    local back = UI.block(tree, UI.CLEAR, pad(4 * s, 4 * s, 4 * s, 4 * s), line)
    local cb = clickable(tree, back)
    return cb, { cb = UI.pathOf(cb), back = UI.pathOf(back), mark = UI.pathOf(mark), text = UI.pathOf(text) }
end

-- A line of text that can be highlighted. Not clickable.
function UI.line(tree, size, s)
    local text = UI.label(tree, "", "body", size, UI.CREAM)
    local back = UI.block(tree, UI.CLEAR, pad(4 * s, 3 * s, 4 * s, 3 * s), text)
    return back, { back = UI.pathOf(back), text = UI.pathOf(text) }
end

-- Something invisible that takes clicks. width, height: its size, or nil when its slot decides.
function UI.cover(tree, width, height)
    local space = nil
    if width then
        space = UI.construct("SizeBox", tree)
        space:SetWidthOverride(width)
        space:SetHeightOverride(height)
    end
    local row = UI.block(tree, UI.CLEAR, pad(0, 0, 0, 0), space)
    local cb = clickable(tree, row)
    return cb, { cb = UI.pathOf(cb), row = UI.pathOf(row) }
end

-- Lights up what is under a cover while the mouse is on it.
function UI.paintCover(cover)
    local cb, row = UI.find(cover.cb), UI.find(cover.row)
    if not (cb and row) then return end
    local hovered = cb:IsHovered()
    if cover.hovered == hovered then return end
    cover.hovered = hovered
    row:SetBrushColor(hovered and UI.GLOW or UI.CLEAR)
end

-- Returns true once for each click. Call every frame.
function UI.clicked(button)
    local cb = UI.find(button.cb)
    if not cb or not cb:IsChecked() then return false end
    cb:SetIsChecked(false)
    return true
end

function UI.paintOption(option, on)
    if option.on == on then return end
    local mark, text = UI.find(option.mark), UI.find(option.text)
    if not (mark and text) then return end
    option.on = on
    mark:SetBrushColor(on and UI.AMBER or UI.HOVER)
    UI.setColor(text, on and UI.CREAM or UI.MUTED)
end

-- short: highlighted, because there is too little of it.
function UI.paintLine(line, short)
    if line.short == short then return end
    local back = UI.find(line.back)
    if not back then return end
    line.short = short
    back:SetBrushColor(short and UI.SHORT or UI.CLEAR)
end

return UI
