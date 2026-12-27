-- Run from a KOReader installation with no desktop window or physical input.
-- All settings, events, and storage roots are confined to the test process.
return function(width, height, dpi, eink, color)
    local project = assert(os.getenv("FOLIO_PROJECT"), "Export FOLIO_PROJECT first")
    local plugin = os.getenv("FOLIO_PLUGIN_DIR") or project .. "/folio.koplugin"
    package.path = "frontend/?.lua;" .. plugin .. "/?.lua;" .. package.path
    require("ffi").log = function() end
    require("ffi/loadlib")
    -- KOReader's standard LuaJIT includes the Lua 5.2 table helpers.
    table.pack = table.pack or function(...) return { n = select("#", ...), ... } end
    table.unpack = table.unpack or unpack
    local BB = require("ffi/blitbuffer")
    local Settings = require("luasettings")
    G_defaults = Settings:wrap{ DGENERIC_ICON_SIZE = 40 }
    G_reader_settings = Settings:wrap{ use_xtext = false, legacy_image_scaling = true }
    local function yes() return true end
    local function no() return false end
    local function noop() end
    local device = {
        isAndroid = yes, isTouchDevice = yes, hasKeys = yes, hasDPad = no,
        hasKeyboard = yes, hasFewKeys = no, hasMultitouch = yes,
        hasScreenKB = no, hasClipboard = no, hasKaleidoWfm = no, hasSymKey = no,
        startTextInput = noop, stopTextInput = noop,
        hasEinkScreen = eink and yes or no, hasColorScreen = color and yes or no,
        input = { group = { Back = { "Back" }, Cursor = { "Up", "Down", "Left", "Right" } } },
    }
    local Geom = require("ui/geometry")
    local screen = require("ffi/framebuffer"):new{
        device = device, dpi = dpi,
        bb = BB.new(width, height, color and BB.TYPE_BBRGB32 or BB.TYPE_BB8),
        isColorEnabled = device.hasColorScreen, isColorScreen = device.hasColorScreen,
        isBGRFrameBuffer = no,
        getSize = function(self) return Geom:new(self:getRawSize()) end,
    }
    screen.bb:fill(BB.COLOR_WHITE)
    device.screen = screen
    package.loaded.device = device
    package.loaded.datastorage = { getDataDir = function() return "." end }
    local fonts = {}
    require("util").findFiles("fonts", function(path, name)
        if name:match("%.[ot]tf$") then table.insert(fonts, path) end
    end)
    package.loaded.fontlist = { fontdir = "fonts/noto", getFontList = function() return fonts end }
    package.loaded["document/documentregistry"] = {
        isImageFile = function(_, path) return path:match("%.png$") or path:match("%.svg$") end,
    }
    package.loaded["ui/uimanager"] = {
        stack = {}, setDirty = noop, forceRePaint = noop, scheduleIn = noop, unschedule = noop,
        nextTick = function(_, fn) return fn() end,
        show = function(self, widget)
            -- As in UIManager:show, ordinary dialogs go beneath modal widgets.
            local i=#self.stack
            while i>0 and not widget.modal and self.stack[i].modal do i=i-1 end
            table.insert(self.stack, i+1, widget)
            if widget.onShow then widget:onShow() end
        end,
        close = function(self, widget)
            for i = #self.stack, 1, -1 do
                if self.stack[i] == widget then table.remove(self.stack, i) end
            end
            if widget.onCloseWidget then widget:onCloseWidget() end
        end,
        getTopmostVisibleWidget = function(self) return self.stack[#self.stack] end,
    }

    -- The small test runtime has LodePNG and NanoSVG, without MuPDF.
    local Image = require("ui/renderimage")
    function Image:renderImageFile(path, _, w, h)
        local ok, png = require("ffi/png").decodeFromFile(path, 4)
        assert(ok, png)
        local original = BB.new(png.width, png.height, BB.TYPE_BBRGB32, png.data)
        original:setAllocated(1)
        return self:scaleBlitBuffer(original, w, h)
    end
    return screen
end
