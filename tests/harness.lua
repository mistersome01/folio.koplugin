-- See tests/runtime/README.md for headless setup and screen presets.
local project = assert(os.getenv("FOLIO_PROJECT"))
local runtime = project .. "/tests/runtime/"
local width, height = tonumber(arg[1]) or 930, tonumber(arg[2]) or 1240
local theme, tab = arg[3] or "color", arg[4] or "all"
local dpi = tonumber(arg[5]) or 160
assert(({ auto=true, mono=true, color=true, light=true, dark=true })[theme], "Invalid display mode")
local screen = dofile(runtime .. "headless.lua")(width, height, dpi,
    theme ~= "light" and theme ~= "dark", theme ~= "mono")
local ui = dofile(runtime .. "library.lua")
local manager = require("ui/uimanager")
local lfs = require("libs/libkoreader-lfs")
local Icon = require("ui/widget/iconwidget")
local resolveIcon = Icon.init
function Icon:init()
    resolveIcon(self)
    assert(self.file ~= "resources/icons/icon-not-found.svg", "Missing KOReader icon " .. self.icon)
end
if os.getenv("FOLIO_DEBUG") then
    local Text = require("ui/widget/textwidget")
    local drawText = Text.paintTo
    function Text:paintTo(bb, x, y)
        drawText(self, bb, x, y)
        if self:isTruncated() then print("Truncated", self.text, x, y) end
    end
end
local actions, menu = {}, {}
package.loaded.dispatcher = {
    registerAction = function(_, name, definition) actions[name] = definition end,
}
ui.menu = { registerToMainMenu = function(_, widget) widget:addToMainMenu(menu) end }
function ui:handleEvent(event) self.event = event return true end
local path = os.getenv("FOLIO_PLUGIN_DIR") or project .. "/folio.koplugin"
local plugin = dofile(path .. "/main.lua"):new{ ui = ui, path = path }
assert(actions.folio_home and actions.folio_reading_tools, "Missing dispatcher action")
plugin:save("display", theme)
assert(menu.folio).callback()
local shell = assert(plugin.shell)
assert(manager:getTopmostVisibleWidget() == shell)
plugin:save("folder", shell.books:homeDir())

local fixture = os.getenv("FOLIO_FIXTURE")
if fixture then assert(({ bare=true, empty=true, long=true })[fixture], "Invalid library fixture") end
local prefix = ("shots/%dx%d-%s-"):format(width, height, theme) .. (fixture and fixture .. "-" or "")
local draw = os.getenv("FOLIO_NO_PNG") ~= "1"
if draw and not lfs.attributes("shots") then assert(lfs.mkdir("shots")) end
local problems = {}
local function issue(where, label, description)
    problems[#problems+1] = where .. " / " .. tostring(label) .. " / " .. description
end
local function paint(name)
    local w, h = screen:getWidth(), screen:getHeight()
    for _, widget in ipairs(manager.stack) do widget:paintTo(screen.bb, 0, 0) end
    assert(not shell.paintError, shell.paintError)
    local targets = assert(shell.targets)
    assert(#targets > 0, "No interactive targets on " .. (name or shell.tab))
    local where = name or shell.tab
    for i, t in ipairs(targets) do
        local rect = ("%dx%d at %d,%d"):format(t.w, t.h, t.x, t.y)
        if os.getenv("FOLIO_DEBUG") and name then print(where, t.label, rect) end
        if t.x < 0 or t.y < 0 or t.x + t.w > w or t.y + t.h > h then
            issue(where, t.label, "outside screen " .. rect)
        end
        if t.w < 44 or t.h < 44 then issue(where, t.label, "small target " .. rect) end
        local x, y = t.x + t.w / 2, t.y + t.h / 2
        for j = 1, i - 1 do
            local p = targets[j]
            if x >= p.x and y >= p.y and x < p.x + p.w and y < p.y + p.h then
                issue(where, t.label, "tap intercepted by " .. tostring(p.label))
            end
            if t.key == p.key then issue(where, t.label, "duplicate keyboard focus key") end
        end
    end
    if name and draw then
        assert(screen.bb:writePNG(prefix .. name .. ".png"))
        print(prefix .. name .. ".png", #targets .. " targets")
    end
end

local tabs = { "home", "library", "places", "history", "collections", "notes", "settings", "tools", "about", "storage", "details", "catalog" }
local matched = tab == "test"
for _, name in ipairs(tabs) do
    if tab == "all" or tab == name then
        matched = true
        if name=="details" then
            local b=shell.books:resume()
            shell:go(name,b and b.path or "/storage/removed-card/book.epub")
        elseif name=="catalog" then
            shell:go("places")
            shell:go(name,nil,false,true)
        else shell:go(name) end
        if name=="catalog" then
            while shell.searchTick do shell.searchTick() end
        end
        paint(name)
        if name=="catalog" and fixture=="empty" then
            shell:catalogKind("authors")
            paint("missing-authors")
        end
    end
end
assert(matched, "Unknown view " .. tab)
if tab == "test" or (tab == "all" and not fixture) then
    dofile(runtime .. "actions.lua")(plugin, screen, paint)
end
plugin:exitShell()
assert(not plugin.shell, "Folio did not close")
assert(#problems == 0, table.concat(problems, "\n"))
print(("PASS %dx%d %s %s"):format(width, height, theme, tab))
