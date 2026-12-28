-- SPDX-License-Identifier: AGPL-3.0-only
-- luajit tests/entry.lua
-- Set FOLIO_KOREADER to a KOReader checkout to test real Tools menu placement.
local root = arg[0]:match("^(.*[/])tests/entry%.lua$") or "./"
local loaded = package.loaded
local settings = {}
function settings:readSetting(key) return self[key] end
function settings:saveSetting(key, value) self[key] = value end
G_reader_settings = settings

local Widget = {}
function Widget:extend(o)
    self.__index = self
    return setmetatable(o, self)
end
function Widget:new(o)
    self:extend(o)
    if o.init then o:init() end
    return o
end
loaded["ui/widget/container/widgetcontainer"] = Widget
local Shell = Widget:extend{}
function Shell:init() self:go(self.initial.tab) end
function Shell:go(tab) self.tab = tab end
function Shell:onSetDimensions(d) self.dimen = d end
loaded.folio_shell = Shell
local Reader = {}
function Reader.configure(plugin, enabled) plugin.center_tap = enabled end
function Reader.show(plugin)
    assert(plugin.ui.document and not plugin.shell)
    plugin.tools = true
end
function Reader.close(plugin) plugin.tools = false end
function Reader.resize(plugin) plugin.resized = true end
loaded.folio_reader = Reader

local actions = {}
loaded.dispatcher = { registerAction = function(_, id, def) actions[id] = def end }
loaded["ui/event"] = { new = function(_, name, ...)
    return { handler = "on"..name, args = { n = select("#", ...), ... } }
end }
loaded["ui/widget/infomessage"] = Widget:extend{ alert = true }
local fm, manager = {}, { pending = {}, alerts = 0 }
loaded["apps/filemanager/filemanager"] = fm
loaded["ui/uimanager"] = manager
function manager:nextTick(callback) table.insert(self.pending, callback) end
function manager:tick()
    assert(#self.pending == 1)
    table.remove(self.pending, 1)()
end
function manager:show(widget)
    if widget.alert then
        assert(widget.timeout and widget.text)
        self.alerts = self.alerts + 1
    else
        self.top = widget
    end
end
function manager:close(widget)
    assert(not widget.closed)
    self.top, widget.closed = widget.ui, true
end
function manager:getTopmostVisibleWidget() return self.top end

local Folio = dofile((os.getenv("FOLIO_PLUGIN_DIR") or root.."folio.koplugin").."/main.lua")
assert(Folio.name == "folio" and not Folio.is_doc_only)
local function setup(reading)
    local ui = { menu = {}, document = reading and { file = "Book.epub" } or nil }
    if not reading then fm.instance = ui end
    manager.top = ui
    function ui.menu:registerToMainMenu(plugin) self.registered = plugin end
    function ui:handleEvent(event)
        self.last = event
        if event.handler == "onThrow" then error("unsupported") end
        if event.handler == "onDecline" then return false end
        if event.handler == "onShowMenu" then return true end
        -- MenuSearch returns nil even when successful.
    end
    local plugin = Folio:new{ ui = ui }
    assert(ui.menu.registered == plugin)
    local menu = {}
    plugin:addToMainMenu(menu)
    assert(menu.folio.sorting_hint == "tools")
    if reading then
        assert(menu.folio_reading_tools.sorting_hint == "tools")
    else
        assert(not menu.folio_reading_tools)
    end
    return plugin, menu
end

-- Neither startup nor a reader gesture is enabled by installing the plugin.
local home, menu = setup(false)
assert(#manager.pending == 0 and not home.shell)
assert(home:pref("startup", false) == false and settings.folio_startup == nil)
assert(home:pref("covers", true) and settings.folio_covers == nil)
home:save("covers", false)
assert(home:pref("covers", true) == false and settings.folio_covers == false)
assert(actions.folio_home.general and actions.folio_home.event == "FolioHome")
assert(actions.folio_reading_tools.reader and actions.folio_reading_tools.event == "FolioReadingTools")
assert(not actions.folio_reading_tools.general)
menu.folio.callback()
local shell = home.shell
assert(shell.plugin == home and shell.ui == home.ui and shell.tab == "home")
assert(home:openSettings() and home.shell == shell and shell.tab == "settings")
home:onScreenResize({w=1800, h=1200})
assert(shell.dimen.w == 1800)
assert(home:onFolioReadingTools() and not home.tools and shell.tab == "home")

-- Native actions are queued until the overlay closes. Preserve nil arguments.
assert(home:native("MenuSearch", nil, "search", nil))
assert(not home.shell and shell.closed and not home.ui.last)
manager:tick()
local event = home.ui.last
assert(event.handler == "onMenuSearch" and event.args.n == 3 and event.args[2] == "search")
assert(manager.alerts == 0)
home:native("ShowMenu")
manager:tick()
assert(manager.alerts == 0)
home:native("Throw")
manager:tick()
home:native("Decline")
manager:tick()
assert(manager.alerts == 2)
home:native("ShowMenu")
home:onCloseWidget()
manager:tick()
assert(home.ui.last.handler == "onDecline" and not home.shell)

settings.folio_startup = true
for _, block in ipairs({"another screen", "replaced", "closing", "closed", "selection"}) do
    local test = setup(false)
    if block == "another screen" then manager.top = {} end
    if block == "replaced" then fm.instance = {} end
    if block == "closing" then test.ui.tearing_down = true end
    if block == "closed" then test:onCloseWidget() end
    if block == "selection" then test.ui.selected_files = { ["Book.epub"] = true } end
    manager:tick()
    assert(not test.shell, block)
end
local startup = setup(false)
manager:tick()
assert(startup.shell.tab == "home")
startup:onSetupShowReader()
assert(not startup.shell)
startup:onFolioHome()
startup:onCloseWidget()
assert(not startup.shell)

local reader, reader_menu = setup(true)
assert(#manager.pending == 0 and not reader.shell)
reader:onReaderReady()
assert(reader.center_tap == false)
reader:save("center_tap", true)
reader:onReaderReady()
assert(reader.center_tap)
reader_menu.folio.callback()
assert(reader.shell)
reader_menu.folio_reading_tools.callback()
assert(not reader.shell and reader.tools)
reader:onSetDimensions({w=1200,h=1800})
assert(reader.resized)
assert(reader:openBookDetails() and not reader.tools)
assert(reader.shell.initial.tab=="details" and reader.shell.initial.path=="Book.epub")
reader:exitShell()
assert(reader:goHome() and not reader.tools and reader.shell)
reader:onFolioReadingTools()
reader:onCloseDocument()
reader:onCloseWidget()
assert(not reader.tools and not reader.shell and not reader.center_tap)
assert(settings.folio_center_tap == true)

local source = os.getenv("FOLIO_KOREADER")
if source then
    -- Run the supplied MenuSorter against each shipped menu order. These
    -- stubs supply utility dependencies and leave real user settings alone.
    package.path = source.."/frontend/?.lua;" .. package.path
    loaded.device = { hasExitOptions = function() return true end }
    loaded.gettext = function(s) return s end
    loaded.datastorage, loaded["libs/libkoreader-lfs"] = {}, {}
    loaded["ffi/util"] = { orderedPairs = pairs }
    loaded.dbg, loaded.logger = { dassert = assert }, { warn = error }
    local sorter = require("ui/menusorter")
    for _, screen in ipairs({"filemanager", "reader"}) do
        local order = require("ui/elements/"..screen.."_menu_order")
        local items = {}
        for id in pairs(order) do items[id] = {} end
        local plugin = screen == "reader" and reader or home
        plugin:addToMainMenu(items)
        local sorted = sorter:sort(items, order)
        local tools = assert(sorter:findById(sorted, "tools"))
        assert(sorter:findById(tools, "folio").text == "Folio home")
        local entry = sorter:findById(tools, "folio_reading_tools")
        assert((screen == "reader") == (entry ~= nil))
    end
end
print("Folio entry passed" .. (source and " with KOReader menu sorting" or ""))
