-- Run from the headless runtime with FOLIO_PROJECT set. No document, gestures
-- or KOReader settings are written. The gesture routing and widgets are real.
local project = assert(os.getenv("FOLIO_PROJECT"))
local w, h, mode = tonumber(arg[1]) or 930, tonumber(arg[2]) or 1240, arg[3] or "color"
local screen = dofile(project.."/tests/runtime/headless.lua")(w, h, tonumber(arg[4]) or 160,
    mode == "color" or mode == "mono" or mode == "auto", mode ~= "mono")
local Device = require("device")
local Event = require("ui/event")
local Input = require("ui/widget/container/inputcontainer")
local Geom = require("ui/geometry")
local BB = require("ffi/blitbuffer")
local UIManager = require("ui/uimanager")
local Reader = require("folio_reader")
G_reader_settings:saveSetting("flash_ui", mode == "light" or mode == "color")
function UIManager:widgetRepaint(widget, x, y) widget:paintTo(screen.bb, x, y) end
function UIManager:yieldToEPDC() end
screen.night_mode = mode == "night"
local config = { font_size = 23, line_spacing = 110 }
local ui = Input:new{
    rolling = {}, config = {}, font = { font_face = "Noto Serif", configurable = config },
    doc_props = { title = "The Quiet Sea" },
    document = { getPageCount = function() return 100 end },
    getCurrentPage = function() return 42 end,
    view = { dogear_visible = false },
}
local plugin = {
    ui = ui, pref = function(_, key, default) return key == "display" and mode or default end,
    goHome = function(self) self.home = true end,
    openSettings = function(self) self.settings = true end,
    openBookDetails = function(self) self.details = true end,
}
require("fontlist").getFontArgFunc = function()
    local fonts = { "Noto Sans", "Noto Serif", "Noto Mono" }
    for i = 1, 26 do fonts[#fonts + 1] = "Example font " .. i end
    return fonts, fonts
end
local received
function ui:handleEvent(event)
    received = { event.handler, event.args[1] }
    if event.handler == "onSetFontSize" then config.font_size = event.args[1]
    elseif event.handler == "onSetLineSpace" then config.line_spacing = event.args[1]
    elseif event.handler == "onSetFont" then self.font.font_face = event.args[1] end
    return true
end
local function gesture(x, y, kind)
    return { ges = kind or "tap", pos = Geom:new{x=x, y=y, w=1, h=1} }
end
local function current(panel)
    local widget = assert(plugin._folio_reader_dialog)
    if panel then assert(widget.panel == panel, widget.panel) end
    assert(#UIManager.stack == 1 and widget == UIManager:getTopmostVisibleWidget())
    screen.bb:fill(BB.COLOR_WHITE)
    widget:paintTo(screen.bb, 0, 0)
    for y, row in ipairs(widget.layout) do
        for x, button in ipairs(row) do
            if button.dimen and not widget.cropping_widget then
                local d = button.dimen
                assert(d.x >= 0 and d.y >= 0 and d.x + d.w <= screen:getWidth()
                    and d.y + d.h <= screen:getHeight(), widget.rows[y][x].text)
                assert(d.h >= 44 and d.w >= 44, widget.rows[y][x].text)
            end
        end
    end
    return widget
end
local function capture(panel)
    local widget = current(panel)
    if os.getenv("FOLIO_READER_SHOTS") then
        -- A fictitious book, drawn only for the visual check. No reading text
        -- or page drawing code is bundled with the plugin itself.
        local p = widget.palette
        p.bb = screen.bb
        local width = math.min(p.w * 0.82, 630)
        local left = (p.w - width) / 2
        p:rect(0, 0, p.w, p.h, p.bg)
        p:text("CHAPTER SIX", left, 109, width, 26, 15, "regular", p.dim, "center")
        p:title("Low Tide", left, 139, width, 64, p.phone and 34 or 42, "center")
        local body = require("ui/widget/textboxwidget"):new{
            text = [[When I reached the harbor the boats were resting on their keels. Someone had walked across the sand to the little blue one and left a ladder against its side.

I knew those prints. The right foot turned out just a little at the toe. As a child I used to follow them along this very beach, taking two steps for each of his.

“You’re early,” he called.

I looked up. My father was leaning over the rail with a paintbrush in his hand, the end of his nose as blue as the hull.

“I brought breakfast,” I said, and held up the paper bag.

He lowered a bucket on a line. It swung gently as I reached for it. For a minute I was eight years old again, entrusted with the important work of getting two warm rolls safely aboard.]],
            face = require("ui/font"):getFace("NotoSerif-Regular.ttf", (p.phone and 18 or 23)*p.fontScale),
            width = p:px(width), height = p:px(math.max(50, p.h - 315)),
            line_height = 0.55, bgcolor = p.bg, fgcolor = p.fg:getColor8(),
        }
        body:paintTo(screen.bb, p:px(left), p:px(216))
        body:free()
        widget:paintTo(screen.bb, 0, 0)
        if screen.night_mode then screen.bb:invertRect(0, 0, screen:getWidth(), screen:getHeight()) end
        assert(screen.bb:writePNG("reader-"..mode.."-"..w.."x"..h.."-"..panel..".png"))
    end
end
local function tap(id)
    local widget = current()
    for y, row in ipairs(widget.rows) do
        for x, item in ipairs(row) do
            if item.id == id then
                local d = widget.layout[y][x].dimen
                local point = gesture(d.x + math.floor(d.w/2), d.y + math.floor(d.h/2))
                assert(widget:handleEvent(Event:new("Gesture", point)), id)
                return
            end
        end
    end
    error("Missing action "..id.." for "..widget.panel)
end
local function tapEither(id)
    local widget = current("bars")
    if widget.palette.phone then tap("more") end
    tap(id)
end
local function dispatched(name, value)
    assert(received[1] == "on"..name and received[2] == value, tostring(received[1]))
end
local function closed()
    assert(not plugin._folio_reader_dialog and #UIManager.stack == 0)
end

local link, highlight, page = false, false, false
local zone = { ratio_x = 0, ratio_y = 0, ratio_w = 1, ratio_h = 1 }
ui:registerTouchZones{
    { id = "tap_forward", ges = "tap", screen_zone = zone, handler = function() page = true return true end },
    { id = "readerhighlight_tap", ges = "tap", screen_zone = zone, overrides = { "tap_forward" },
        handler = function() return highlight end },
    { id = "tap_link", ges = "tap", screen_zone = zone, overrides = { "tap_forward", "readerhighlight_tap" },
        handler = function() return link end },
}
assert(Reader.configure(plugin, true))
assert(Reader.configure(plugin, true))
local center = gesture(math.floor(w / 2), math.floor(h / 2))
link = true
assert(ui:onGesture(center))
closed()
link, highlight = false, true
assert(ui:onGesture(center))
closed()
highlight = false
assert(not ui:onGesture(gesture(center.pos.x, center.pos.y, "hold")))
assert(ui:onGesture(center) and not page)
capture("bars")
tap("text")
capture("text")
tap("larger")
dispatched("SetFontSize", 24)
tap("undo")
dispatched("SetFontSize", 23)
tap("closer")
dispatched("SetLineSpace", 105)
tap("fonts")
tap("Noto Sans")
dispatched("SetFont", "Noto Sans")
tap("undo")
dispatched("SetFont", "Noto Serif")
tap("done")
closed()
assert(Reader.show(plugin))
tap("more")
for _, row in ipairs(current("more").rows) do assert(row[1].id ~= "writing") end
tap("ShowMenu")
dispatched("ShowMenu")
closed()
Reader.show(plugin)
tap("more")
tap("MenuSearch")
dispatched("MenuSearch")
closed()
for _, id in ipairs{ "ToggleBookmark", "ToggleNightMode" } do
    Reader.show(plugin)
    tapEither(id)
    dispatched(id)
    closed()
end
ui.inkAwayIntegrationAPI = { integration_api_version = 1, document_surface_version = 1, ui = ui }
for _, id in ipairs{ "InkAwayAnnotate", "InkAwayBookNotes", "InkAwayBookNotesSplit" } do
    Reader.show(plugin)
    tap("more")
    capture("more")
    tap("writing")
    capture("writing")
    tap(id)
    dispatched(id)
    closed()
end
Reader.show(plugin)
tap("more")
tap("settings")
assert(plugin.settings)
closed()
Reader.show(plugin)
tap("more")
tap("details")
assert(plugin.details)
closed()
for _, id in ipairs{ "ShowToc", "ShowBookmark", "ShowFulltextSearchInput", "ShowGotoDialog" } do
    Reader.show(plugin)
    tap(id)
    dispatched(id)
    closed()
end
ui.rolling, ui.font, ui.paging, ui.zooming = nil, nil, {}, { zoom_mode = "pagewidth" }
Reader.show(plugin)
tap("zoom")
capture("zoom")
tap("contentwidth")
dispatched("SetZoomMode", "contentwidth")
closed()
Reader.show(plugin)
tap("zoom")
tap("in")
dispatched("Zoom", "in")
closed()

-- A rotation updates native zones and preserves focus and the active panel.
Device.hasDPad = function() return true end
Reader.show(plugin)
local widget = current("bars")
widget:moveFocusTo(2, 1)
assert(widget:onFocusMove({1, 0}) and widget.selected.x == 3)
tap("more")
widget = current("more")
widget:moveFocusTo(1, 2)
local selected = widget.rows[2][1].id
screen.bb = BB.new(h, w, mode == "mono" and BB.TYPE_BB8 or BB.TYPE_BBRGB32)
ui:updateTouchZonesOnScreenResize(screen:getSize())
Reader.resize(plugin)
widget = current("more")
assert(widget.rows[widget.selected.y][widget.selected.x].id == selected)
assert(widget:onClose())
widget = current("bars")
assert(widget:handleEvent(Event:new("Gesture", gesture(math.floor(h / 2), math.floor(w / 2)))))
closed()
assert(ui:onGesture(gesture(math.floor(h / 2), math.floor(w / 2))) and not page)
tap("home")
assert(plugin.home)
closed()
assert(Reader.configure(plugin, false))
assert(Reader.configure(plugin, false))
assert(not ui:checkRegisterTouchZone("folio_center_tap"))
assert(ui:onGesture(gesture(math.floor(h / 2), math.floor(w / 2))) and page)
closed()
assert(Reader.configure(plugin, true))
assert(Reader.configure(plugin, false))
ui:registerTouchZones{{id = "folio_center_tap", ges = "tap", screen_zone = zone, handler = function() return true end}}
assert(not Reader.configure(plugin, true))
Reader.configure(plugin, false)
assert(ui:checkRegisterTouchZone("folio_center_tap"))
print("Reader controls passed", w, h, mode)
