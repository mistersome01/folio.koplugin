-- SPDX-License-Identifier: AGPL-3.0-only
-- Two transient controls over KOReader's page. ReaderUI still owns rendering,
-- pagination, highlights, annotations, the pen, and all document settings.
local BB = require("ffi/blitbuffer")
local Button = require("ui/widget/button")
local ButtonDialog = require("ui/widget/buttondialog")
local CenterContainer = require("ui/widget/container/centercontainer")
local Device = require("device")
local Event = require("ui/event")
local FocusManager = require("ui/widget/focusmanager")
local Font = require("ui/font")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local OverlapGroup = require("ui/widget/overlapgroup")
local Paint = require("folio_paint")
local TextWidget = require("ui/widget/textwidget")
local UIManager = require("ui/uimanager")
local _ = require("gettext")
local Screen = Device.screen
local Reader = {}
local present

local function serif(p, size)
    return Font:getFace("NotoSerif-Bold.ttf", size * p.fontScale)
        or Font:getFace("tfont", size * p.fontScale)
end

local function styleLabel(label, fg, bg)
    label.fgcolor = fg:getColor8()
    -- Button uses TextBoxWidget for wrapped labels. These cache a rendered
    -- blitbuffer at construction, unlike single-line TextWidget labels.
    if label.update then
        label.bgcolor = bg
        label:update()
    end
end

function Reader.close(plugin)
    local widget = plugin._folio_reader_dialog
    if widget then
        plugin._folio_reader_dialog = nil
        UIManager:close(widget)
    end
    return true
end

local function detach(widget)
    if widget.plugin._folio_reader_dialog == widget then
        widget.plugin._folio_reader_dialog = nil
    end
end

-- Keep the current action focused even when the number of buttons changes.
function Reader.resize(plugin)
    local widget = plugin._folio_reader_dialog
    if not widget or widget.resizing then return end
    if widget.screen_w == Screen:getWidth() and widget.screen_h == Screen:getHeight() then return end
    widget.resizing = true
    UIManager:nextTick(function()
        if plugin._folio_reader_dialog ~= widget or not plugin.ui.document then return end
        local row = widget.rows[widget.selected.y]
        local item = row and row[widget.selected.x]
        local offset = widget.getScrolledOffset and widget:getScrolledOffset()
        present(plugin, widget.panel, item and item.id, offset)
    end)
end

local function resizeWidget(widget)
    Reader.resize(widget.plugin)
end

local Bars = FocusManager:extend{
    name = "folio_reading_tools",
    covers_header = true,
    covers_footer = true,
    onScreenResize = resizeWidget,
    onSetDimensions = resizeWidget,
}

function Bars:registerKeyEvents()
    if Device:hasKeys() then
        self.key_events.Close = { { Device.input.group.Back }, { "Menu" } }
    end
end

function Bars:init()
    self:registerKeyEvents()
    if Device:isTouchDevice() then
        self.ges_events.TapClose = { GestureRange:new{ ges = "tap", range = Screen:getSize() } }
    end
    local w, h = Screen:getWidth(), Screen:getHeight()
    local p = self.palette
    local margin, pad, edge = p:px(p.phone and 8 or 18), p:px(5), p:px(p.edge)
    local surface = p.mono and BB.COLOR_WHITE or p.rail
    local props = self.plugin.ui.doc_props
    local title = props and props.title
    local height = p:px(48)
    local frames = {}
    self.regions, self.layout = {}, {}
    for i, row in ipairs(self.rows) do
        local group = HorizontalGroup:new{}
        local max_width = math.min(w - 2 * margin, p:px(i == 1 and 950 or 620))
        local usable = max_width - 2 * (pad + edge)
        local show_title = i == 1 and usable >= p:px(720)
            and type(title) == "string" and title ~= ""
        local width = show_title and p:px(108) or math.floor(usable / #row)
        self.layout[i] = {}
        for j, item in ipairs(row) do
            local button = Button:new{
                text = item.text, callback = item.callback, show_parent = self,
                height = height, width = width,
                text_font_size = (p.phone and 16 or 17) * p.fontScale,
                text_font_bold = item.primary or false,
                padding = 0, padding_h = p:px(3), bordersize = 0,
                background = item.primary and p.tint or surface, radius = p:px(22),
            }
            styleLabel(button.label_widget, p.fg, button.background)
            group[#group + 1], self.layout[i][j] = button, button
            if j == 1 and show_title then
                local title_width = usable - width * #row
                group[#group + 1] = CenterContainer:new{
                    dimen = Geom:new{w = title_width, h = height},
                    TextWidget:new{
                        text = title:gsub("%s+", " "), face = serif(p, 19), fgcolor = p.fg:getColor8(),
                        max_width = title_width - 2 * p:px(12), truncate_with_ellipsis = true,
                    },
                }
            end
        end
        local frame = FrameContainer:new{
            padding = pad, radius = p:px(28), bordersize = edge, color = p.rim:getColor8(),
            background = surface, group,
        }
        local size = frame:getSize()
        local x = math.floor((w - size.w) / 2)
        local y = i == 1 and margin or h - margin - size.h
        frame.overlap_offset = { x, y }
        frames[i] = frame
        self.regions[i] = Geom:new{x = x, y = y, w = size.w, h = size.h}
    end
    self[1] = OverlapGroup:new{
        dimen = Screen:getSize(), allow_mirroring = false, frames[1], frames[2],
    }
end

function Bars:onShow()
    for _, region in ipairs(self.regions) do UIManager:setDirty(self, "ui", region) end
end

function Bars:onCloseWidget()
    detach(self)
    for _, region in ipairs(self.regions) do UIManager:setDirty(nil, "partial", region) end
end

function Bars:onClose()
    return Reader.close(self.plugin)
end
Bars.onTapClose = Bars.onClose

local Panel = ButtonDialog:extend{
    name = "folio_reading_panel",
    onScreenResize = resizeWidget,
    onSetDimensions = resizeWidget,
    use_info_style = false,
}

function Panel:init()
    local p = self.palette
    self.title_face = serif(p, p.phone and 18 or 21)
    self.title_padding, self.title_margin = p:px(12), p:px(4)
    ButtonDialog.init(self)
    -- A keyboard may be attached while a touch-only dialog is already open.
    self.layout = self.layout or self.buttontable.buttons_layout
    local frame = self.movable[1]
    frame.radius, frame.color = p:px(14), p.rim:getColor8()
    frame.background = p.mono and BB.COLOR_WHITE or p.surface
    local heading = self.title_group[1][1]
    styleLabel(heading, p.fg, frame.background)
    for _, row in ipairs(self.layout) do
        for _, button in ipairs(row) do
            button.frame.radius = p:px(12)
            styleLabel(button.label_widget, button.enabled and p.fg or p.dim, button.background)
        end
    end
    -- Place settings below the passage so the result stays visible. The stock
    -- scrollable ButtonDialog keeps tall lists reachable in landscape.
    local available = Screen:getHeight() - self.movable:getSize().h
    if available > 2 * p:px(16) and (p.phone or self.panel == "text" or self.panel == "zoom") then
        self.movable:setMovedOffset({ x = 0, y = math.floor(available / 2) - p:px(16) })
    end
end

function Panel:onCloseWidget()
    detach(self)
    if self.palette.ink then
        UIManager:setDirty(nil, "partial", self.movable.dimen)
    else
        ButtonDialog.onCloseWidget(self)
    end
end

function Panel:onClose()
    if self.panel == "fonts" then return present(self.plugin, "text", "fonts") end
    if self.panel == "writing" then return present(self.plugin, "more", "writing") end
    return present(self.plugin, "bars", self.panel)
end

function Panel:onTapClose(_, ges)
    if ges.pos:notIntersectWith(self.movable.dimen) then Reader.close(self.plugin) end
    return true
end

-- Ink Away publishes this facade only after a book is ready. No dependency on
-- a particular folder name, callbacks into the pen driver, or direct file IO.
local function canWrite(ui)
    local api = ui.inkAwayIntegrationAPI
    return type(api) == "table" and api.ui == ui and api.integration_api_version == 1
        and api.document_surface_version == 1
end

local function makeRows(plugin, panel, p)
    local ui = plugin.ui
    local font = ui.rolling and ui.font
    local config = font and font.configurable
    local short = p.h < 385
    local rows, title = {}, nil

    local function row(...)
        rows[#rows + 1] = { ... }
    end
    local function action(id, text, run, primary)
        return {
            id = id, text = text, primary = primary,
            height = p:px(40), font_size = 17 * p.fontScale, font_bold = primary or false,
            background = primary and p.tint or (p.mono and BB.COLOR_WHITE or p.surface),
            callback = function()
                Reader.close(plugin)
                if ui.document then run() end
            end,
        }
    end
    local function send(name, ...)
        ui:handleEvent(Event:new(name, ...))
    end
    local function event(name, text, value)
        return action(value or name, text, function() send(name, value) end)
    end
    local function open(page, text, primary)
        return action(page, text, function() present(plugin, page) end, primary)
    end

    if panel == "bars" or panel == "more" then
        local marked = ui.view and ui.view.dogear_visible
        local bookmark = event("ToggleBookmark", marked and _("Unmark page") or _("Mark page"))
        local bookmarks = event("ShowBookmark", _("Bookmarks"))
        local night = event("ToggleNightMode", Screen.night_mode and _("Day mode") or _("Night mode"))
        if panel == "bars" then
            local home = action("home", _("Home"), function() plugin:goHome() end, true)
            local search = event("ShowFulltextSearchInput", _("Search"))
            local contents = event("ShowToc", _("Contents"))
            local text = config and open("text", _("Text")) or open("zoom", _("Zoom"))
            local more = open("more", _("More"))
            local page, count = ui:getCurrentPage(), ui.document:getPageCount()
            local progress = page and count and count > 0 and math.floor(100 * page / count + 0.5)
            local jump = event("ShowGotoDialog", progress and (_("Go to") .. " · " .. progress .. "%") or _("Go to page"))
            if p.phone then
                row(home, search, text, more)
                row(contents, jump, bookmarks)
            else
                row(home, search, bookmark, text, more)
                row(contents, jump, bookmarks, night)
            end
        else
            title = _("More")
            if p.phone then row(bookmark, night) end
            local details=action("details", _("Book details"), function() plugin:openBookDetails() end)
            if p.h<500 and canWrite(ui) then
                row(details,open("writing", _("Ink Away")))
            else
                row(details)
                if canWrite(ui) then row(open("writing", _("Writing with Ink Away"))) end
            end
            local menu = event("ShowMenu", _("KOReader menu"))
            local find = event("MenuSearch", _("Search menus"))
            if short then row(menu, find) else row(menu) row(find) end
            row(action("settings", _("Folio settings"), function() plugin:openSettings() end))
        end
    elseif panel == "writing" then
        title = _("Ink Away")
        row(event("InkAwayAnnotate", _("Write on page")))
        row(event("InkAwayBookNotes", _("Book notes")))
        row(event("InkAwayBookNotesSplit", _("Split with notes")))
    elseif panel == "zoom" then
        title = _("Zoom")
        local function fit(mode, text)
            return action(mode, text, function() send("SetZoomMode", mode) end,
                ui.zooming and ui.zooming.zoom_mode == mode)
        end
        if ui.zooming then
            row(fit("page", _("Fit page")), fit("pagewidth", _("Fit width")))
            row(fit("contentwidth", _("Fit text width")))
            row(event("Zoom", _("Zoom out"), "out"), event("Zoom", _("Zoom in"), "in"))
        end
        if ui.config then row(event("ShowConfigMenu", _("Page settings"))) end
    elseif panel == "fonts" then
        title = _("Font")
        local faces, names = require("fontlist"):getFontArgFunc()
        for i, face in ipairs(faces) do
            local current = font.font_face == face
            row(action(face, names[i] or face, function()
                if not current then
                    plugin._folio_text_undo = { name = "SetFont", before = font.font_face, after = face }
                    send("SetFont", face)
                end
                present(plugin, "text", "fonts")
            end, current))
        end
    elseif panel == "text" then
        local size, space = config.font_size, config.line_spacing
        local function adjust(id, text, name, before, after)
            local button = action(id, text, function()
                plugin._folio_text_undo = { name = name, before = before, after = after }
                send(name, after)
                present(plugin, "text", id)
            end)
            button.enabled = before ~= after
            return button
        end
        local fonts = open("fonts", _("Font") .. "  ·  " .. font.font_face)
        if short and ui.config then
            row(fonts, event("ShowConfigMenu", _("Page settings")))
        else
            row(fonts)
        end
        row(adjust("smaller", _("Smaller"), "SetFontSize", size, math.max(12, size - 1)),
            adjust("larger", _("Larger"), "SetFontSize", size, math.min(255, size + 1)))
        row(adjust("closer", _("Closer lines"), "SetLineSpace", space, math.max(50, space - 5)),
            adjust("wider", _("Wider lines"), "SetLineSpace", space, math.min(200, space + 5)))
        title = _("Size") .. " " .. size .. "  ·  " .. _("Spacing") .. " " .. space .. "%"
        if ui.config and not short then row(event("ShowConfigMenu", _("Page settings"))) end
        local undo = plugin._folio_text_undo
        local values = { SetFont = font.font_face, SetFontSize = size, SetLineSpace = space }
        local done = action("done", _("Done"), function() end, true)
        -- A native setting change outside this panel supersedes our last edit.
        if undo and values[undo.name] == undo.after then
            row(action("undo", _("Undo"), function()
                plugin._folio_text_undo = nil
                send(undo.name, undo.before)
                present(plugin, "text")
            end), done)
        else
            row(done)
        end
    end
    if panel ~= "bars" and panel ~= "text" then
        local back = panel == "fonts" and "text" or panel == "writing" and "more" or "bars"
        local button = action("back", _("Back"), function() present(plugin, back, panel) end)
        if short and (panel == "more" or panel == "zoom") and #rows > 0 and #rows[#rows] == 1 then
            rows[#rows][2] = button
        else
            row(button)
        end
    end
    return rows, title
end

present = function(plugin, panel, focus, offset)
    Reader.close(plugin)
    local p = Paint.new(plugin, nil, Screen:getWidth(), Screen:getHeight())
    local rows, title = makeRows(plugin, panel, p)
    local definition = {
        plugin = plugin, panel = panel, rows = rows, title = title, buttons = rows, palette = p,
        width = math.min(Screen:getWidth() - 2 * p:px(12), p:px(480)),
        screen_w = Screen:getWidth(), screen_h = Screen:getHeight(),
    }
    for y, row in ipairs(rows) do
        for x, item in ipairs(row) do
            if item.id == focus then definition.selected = { x = x, y = y } end
        end
    end
    local widget = (panel == "bars" and Bars or Panel):new(definition)
    if offset and widget.setScrolledOffset then widget:setScrolledOffset(offset) end
    plugin._folio_reader_dialog = widget
    UIManager:show(widget)
    widget:refocusWidget()
    return true
end

function Reader.show(plugin)
    assert(plugin.ui.document, "Folio reading tools require an open book.")
    return present(plugin, "bars")
end

-- Register only after ReaderReady. KOReader recalculates the ratio-based
-- touch range on rotation. Native links, selections, holds and swipes keep
-- priority. Disabling the shortcut never changes the user's gesture settings.
function Reader.configure(plugin, enabled)
    local ui = plugin.ui
    local zones = plugin._folio_reader_zones
    if not enabled then
        if zones then
            ui:unRegisterTouchZones(zones)
            plugin._folio_reader_zones = nil
        end
        return true
    end
    if zones then return true end
    if not Device:isTouchDevice() or not ui.document or not ui.registerTouchZones
            or not ui.unRegisterTouchZones then return false end
    local id = "folio_center_tap"
    if ui.checkRegisterTouchZone and ui:checkRegisterTouchZone(id) then return false end
    zones = {{
        id = id,
        ges = "tap",
        screen_zone = { ratio_x = 0.38, ratio_y = 0.37, ratio_w = 0.24, ratio_h = 0.26 },
        overrides = { "tap_forward", "tap_backward" },
        handler = function()
            if not ui.document or plugin._folio_reader_dialog then return false end
            local top = UIManager:getTopmostVisibleWidget()
            if top and top ~= ui and top ~= ui.dialog then return false end
            return Reader.show(plugin)
        end,
    }}
    ui:registerTouchZones(zones)
    plugin._folio_reader_zones = zones
    return true
end

return Reader
