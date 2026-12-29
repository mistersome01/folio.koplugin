-- An in-memory Android library for the real Folio model. No personal books,
-- history, settings, or removable drives are needed for these screenshots.
local BB = require("ffi/blitbuffer")
local Font = require("ui/font")
local Text = require("ui/widget/textwidget")
local device = require("device")
local scenario = os.getenv("FOLIO_FIXTURE")
local root, card = "/storage/emulated/0", "/storage/49B2-FA37"
local home = root .. "/Books"
local folders = {
    ["/storage"] = { "emulated", "49B2-FA37" },
    [root] = { "Books", "Download" }, [root .. "/Download"] = {},
    [card] = { "Magazines" }, [card .. "/Magazines"] = {},
    [home] = { "Travel" }, [home .. "/Travel"] = {},
}
local titles = {
    { "The Quiet Sea", "Elin Ward", .42, "075558", "f39058", "fcf2db" },
    { "A Room with a View", "E. M. Forster", .18, "c35839", "ffcc76", "fff4df" },
    { "The Waves", "Virginia Woolf", .73, "1e4477", "f2d6a1", "f2f0dd" },
    { "Walden", "Henry David Thoreau", .06, "234f3e", "b4bb73", "fff5cb" },
    { "Emma", "Jane Austen", .65, "f4bbb5", "be4d51", "762032" },
    { "The Odyssey", "Homer", .53, "e3a84c", "fbecb6", "292d30" },
    { "The Secret Garden", "Frances Hodgson Burnett", 1, "435a33", "f7b65e", "fdfbe9" },
    { "The Time Machine", "H. G. Wells", .8 },
    { "A Very Long Title About the North Sea and the History of Tides", "M. Harper" },
    { "A Tale of Two Cities", "Charles Dickens" },
    { "吾輩は猫である", "夏目 漱石" },
}
if scenario == "empty" then titles, folders[home] = {}, {} end
if scenario == "long" then
    titles[1][1], titles[1][2] = "The Quiet Sea and the History of Tides", "An Author with a Very Long Name"
end

-- These simple test covers exercise the same resize and cache path as
-- bitmaps supplied by Cover Browser. Some books deliberately lack artwork.
local function cover(item)
    if not item[4] or scenario == "bare" then return end
    local w, h = 360, 540
    local bb = BB.new(w, h, BB.TYPE_BBRGB32)
    local bg, sun, ink = BB.colorFromString(item[4]), BB.colorFromString(item[5]), BB.colorFromString(item[6])
    bb:paintRectRGB32(0, 0, w, h, bg)
    local function rect(x, y, width, height, color)
        bb:paintRectRGB32(math.floor(x), math.floor(y), width, height, color)
    end
    if item == titles[2] or item == titles[6] then
        -- A row of arches
        bb:paintCircle(180, 284, 62, sun)
        rect(0, 344, w, 196, ink)
        for x = 60, 300, 120 do
            bb:paintCircle(x, 425, 41, bg)
            rect(x - 41, 425, 82, 115, bg)
        end
    elseif item == titles[4] or item == titles[7] then
        -- Forest silhouettes
        bb:paintCircle(205, 329, 82, sun)
        for x = 8, 352, 28 do
            local top = math.floor(302 + 65 * math.sin(x / 82))
            for y = top, h - 1 do
                local radius = (y - top) / 6
                rect(x - radius, y, math.floor(radius * 2) + 1, 1, ink)
            end
        end
    elseif item == titles[5] then
        for i = 0, 7 do
            local a = i * math.pi / 4
            bb:paintCircle(180 + math.floor(82 * math.cos(a)), 360 + math.floor(82 * math.sin(a)), 43, sun)
        end
        bb:paintCircle(180, 360, 45, ink)
    else
        bb:paintCircle(228, 317, 66, sun)
        for x = 0, w - 1 do
            local wave = 360 + 20 * math.sin(x / (item == titles[1] and 56 or 32))
            rect(x, wave, 1, 220, bg)
            for y = 0, 14 do rect(x, wave + 14 * y, 1, 5, ink) end
        end
    end
    local function label(text, y, size, font)
        local widget
        repeat
            local face = Font:getFace(font, size / (device.screen:scaleBySize(600) / 600))
            widget = Text:new{ text = text, face = face, padding = 0, fgcolor = ink }
            size = size - 2
        until widget:getWidth() < w - 38 or size < 12
        widget:paintTo(bb, math.floor((w - widget:getWidth()) / 2), y)
        widget:free()
    end
    local first, last = item[1]:match("^(.*) (%S+)$")
    if #item[1] > 12 then
        label(first, 32, 45, "NotoSerif-Bold.ttf")
        label(last, 87, 45, "NotoSerif-Bold.ttf")
    else
        label(item[1], 68, 58, "NotoSerif-Bold.ttf")
    end
    label(item[2], 163, 24, "NotoSans-Regular.ttf")
    return bb
end

local files, history = {}, {}
local collections = { coll = {}, default_collection_name = "favorites" }
function collections:addCollection(name) self.coll[name] = {} end
function collections:addItem(path, name) self.coll[name][path] = {} end
function collections:removeItem(path, name) self.coll[name][path] = nil return true end
function collections:write() end
for i, item in ipairs(titles) do
    local name = item[1] .. ".epub"
    local path = home .. "/" .. name
    files[path] = item
    table.insert(folders[home], name)
    if item[3] then table.insert(history, { file = path, time = 1700000000 - i }) end
    local group = i % 2 == 0 and "Classics" or "favorites"
    if not collections.coll[group] then collections:addCollection(group) end
    collections:addItem(path, group)
end
if not scenario then
    local file="The Waves.pdf"
    local dir=card.."/Magazines"
    table.insert(folders[dir],file)
    files[dir.."/"..file]={"The Waves","Virginia Woolf"}
end
device.home_dir = root
function device:hasExternalSD() return true, card end
package.loaded["apps/filemanager/filemanagerutil"] = {
    getHomeFolder = function() return home end,
    openFile = function(ui, path) ui.opened = assert(files[path]) end,
}
local savedNotes = {
    [home.."/The Waves.epub"] = {{text="The tide turns", drawer="lighten"}},
    [home.."/Walden.epub"] = {{note="Compare this passage to the tide"}},
}
package.loaded["ui/widget/booklist"] = {
    hasBookBeenOpened = function(path) return savedNotes[path] ~= nil end,
    getDocSettings = function(path)
        return {readSetting=function(_,key) if key=="annotations" then return savedNotes[path] end end}
    end,
    getBookInfo = function(path)
        local p = files[path][3]
        return { pages=p and 264, percent_finished = p, been_opened = p ~= nil, status = p == 1 and "complete" }
    end,
}
package.loaded["ui/widget/filechooser"] = {
    show_file = function() return true end, show_dir = function() return true end,
}
package.loaded["document/documentregistry"].hasProvider = function(_, path) return files[path] end
package.loaded.readhistory = { hist = history }
package.loaded.readcollection = collections
package.loaded.bookinfomanager = {
    getBookInfo = function(_, path) return { cover_bb = cover(files[path]), cover_fetched = true } end,
}

-- Restrict fake file services to folio_books. Widgets use normal file access.
local lfs, ffiutil = require("libs/libkoreader-lfs"), require("ffi/util")
package.loaded["libs/libkoreader-lfs"] = {
    dir = function(path)
        local entries = assert(folders[path])
        local i = 0
        return function() i = i + 1 return entries[i] end
    end,
    attributes = function(path, key)
        local mode = files[path] and "file" or folders[path] and "directory"
        if not mode then return end
        if key == "mode" then return mode end
        return { mode = mode, modification = 1 }
    end,
}
package.loaded["ffi/util"] = setmetatable({
    realpath = function(path) if files[path] or folders[path] then return path end end,
}, { __index = ffiutil })
require("folio_books")
package.loaded["libs/libkoreader-lfs"], package.loaded["ffi/util"] = lfs, ffiutil
return {
    largeFolder = function()
        local path=home.."/Many"
        folders[path]={}
        for i=1,350 do
            local name=("Volume %03d.epub"):format(i)
            folders[path][i]=name
            files[path.."/"..name]={"Volume "..i,"Test Author"}
        end
        return path
    end,
    coverbrowser = {},
    bookinfo = { getDocProps = function(_, path)
        local book=files[path]
        local volume=book==titles[1] and 2 or book==titles[9] and 1
        local tags=book[2]=="Virginia Woolf" and "Classics; Modernism" or
            volume and "Nature; Coast" or book==titles[4] and "Nature; Essays" or "Classics"
        return { title=book[1], authors=book[2], keywords=tags,
            series=volume and "North Sea", series_index=volume }
    end },
}
