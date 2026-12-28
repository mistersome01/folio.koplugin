-- SPDX-License-Identifier: AGPL-3.0-only
local Dispatcher = require("dispatcher")
local Event = require("ui/event")
local UIManager = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local Reader = require("folio_reader")
local Shell = require("folio_shell")

local Folio = WidgetContainer:extend{ name = "folio", is_doc_only = false }
local function message(text)
    UIManager:show(require("ui/widget/infomessage"):new{ text = text, timeout = 3 })
end

function Folio:pref(key, default)
    -- LuaSettings otherwise stores truthy defaults and drops false defaults.
    local value = G_reader_settings:readSetting("folio_" .. key)
    if value == nil then return default end
    return value
end

function Folio:save(key, value)
    G_reader_settings:saveSetting("folio_" .. key, value)
end

function Folio:onDispatcherRegisterActions()
    Dispatcher:registerAction("folio_home", {
        category="none", event="FolioHome", title="Folio home", general=true,
    })
    Dispatcher:registerAction("folio_reading_tools", {
        category="none", event="FolioReadingTools", title="Folio reading tools", reader=true,
    })
end

function Folio:init()
    self:onDispatcherRegisterActions()
    self.ui.menu:registerToMainMenu(self)
    if not self.ui.document and self:pref("startup", false) then
        UIManager:nextTick(function()
            local fm = require("apps/filemanager/filemanager").instance
            -- Explicit file selections, document launches and other start
            -- screens (including History and Favorites) take precedence.
            if not self.closed and self.ui == fm and not fm.tearing_down
                    and not fm.selected_files and UIManager:getTopmostVisibleWidget() == fm then
                self:showHome()
            end
        end)
    end
end

function Folio:addToMainMenu(menu)
    menu.folio = {
        text = "Folio home",
        sorting_hint = "tools",
        callback = function() self:showHome() end,
    }
    if self.ui.document then
        menu.folio_reading_tools = {
            text = "Folio reading tools",
            sorting_hint = "tools",
            callback = function() self:onFolioReadingTools() end,
        }
    end
end

function Folio:exitShell()
    if self.shell then
        local shell = self.shell
        self.shell = nil
        UIManager:close(shell)
    end
end

function Folio:openPanel(tab,path)
    if self.closed or self.ui.tearing_down then return true end
    if self.shell then self.shell:go(tab,path) return true end
    Reader.close(self)
    self.shell = Shell:new{ plugin = self, ui = self.ui, initial = { tab = tab, path = path } }
    UIManager:show(self.shell)
    return true
end

function Folio:showHome() return self:openPanel("home") end
Folio.goHome = Folio.showHome
Folio.onFolioHome = Folio.showHome
function Folio:openSettings() return self:openPanel("settings") end
function Folio:openBookDetails()
    local doc=self.ui.document
    if doc and doc.file then return self:openPanel("details",doc.file) end
    return self:showHome()
end

function Folio:native(event, ...)
    self:exitShell()
    local request = Event:new(event, ...)
    UIManager:nextTick(function()
        if self.closed or self.ui.tearing_down then return end
        local ok, handled = pcall(self.ui.handleEvent, self.ui, request)
        -- For example, MenuSearch opens its dialog and returns nil.
        if not ok or handled == false then
            message("This action is unavailable in this version of KOReader.")
        end
    end)
    return true
end

function Folio:onFolioReadingTools()
    if self.closed or self.ui.tearing_down then return true end
    if not self.ui.document then return self:showHome() end
    self:exitShell()
    Reader.show(self)
    return true
end

function Folio:onReaderReady()
    Reader.configure(self, self:pref("center_tap", false))
end

function Folio:onSetDimensions(d)
    if self.shell then self.shell:onSetDimensions(d) end
    if self.ui.document then Reader.resize(self) end
end
Folio.onScreenResize = Folio.onSetDimensions

function Folio:onSetupShowReader()
    self:exitShell()
    Reader.close(self)
end

function Folio:onCloseDocument()
    if self.closed then return end
    self.closed = true
    self:onSetupShowReader()
    Reader.configure(self, false)
end

-- FileManager closes without issuing a CloseDocument event.
Folio.onCloseWidget = Folio.onCloseDocument
return Folio
