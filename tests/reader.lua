-- Run from the headless runtime with FOLIO_PROJECT set. No document, gestures
-- or KOReader settings are written. The gesture routing and widgets are real.
local project = assert(os.getenv("FOLIO_PROJECT"))
local w, h, mode = tonumber(arg[1]) or 930, tonumber(arg[2]) or 1240, arg[3] or "color"
local screen = dofile(project.."/tests/runtime/headless.lua")(w, h, 160,
    mode == "color" or mode == "mono", mode ~= "mono")
table.pack = table.pack or function(...) return { n = select("#", ...), ... } end
local Device = require("device")
local Event = require("ui/event")
local Input = require("ui/widget/container/inputcontainer")
local Geom = require("ui/geometry")
local BB = require("ffi/blitbuffer")
local UIManager = require("ui/uimanager")
local Reader = require("folio_reader")
G_reader_settings:saveSetting("flash_ui", false)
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
}
require("fontlist").getFontArgFunc = function()
    local fonts = { "Noto Sans", "Noto Serif", "Noto Mono" }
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
    current(panel)
    if os.getenv("FOLIO_READER_SHOTS") then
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
print("Reader controls passed", w, h, mode)
