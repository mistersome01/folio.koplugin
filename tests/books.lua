-- SPDX-License-Identifier: AGPL-3.0-only
-- Run with "luajit tests/books.lua" from the project root. To also use
-- KOReader's real ReadCollection, UTF-8, filesystem, scaling and blitbuffers,
-- run FOLIO_NATIVE=1 luajit /absolute/project/tests/books.lua from a KOReader
-- runtime. Both modes keep book data and collection writes in memory.
local root = arg[0]:match("^(.*[/])tests/books%.lua$") or "./"
local plugin = os.getenv("FOLIO_PLUGIN_DIR") or root.."folio.koplugin"
package.path = plugin.."/?.lua;"..package.path
local native = os.getenv("FOLIO_NATIVE") == "1"
local loaded = package.loaded
local primary, sd, usb = "/storage/emulated/0", "/storage/12AB-34CD", "/storage/usb1"
local home = primary .. "/Books"
local a, b, c = home.."/One.epub", home.."/Two.pdf", home.."/[3].epub"
local other, missing = sd.."/Other.epub", usb.."/Gone.pdf"
local settings = { home_dir = home, lastfile = missing, legacy_image_scaling = true }
function settings:readSetting(key) return self[key] end
function settings:isTrue(key) return self[key] == true end
G_reader_settings = settings
loaded.device = {
    home_dir = primary, isAndroid = function() return true end,
    hasExternalSD = function() return true, sd end,
}
loaded.gettext = setmetatable({}, { __call = function(_, s) return s end })
local BB, real_lfs, real_ffi
if native then
    package.path = "frontend/?.lua;" .. package.path
    require("ffi/loadlib")
    real_lfs, real_ffi = require("libs/libkoreader-lfs"), require("ffi/util")
    BB = require("ffi/blitbuffer")
    require("ui/renderimage")
    require("util")
else
    loaded.util = {
        trim = function(s) return s:match("^%s*(.-)%s*$") end,
        stringLower = string.lower,
    }
end

-- Android storage aliases, a denied mount and a link out of the home folder.
local dirs = {
    ["/storage"] = {".", "..", "self", "emulated", "12AB-34CD", "usb1", "alias", "denied"},
    [primary] = {"Books"}, [sd] = {"Other.epub"}, [usb] = {}, ["/storage/denied"] = {},
    [home] = {".", "..", "One.epub", "Two.pdf", "[3].epub", "Bookshelf", "One.sdr",
              ".hidden.epub", "._One.epub", "Unsupported.xyz", "Elsewhere", "Link.epub"},
    [home.."/Bookshelf"] = {"Deep.epub"}, [home.."/One.sdr"] = {}, [home.."helf"] = {},
}
local files = { [a] = 1, [b] = 3, [c] = 9, [other] = 4 }
for _, f in ipairs({".hidden.epub", "._One.epub", "Unsupported.xyz", "Bookshelf/Deep.epub"}) do
    files[home.."/"..f] = 1
end
local links = { ["/storage/alias"] = sd, ["/sdcard"] = primary,
                [home.."/Elsewhere"] = sd, [home.."/Link.epub"] = other }
local denied = { ["/storage/denied"] = true }
local handles = 0
local function realpath(path)
    path = links[path] or path
    if dirs[path] or files[path] then return path end
end
loaded["ffi/util"] = {
    realpath = realpath, joinPath = function(p, n) return p.."/"..n end,
}
local fs = {}
function fs.attributes(path, key)
    path = realpath(path)
    if not path then return end
    local attr = { mode = dirs[path] and "directory" or "file", modification = files[path] }
    return key and attr[key] or attr
end
function fs.dir(path)
    assert(dirs[path] and not denied[path], "unreadable")
    handles = handles + 1
    local i = 0
    local handle = { close = function() handles = handles - 1 end }
    return function()
        i = i + 1
        if not dirs[path][i] then handle:close() end
        return dirs[path][i]
    end, handle
end
loaded["libs/libkoreader-lfs"] = fs
loaded["ui/widget/filechooser"] = {
    show_dir = function(_, name) return not name:match("%.sdr$") end,
    show_file = function() return true end,
}
local opened
loaded["apps/filemanager/filemanagerutil"] = {
    getHomeFolder = function() return settings.home_dir or primary end,
    splitFileNameType = function(path) return path:match("([^/]+)%.[^.]+$") end,
    openFile = function(ui, path) opened = { ui, path } end,
}
loaded.readhistory = { hist = {
    { file = missing, time = 99 }, { file = b, time = 20 }, { file = a, time = 10 },
} }
local metadata_reads, progress_reads = 0, 0
local props = {
    [a] = { title = "  River\nWalk ", authors = "Ada", series = "Hiking" },
    [b] = { title = "Atlas", authors = "Ada B" },
}
local progress = {
    [a] = { status = "complete", percent_finished = 1.01 },
    [b] = { been_opened = true, percent_finished = 0.4 },
    [other] = { status = "abandoned", percent_finished = -1 },
}
loaded["ui/widget/booklist"] = { getBookInfo = function(path)
    progress_reads = progress_reads + 1
    return progress[path] or {}
end }
local ui = { bookinfo = {} }
function ui.bookinfo:getDocProps(path, _, no_open)
    assert(no_open)
    metadata_reads = metadata_reads + 1
    return props[path]
end
local registry = {}
function registry:hasProvider(path) return path:match("%.epub$") or path:match("%.pdf$") end
loaded["document/documentregistry"] = registry

local coll = { coll = { favorites = {} }, default_collection_name = "favorites" }
function coll:addCollection(name) self.coll[name] = {} end
function coll:removeCollection(name) self.coll[name] = nil end
function coll:addItem(path, name)
    local order = 1
    for _, item in pairs(self.coll[name]) do order = math.max(order, item.order + 1) end
    self.coll[name][path] = { file = path, order = order }
end
function coll:removeItem(path, name, no_write)
    assert(no_write)
    self.coll[name][path] = nil
    return true
end
if native then
    loaded.datastorage = { getSettingsDir = function() return "/virtual" end }
    local store = { data = { favorites = {} } }
    function store:hasNot(key) return not self.data[key] end
    function store:saveSetting(key, value) self.data[key] = value end
    function store:flush() end
    loaded.luasettings = { open = function() return store end }
    coll = require("readcollection")
end
local write, writes, fail = coll.write, 0, false
function coll:write(updated)
    if fail then error("write failed") end
    writes = writes + 1
    assert(updated and next(updated) and not next(updated, next(updated)))
    if write then return write(self, updated) end
end
loaded.readcollection = coll
local Books = dofile(plugin.."/folio_books.lua")
local books = Books.new(ui)

local places, warning = books:places()
assert(#places == 4 and not warning and places[1].path == primary)
assert(places[2].path == home and places[3].path == sd and places[4].kind == "usb")
local labeled=Books.new(ui,{[sd]="Travel card"})
local shortcuts=labeled:shortcuts({sd,sd,home.."/Bookshelf"})
assert(#shortcuts==5 and shortcuts[1].title=="Travel card" and shortcuts[1].pinned)
assert(shortcuts[2].title=="Bookshelf" and shortcuts[3].section)
assert(labeled:searchFiles("other"):location(sd)=="Travel card")
denied["/storage"], denied[sd] = true, true
shortcuts=labeled:shortcuts({sd})
assert(shortcuts[1].offline and shortcuts[1].title=="Travel card")
places, warning = books:places()
assert(#places == 2 and warning and not books:canBrowse(sd) and not books:folder(sd))
denied["/storage"], denied[sd] = nil, nil
assert(books:homeDir() == home and books:canBrowse("/sdcard"))
assert(#books:folder(home) == 6)
settings.lock_home_folder = true
shortcuts=labeled:shortcuts({sd,home.."/Bookshelf"})
assert(#shortcuts==2 and shortcuts[1].title=="Bookshelf" and shortcuts[2].path==home)
assert(not books:canBrowse(home.."helf") and not books:folder(home.."/Elsewhere"))
assert(#books:places() == 1 and #books:folder(home) == 4)
loaded["ui/widget/filechooser"].show_hidden = true
assert(#books:folder(home) == 5 and handles == 0)
loaded["ui/widget/filechooser"].show_hidden = false

local list = books:folder(home)
local recent = books:filter(list, "", "recent", "all")
local folder, two, one, three = unpack(recent)
assert(folder.is_dir and two.path == b and one.path == a and three.path == c)
assert(books:resume().path == b and #books:history() == 2 and #books:history(1) == 1)
assert(metadata_reads == 0 and progress_reads == 0)
assert(one.title == "River Walk" and one.author == "Ada" and metadata_reads == 1)
assert(two.progress == 0.4 and two.status == "reading" and progress_reads == 1)
assert(one.progress == 1 and three.progress == nil and three.title == "[3]")
assert(#books:filter(list, "HIKING") == 1 and #books:filter(list, "[3].EPUB") == 1)
local by_title = books:filter(list, "", "title")
assert(by_title[2] == three and by_title[3] == two and by_title[4] == one)
assert(books:filter(list, "", "author")[2] == one)
assert(books:filter(list, "ada", "title", "finished")[1] == one)
assert(books:filter(list, "", "recent", "unread")[1] == three)
assert(books:filter(list, "", "recent", "reading")[1] == two)
settings.lock_home_folder = false
-- Storage search must not open books, read all metadata, walk sidecars,
-- double-count aliases, or let a link escape the requested tree.
local function search(term, scope)
    local job = assert(books:searchFiles(term, scope))
    local steps = 0
    while not job:step(2) do
        steps = steps + 1
        assert(steps < 1000 and handles <= 1)
    end
    assert(handles == 0)
    return job
end
local reads = metadata_reads
local all = search(".EPUB")
assert(#all.matches == 4 and all.reason == "complete" and all.folders == 5)
assert(all:location(home) == "Internal storage  ›  Books")
assert(all:location(sd):match("External storage"))
assert(search("[3]").matches[1].path == c)
assert(search("DEEP").matches[1].folder == home.."/Bookshelf")
assert(#search("other", {path=primary}).matches == 0)
assert(#search("other", {path=sd}).matches == 1)
assert(not books:searchFiles(" "))
assert(metadata_reads == reads)
settings.lock_home_folder = true
assert(#search("other").matches == 0 and not books:searchFiles("x", {path=sd}))
settings.lock_home_folder = false
local cancelled = assert(books:searchFiles("deep"))
assert(not cancelled:step(1) and handles == 1)
cancelled:stop("stopped")
assert(cancelled:step(8) and cancelled.reason == "stopped" and handles == 0)
local unplugged = assert(books:searchFiles("other", {path=sd}))
denied[sd] = true
assert(unplugged:step(5) and unplugged.skipped == 1 and handles == 0)
denied[sd] = nil
local many = {}
for i=1,320 do
    many[i] = tostring(i)..".pdf"
    files[usb.."/"..many[i]] = i
end
dirs[usb] = many
local limited = search(".pdf", {path=usb})
assert(limited.reason == "limit" and #limited.matches == 300 and handles == 0)
dirs[usb] = {}
-- All books spans the same accessible, non-overlapping storage roots as
-- search. Duplicate titles remain distinct, and grouped browsing reuses
-- each cached record rather than opening the entire library again.
local function scan(query, mode, scope)
    local job = assert(books:scan(query, scope, mode))
    local steps = 0
    while not job:step(3) do
        steps = steps + 1
        assert(steps < 1000 and handles <= 1)
    end
    assert(handles == 0)
    return job
end
do
    local savedA, savedOther = props[a], props[other]
    props[a] = {title="River Walk",authors="Ada\nA. Walker\nADA",series="Hiking",series_index="10",
                keywords="Outdoor; Nature, Nature\nAdventure"}
    props[other] = {title="river walk",authors="Ada",series="hiking",series_index=2,genre="Nature"}
    local catalog = scan("", "catalog")
    assert(catalog.reason=="complete" and #catalog.matches==5 and #catalog.roots==3)
    local before = metadata_reads
    local writers = catalog:groupsFor("authors")
    assert(#writers == 3 and writers[1].title=="A. Walker")
    assert(#writers[2].books==2 and writers[2].books[1].duplicate and writers[2].books[2].duplicate)
    local hiking = catalog:groupsFor("series")[1]
    assert(catalog.byId[hiking.key]==hiking and #hiking.books==2)
    assert(books:filter(hiking.books,"","series")[1].path==other)
    assert(#catalog:groupsFor("genres")==3 and #catalog.byId["genres\nnature"].books==2)
    assert(catalog:groupsFor("authors")==writers and metadata_reads==before)
    local cached=assert(books:scan("walker",nil,"all",catalog))
    while not cached:step(4) do end
    assert(#cached.matches==1 and cached.matches[1].path==a and metadata_reads==before)
    assert(cached.matches[1].hint=="Ada, A. Walker" and not catalog.byPath[a].hint)
    assert(#books:filter(catalog.matches,"OUTDOOR","recent","all")==1)
    assert(#scan("a. walker").matches==1 and #scan("hiking").matches==2)
    assert(#scan("Nature").matches==2 and #scan("HIKING","all",{path=sd}).matches==1)
    assert(#scan("River Walk").matches==2 and #scan("River Walk","files").matches==0)
    assert(#scan("Two.PDF").matches==1 and not books:scan("   "))
    coll.coll.favorites[a]={}
    local favorite=scan("FAVORITES").matches
    assert(#favorite==1 and favorite[1].match=="collection" and favorite[1].path==a)
    coll.coll.favorites[a]=nil
    local api = loaded["ui/widget/booklist"]
    local entries = {{note="One hidden PLACE"},{text="a highlighted line",drawer="lighten"}}
    function api.hasBookBeenOpened(path) return path==other end
    function api.getDocSettings(path)
        assert(path==other)
        return {readSetting=function(_,key) assert(key=="annotations") return entries end}
    end
    local note = scan("hidden place").matches[1]
    assert(note.path==other and note.match=="note" and note.hint=="Note" and not note.entries)
    assert(scan("highlighted","notes").matches[1].hint=="Highlight")
    assert(#scan("River Walk","notes").matches==0)
    ui.document,ui.annotation={file=b},{annotations={{note="LIVE diary"}}}
    assert(scan("diary","notes").matches[1].path==b)
    ui.document,ui.annotation=nil,nil
    settings.lock_home_folder=true
    assert(#scan("hidden place").matches==0 and #scan("", "catalog").matches==4)
    settings.lock_home_folder=false
    for i=3,400 do entries[i]={note="Testing"} end
    local interrupted=assert(books:scan("never",{path=sd},"notes"))
    assert(not interrupted:step(20) and interrupted.entries and handles==1)
    interrupted:stop("stopped")
    assert(handles==0 and not interrupted.entries and not interrupted.annotated)
    function api.getDocSettings() error("bad metadata") end
    assert(scan("never","notes").skipped==1)
    api.getDocSettings,api.hasBookBeenOpened=nil,nil
    props[a],props[other]=savedA,savedOther
    dirs[usb]=many
    local large=assert(books:beginFolder(usb))
    assert(not large:step(32) and #large.matches==32 and handles==1)
    large:stop("stopped")
    assert(handles==0 and large:step(500) and #large.matches==32)
    local flat=books:folder(usb)
    assert(not books:prepareView(flat,"","recent","all"))
    local prepare=assert(books:prepareView(flat,"","title","unread"))
    local startMeta,startProgress=metadata_reads,progress_reads
    assert(not prepare:step(20) and metadata_reads==startMeta+20 and progress_reads==startProgress+20)
    while not prepare:step(25) do end
    assert(not books:prepareView(flat,"","title","unread"))
    assert(#books:filter(flat,"","title","unread")==320)
    assert(metadata_reads==startMeta+320 and progress_reads==startProgress+320)
    assert(#scan("","catalog",{path=usb}).matches==320)
    -- A very large collection should stop at its explicit cap, close the
    -- iterator even before EOF, and leave the partial results usable.
    for i=321,20001 do
        many[i] = tostring(i)..".pdf"
        files[usb.."/"..many[i]] = i
    end
    local capped=assert(books:scan("",{path=usb},"catalog"))
    local batches=0
    repeat
        batches=batches+1
        assert(batches<250)
    until capped:step(96)
    assert(capped.reason=="limit" and #capped.matches==20000 and handles==0)
    assert(#books:filter(capped.matches,"19999.pdf","title","all")==1)
    assert(#capped:groupsFor("authors")==0)
    for i=321,20001 do files[usb.."/"..many[i]]=nil end
    dirs[usb]={}
end
assert(books:record(other).status == "onhold" and books:record(other).progress == 0)
assert(not books:open(folder) and not books:open({path=missing}))
assert(books:open(one) and opened[1] == ui and opened[2] == a)
ui.document, ui.doc_props, ui.view = { file = b }, { title = "Live" }, { footer = {percent_finished=0.7} }
assert(books:resume().title == "Live" and books:resume().progress == 0.7)
assert(not books:details(missing) and not books:details(home))
ui.getCurrentPage=function() return 14 end
ui.document.getPageCount=function() return 40 end
local live=books:details(b)
assert(live.current and live.page==14 and live.pages==40 and live.progress==0.35)
assert(live.format=="PDF" and live.filename=="Two.pdf" and live.folder==home)
assert(live.canResume and live.title=="Live")
assert(not books:details(c).canResume)

-- One write per batch. Undo preserves existing members and manual order.
assert(not books:createCollection("  ") and not books:createCollection("Favorites"))
assert(books:createCollection("  Desk ") and not books:createCollection("Desk"))
coll:addItem(a, "Desk")
local details=books:details(a)
assert(details.memberships=="Desk" and details.series=="Hiking" and details.format=="EPUB")
local desk = coll.coll.Desk
local original = desk[a]
local undo = assert(books:changeCollection("Desk", {one, two, two, folder, three}, true))
assert(writes == 2 and desk[b].order == 2 and desk[c].order == 3)
assert(books:collections()[1].count == 3 and books:collections()[1].books[2].path == b)
assert(undo() and not undo() and desk[a] == original and not desk[b] and not desk[c])
undo = assert(books:changeCollection("Desk", {one, one, two}, false))
assert(not desk[a] and undo() and desk[a] == original)
assert(not books:changeCollection("Desk", {one}, true))
assert(not books:changeCollection("Desk", {two, {path=missing}}, true) and not desk[b])
fail = true
assert(not books:createCollection("Rollback") and not coll.coll.Rollback)
assert(not books:changeCollection("Desk", {two, three}, true) and not desk[b] and not desk[c])
fail = false
undo = assert(books:changeCollection("Desk", {two}, true))
fail = true
assert(not undo() and desk[b])
fail = false
coll:addItem(b, "Desk")
assert(not undo() and desk[b]) -- a different entry now owns the same path
desk[b].order = nil
assert(books:collections()[1].books[1].path == a)

local function bitmap(w, h)
    if BB then return BB.new(w, h, BB.TYPE_BBRGB32) end
    return {
        getWidth = function() return w end, getHeight = function() return h end,
        getAllocated = function(self) return self.freed and 0 or 1 end,
        free = function(self) assert(not self.freed) self.freed = true end,
    }
end
if not native then
    loaded["ui/renderimage"] = { scaleBlitBuffer = function(_, bb, w, h, dispose)
        assert(dispose == false)
        if w == bb:getWidth() and h == bb:getHeight() then return bb end
        return bitmap(w, h)
    end }
end
local started, closed, mode, custom, raw = 0, 0
loaded.docsettings = { findCustomCoverFile = function() return custom end }
function registry:openDocument(path)
    started = started + 1
    return {
        file = path, is_locked = mode == "locked",
        loadDocument = function(_, full) assert(full == false) return mode ~= "invalid" end,
        close = function() closed = closed + 1 end,
    }
end
function ui.bookinfo:getCoverImage(doc, file, force)
    assert(force and not file and doc.file == (custom or doc.file))
    if mode == "error" then error("broken document") end
    raw = bitmap(200, 300)
    return raw
end
local thumb = assert(books:cover(one, 100, 160))
assert(thumb:getWidth() == 100 and thumb:getHeight() == 150 and raw:getAllocated() == 0)
assert(books:cover(one, 100, 160) == thumb and started == 1 and closed == 1)
local small = assert(books:cover(one, 50, 75))
assert(small ~= thumb and thumb:getAllocated() == 1 and started == 1)
local live = assert(books:cover(two, 200, 300))
assert(live == raw and started == 1 and closed == 1)
for i, problem in ipairs({"invalid", "locked", "error"}) do
    mode = problem
    local broken = books:record(home.."/"..problem..".epub")
    files[broken.path] = 1
    assert(not books:cover(broken, 80, 120) and not books:cover(broken, 60, 90))
    assert(started == 1+i and closed == started)
end
mode, custom = nil, other
assert(books:cover(three, 50, 80) and closed == started)
custom = nil
ui.coverbrowser = {}
loaded.bookinfomanager = { getBookInfo = function(_, path, want_cover)
    assert(want_cover)
    raw = bitmap(32, 32)
    return { cover_bb = raw, ignore_cover = path == c }
end }
assert(not books:cover(three, 96, 96) and raw:getAllocated() == 0)
local cached = assert(books:cover(books:record(other), 32, 32))
assert(cached == raw and started == 5)
for i = 1, 50 do assert(books:cover(two, i, i)) end
assert(#books.covers == 48 and cached:getAllocated() == 0)
assert(live:getAllocated() == 0 and thumb:getAllocated() == 0)
for i = 1, 5 do assert(books:cover(two, 1024+i, 1024+i)) end
assert(books.bytes <= 16*1024*1024 and #books.covers == 4)
local last = books.covers[1].bb
books:release()
books:release()
assert(last:getAllocated() == 0 and #books.covers == 0 and books.bytes == 0)
if native then
    loaded["libs/libkoreader-lfs"], loaded["ffi/util"] = real_lfs, real_ffi
    local live_books = dofile(plugin.."/folio_books.lua").new(ui)
    assert(live_books:canBrowse(plugin))
    assert(live_books:folder(plugin))
    local live_job = assert(live_books:searchFiles("folio", {path=plugin}))
    assert(live_job:step(100) and live_job.folders >= 2)
    assert(not live_books:canBrowse(plugin.."/folio_books.lua"))
    assert(loaded.util.stringLower("Émile") == "émile")
end
print("Folio books passed (" .. (native and "KOReader runtime" or "standalone") .. ")")
