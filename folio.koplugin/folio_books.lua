-- SPDX-License-Identifier: AGPL-3.0-only
-- Folio borrows KOReader's library. Wider searches run only on request.
-- Only visible thumbnails should ever open documents.
local BookList = require("ui/widget/booklist")
local Collections = require("readcollection")
local Device = require("device")
local FileChooser = require("ui/widget/filechooser")
local FM = require("apps/filemanager/filemanagerutil")
local History = require("readhistory")
local Registry = require("document/documentregistry")
local ffiUtil = require("ffi/util")
local lfs = require("libs/libkoreader-lfs")
local util = require("util")
local _ = require("gettext")

local Index = require("folio_index")
local Books = {}
Books.__index = Books
local function isFile(path)
    return type(path) == "string" and lfs.attributes(path, "mode") == "file"
end

local function clean(s)
    return type(s) == "string" and util.trim(s:gsub("%s+", " ")) or ""
end

-- Read metadata and progress separately, on first use. For example, opening
-- Home does not parse the sidecars of hundreds of earlier history entries.
local Record = {}
function Record:__index(key)
    if key == "title" or key == "author" or key == "series" or key == "authors"
            or key == "genres" or key == "series_index" then
        local props
        if self.ui.document and self.ui.document.file == self.path and self.ui.doc_props then
            props = self.ui.doc_props
        elseif self.ui.bookinfo then
            -- no_open_document reads only cached metadata or user overrides.
            local ok, p = pcall(self.ui.bookinfo.getDocProps, self.ui.bookinfo, self.path, nil, true)
            if ok then props = p end
        end
        props = type(props) == "table" and props or {}
        self.title = clean(props.title)
        if self.title == "" then self.title = FM.splitFileNameType(self.path) end
        Index.describe(self, props)
    elseif (key == "status" or key == "progress") and not rawget(self, "status") then
        local ok, info = pcall(BookList.getBookInfo, self.path)
        info = ok and type(info) == "table" and info or {}
        self.pages = tonumber(info.pages)
        local p = tonumber(info.percent_finished)
        local opened = info.been_opened or (info.been_opened == nil and self.last_read ~= nil)
        if self.ui.document and self.ui.document.file == self.path then
            local footer = self.ui.view and self.ui.view.footer
            p = tonumber(footer and footer.percent_finished) or p
            opened = true
        end
        if p then self.progress = math.max(0, math.min(1, p)) end
        self.status = info.status == "complete" and "finished"
                   or info.status == "abandoned" and "onhold"
                   or (opened or (p and p > 0)) and "reading" or "unread"
    end
    return rawget(self, key)
end

-- Resolve the one selected book using the same caches as the library. Do
-- not scan each collection's other files or open the document for metadata.
function Books:details(path)
    if type(path)~="string" then return nil, _("Book unavailable.") end
    local attr=lfs.attributes(path)
    if not attr or attr.mode~="file" then return nil, _("Book unavailable.") end
    local book=self:record(path,attr.modification)
    book.folder,book.filename=path:match("^(.*)/([^/]+)$")
    if book.folder=="" then book.folder="/" end
    book.filename=book.filename or path
    book.format=(book.filename:match("%.([^%.]+)$") or ""):upper()
    if attr.size and util.getFriendlySize then book.size=util.getFriendlySize(attr.size) end
    local real=ffiUtil.realpath(path) or path
    local names={}
    for name,entries in pairs(Collections.coll) do
        if entries[real] then
            names[#names+1]=name==Collections.default_collection_name and _("Favorites") or name
        end
    end
    table.sort(names)
    book.memberships=table.concat(names,"  ·  ")
    local favorite=Collections.default_collection_name
    if favorite and Collections.coll[favorite] then
        book.favoriteName=favorite
        book.favorite=Collections.coll[favorite][real]~=nil
    end
    book.current=self.ui.document and self.ui.document.file==path
    -- Read the status once before applying the current reader's live values.
    book.canResume=book.status=="reading" or book.status=="onhold"
    if book.current and self.ui.getCurrentPage and self.ui.document.getPageCount then
        local ok,page,pages=pcall(function()
            return self.ui:getCurrentPage(),self.ui.document:getPageCount()
        end)
        if ok and type(page)=="number" and type(pages)=="number" and page>0 and pages>=page then
            book.page,book.pages=page,pages
            book.progress=page/pages
        end
    end
    return book
end

function Books.new(ui, labels)
    local self = setmetatable({ ui = ui, covers = {}, bytes = 0, times = {}, labels = labels or {} }, Books)
    for _, item in ipairs(History.hist) do
        if item.file then self.times[item.file] = item.time end
    end
    return self
end

function Books:record(path, modified)
    return setmetatable({ ui = self.ui, path = path, is_dir = false,
                          last_read = self.times[path], modified = modified or 0 }, Record)
end

function Books:history(limit)
    local out = {}
    if limit and limit < 1 then return out end
    for _, item in ipairs(History.hist) do
        if isFile(item.file) then
            out[#out+1] = self:record(item.file)
            if limit and #out >= limit then break end
        end
    end
    return out
end

function Books:resume()
    local path = self.ui.document and self.ui.document.file or G_reader_settings:readSetting("lastfile")
    if isFile(path) then return self:record(path) end
    return self:history(1)[1]
end

local function inside(path, root)
    return path and (root == "/" or path == root or path:sub(1, #root+1) == root.."/")
end

local function checkDir(path)
    if type(path) ~= "string" or path == "" then return nil, _("Choose a folder.") end
    local real = ffiUtil.realpath(path)
    if not real or lfs.attributes(real, "mode") ~= "directory" then
        return nil, _("Folder unavailable. Check storage and permissions.")
    end
    local home = G_reader_settings:readSetting("home_dir")
    if home and G_reader_settings:isTrue("lock_home_folder") then
        local root = ffiUtil.realpath(home)
        if not root or not inside(real, root) then return nil, _("KOReader’s home folder is locked.") end
        return real, nil, root
    end
    return real
end

local function readDir(path)
    local ok, it, handle = pcall(lfs.dir, path)
    if ok and it then return it, handle end
    return nil, _("Can’t read this folder. Check storage permissions.")
end

function Books:canBrowse(path)
    local dir, msg = checkDir(path)
    if not dir then return false, msg end
    local iter, handle = readDir(dir)
    if not iter then return false, handle end
    if handle and handle.close then handle:close() end
    return true
end

function Books:homeDir()
    local path = FM.getHomeFolder()
    if self:canBrowse(path) then return ffiUtil.realpath(path) or path end
    if self:canBrowse(Device.home_dir) then return ffiUtil.realpath(Device.home_dir) or path end
    return path
end

-- Android names its primary shared (usually built-in) volume "external".
-- KOReader exposes it as Device.home_dir and a second volume via hasExternalSD.
-- Mount UUIDs alone cannot distinguish an SD card from a USB drive.
function Books:places()
    local list, seen, warning = {}, {}
    local function add(path, kind, title)
        if type(path) ~= "string" or path == "" then return end
        local ok, msg = self:canBrowse(path)
        if not ok then return msg end
        local real = ffiUtil.realpath(path)
        if real and not seen[real] then
            seen[real] = true
            list[#list+1] = { title = self.labels[real] or title, original = title, path = real, kind = kind }
        end
    end
    local internal = Device.home_dir
    local locked = G_reader_settings:isTrue("lock_home_folder") and G_reader_settings:readSetting("home_dir")
    if not locked then warning = add(internal, "internal", _("Internal storage")) end
    if internal then
        add(ffiUtil.joinPath(internal, "Books"), "books", _("Books"))
        if Device:isAndroid() then add(ffiUtil.joinPath(internal, "Download"), "downloads", _("Downloads")) end
    end
    local msg = add(FM.getHomeFolder(), "home", _("Home folder"))
    warning = warning or msg
    if locked then return list, warning end
    local function removable(path)
        local label = path:match("([^/]+)/?$") or path
        local lower = label:lower()
        local usb = lower:find("usb", 1, true) or lower:find("otg", 1, true)
        return add(path, usb and "usb" or "external",
            (usb and _("USB storage") or _("External storage")) .. " · " .. label)
    end
    local ok, mounted, external = pcall(Device.hasExternalSD, Device)
    if ok and mounted and type(external) == "string" and external ~= "" then
        local ext_warning = removable(external)
        warning = warning or ext_warning
    end
    if Device:isAndroid() then
        -- Check only direct entries in Android's public volume directory. An
        -- inaccessible /storage parent is normal on some versions of Android.
        local iter, handle = readDir("/storage")
        if iter then
            local paths = {}
            for name in iter, handle do
                if name:sub(1, 1) ~= "." and name ~= "emulated" and name ~= "self" then
                    paths[#paths+1] = "/storage/" .. name
                end
            end
            table.sort(paths)
            for _, path in ipairs(paths) do removable(path) end
        end
    end
    return list, warning
end

-- Build the visible list once per navigation, including a way to manage
-- detached drives. A home-folder lock takes precedence over saved pins.
function Books:shortcuts(pins)
    local places,warning=self:places()
    local byPath,added,rows={},{},{}
    for _,v in ipairs(places) do byPath[v.path]=v end
    local locked=G_reader_settings:isTrue("lock_home_folder") and G_reader_settings:readSetting("home_dir")
    for _,path in ipairs(pins) do
        if type(path)=="string" and not added[path] then
            local place=byPath[path]
            if not place then
                local ok=self:canBrowse(path)
                if ok or not locked then
                    local name=path:match("[^/]+$") or path
                    place={title=self.labels[path] or name,original=name,path=path,kind="pin",offline=not ok}
                end
            end
            if place then
                place.pinned=true
                rows[#rows+1]=place
                added[path]=true
            end
        end
    end
    for _,v in ipairs(places) do
        if not added[v.path] then
            v.section=#rows>0 and rows[#rows].pinned
            rows[#rows+1]=v
        end
    end
    return rows,warning
end

local function visible(name)
    return name ~= "." and name ~= ".." and name:sub(1, 2) ~= "._"
        and (FileChooser.show_hidden or name:sub(1, 1) ~= ".")
end

-- A search owns at most one directory handle. Each step yields to KOReader
-- after a small amount of work, even when one folder has thousands of files.
local Search = {}
Search.__index = Search

function Search:stop(reason)
    if self.done then return end
    if self.handle and self.handle.close then pcall(self.handle.close, self.handle) end
    self.handle, self.iterator, self.pending = nil, nil, nil
    self.entries, self.annotated, self.cached, self.titles = nil, nil, nil, nil
    self.done, self.reason = true, reason
end

function Search:nextFolder()
    local path = table.remove(self.pending)
    if not path then self:stop("complete") return end
    if self.folders >= 10000 then self:stop("limit") return end
    local dir = checkDir(path)
    -- A drive can disappear or a link can change after it was enqueued.
    if dir == path then
        local it, handle = readDir(dir)
        if it then
            self.folder, self.iterator, self.handle = dir, it, handle
            self.folders = self.folders + 1
            return
        end
    end
    self.skipped = self.skipped + 1
end

function Search:add(book, kind, hint)
    book.match, book.hint = kind, hint
    self.matches[#self.matches+1] = book
    if self.limit and #self.matches >= self.limit then self:stop("limit") end
end

-- Only one book's annotation list is borrowed at a time. Walk long lists in
-- the same bounded steps as directories. Retain no note text in results.
function Search:nextAnnotation()
    local kind, hint = Index.annotationMatch(self.entries[self.entry], self.needle)
    self.entry = self.entry + 1
    if kind then self:add(self.annotated, kind, hint) end
    if kind or self.entry > #self.entries then
        self.entries, self.annotated = nil, nil
    end
end

function Search:inspect(name)
    if not visible(name) then return end
    local path = ffiUtil.joinPath(self.folder, name)
    local attr = lfs.attributes(path)
    if not attr then return end
    if self.mode == "folder" then
        -- Resolve links before listing their targets in a locked library.
        if self.lock and not inside(ffiUtil.realpath(path), self.lock) then return end
        if attr.mode == "directory" and FileChooser:show_dir(name) then
            self:add({ path=path, title=name, is_dir=true, author="", series="" })
        elseif attr.mode == "file" and FileChooser:show_file(name) and Registry:hasProvider(path) then
            self:add(self.books:record(path, attr.modification))
        end
        return
    end
    if attr.mode == "directory" and FileChooser:show_dir(name) then
        -- Don't follow directory symlinks out of scope or around a cycle.
        if ffiUtil.realpath(path) == path then
            if #self.pending >= 10000 then self:stop("limit") return end
            self.pending[#self.pending+1] = path
        end
        return
    end
    if attr.mode ~= "file" or not FileChooser:show_file(name) then return end
    if self.mode == "files" and not util.stringLower(clean(name)):find(self.needle, 1, true) then return end
    if self.mode ~= "files" and Registry.isImageFile and Registry:isImageFile(path) then return end
    if not Registry:hasProvider(path) or ffiUtil.realpath(path) ~= path then return end
    local book = self.books:record(path, attr.modification)
    book.filename, book.folder = name, self.folder
    if self.mode == "files" then return self:add(book, "file") end
    if self.mode == "catalog" then
        -- Resolve once, while the scheduler can yield. Sorting or switching
        -- between groups will reuse these fields without a second scan.
        local key = util.stringLower(book.title)
        local prior = self.titles[key]
        if prior then prior.duplicate, book.duplicate = true, true end
        self.titles[key] = book
        self.byPath[path] = book
        return self:add(book)
    end
    if self.mode ~= "notes" then
        local cached = self.cached and self.cached[path]
        local source = cached and cached.modified == book.modified and cached or book
        local kind, hint = Index.match(source, self)
        if source ~= book and kind then
            book.title, book.author = source.title, source.author
        end
        if kind then return self:add(book, kind, hint) end
    end
    local entries, failed = Index.annotations(book)
    if failed then self.skipped = self.skipped + 1 end
    if entries then self.entries, self.annotated, self.entry = entries, book, 1 end
end

function Search:groupsFor(kind)
    return Index.groups(self, kind)
end

function Search:step(budget, expired)
    for i=1,budget do
        if self.done or (i > 1 and expired and expired()) then break end
        if self.mode == "prepare" then
            local book = self.source[#self.matches+1]
            if not book then self:stop("complete") break end
            if not book.is_dir then
                if self.metadata then local _title = book.title end
                if self.progress then local _status = book.status end
            end
            self.matches[#self.matches+1] = book
        elseif self.entries then
            self:nextAnnotation()
        elseif not self.iterator then
            self:nextFolder()
        else
            local ok, name = pcall(self.iterator, self.handle)
            if not ok then
                if self.handle and self.handle.close then pcall(self.handle.close, self.handle) end
                self.skipped = self.skipped + 1
            end
            if not ok or not name then
                self.iterator, self.handle = nil, nil -- lfs closes at EOF
            else
                self:inspect(name)
            end
        end
    end
    return self.done
end

-- Sorts and filters can trigger sidecar reads for every unvisited book.
-- Prime only the requested fields in batches, then sort the cached values.
function Books:prepareView(items, query, sort, filter)
    local metadata = query ~= "" or sort ~= "recent"
    local progress = filter ~= "all"
    if #items <= 96 or not (metadata or progress) then return end
    for _, b in ipairs(items) do
        if not b.is_dir and ((metadata and not rawget(b, "title")) or (progress and not rawget(b, "status"))) then
            return setmetatable({
                mode="prepare", metadata=metadata, progress=progress,
                matches={}, source=items, skipped=0,
            }, Search)
        end
    end
end

function Books:beginFolder(path)
    local dir, msg, root = checkDir(path)
    if not dir then return nil, msg end
    local iter, handle = readDir(dir)
    if not iter then return nil, handle end
    return setmetatable({
        books=self, mode="folder", folder=dir, lock=root, iterator=iter, handle=handle,
        matches={}, pending={}, skipped=0,
    }, Search)
end

function Books:folder(path)
    local job, msg = self:beginFolder(path)
    if not job then return nil, msg end
    while not job:step(96) do end
    return job.matches
end

function Books:searchFiles(query, scope)
    return self:scan(query, scope, "files")
end

function Books:scan(query, scope, mode, catalog)
    mode = mode or "all"
    query = clean(query)
    if mode ~= "catalog" and query == "" then return nil, _("Enter a search term.") end
    local places, warning = self:places()
    local roots = {}
    -- Keep nested shortcuts for browsing but search each physical tree once.
    for _, place in ipairs(places) do
        local nested = false
        for _, other in ipairs(places) do
            if other ~= place and inside(place.path, other.path) then nested = true break end
        end
        if not nested then roots[#roots+1] = place end
    end
    local pending = {}
    if scope then
        local dir, err = checkDir(scope.path)
        if not dir then return nil, err end
        pending[1] = dir
    else
        for i=#roots,1,-1 do pending[#pending+1] = roots[i].path end
    end
    if #pending == 0 then return nil, warning or _("No storage is available.") end
    return setmetatable({
        books=self, mode=mode, query=query, needle=util.stringLower(query), scope=scope,
        collections=mode=="all" and Index.collections(util.stringLower(query)) or nil,
        limit=mode=="catalog" and 20000 or 300, groups={}, byId={}, titles={}, byPath={},
        cached=catalog and catalog.done and catalog.byPath or nil,
        roots=roots, pending=pending, matches={}, folders=0, skipped=0,
        warning=not scope and warning or nil,
    }, Search)
end

function Search:location(folder, compact)
    for _, root in ipairs(self.roots) do
        if inside(folder, root.path) then
            local label=self.books.labels[root.path] or root.original or root.title
            local suffix=folder:sub(#root.path+1)
            if compact and suffix~="" then
                if not self.books.labels[root.path] then
                    label=({internal="Internal",external="External",usb="USB"})[root.kind] or label
                end
                suffix="/"..(suffix:match("[^/]+$") or "")
            end
            return label .. suffix:gsub("/", "  ›  ")
        end
    end
    return folder
end

function Books:filter(books, query, sort, filter)
    local out, titles, authors = {}, {}, {}
    local needle = util.stringLower(clean(query))
    for _, b in ipairs(books) do
        local keep = not filter or filter == "all" or b.status == filter
        if keep and needle ~= "" then
            local filename = b.path:match("[^/]+$") or b.path
            local genres = b.genres and table.concat(b.genres, " ") or ""
            local text = table.concat({ b.title, b.author or "", b.series or "", genres, filename }, " ")
            keep = util.stringLower(text):find(needle, 1, true)
        end
        if keep then
            out[#out+1] = b
            if b.is_dir or sort == "title" or sort == "author" or sort == "series" then
                titles[b] = util.stringLower(b.title)
                if sort == "author" and not b.is_dir then
                    authors[b] = util.stringLower(b.author or "")
                end
            end
        end
    end
    table.sort(out, function(a, b)
        if a.is_dir and not b.is_dir then return true end
        if b.is_dir and not a.is_dir then return false end
        if sort == "series" and not a.is_dir and a.series_index ~= b.series_index then
            return a.series_index < b.series_index
        end
        if authors[a] ~= authors[b] then
            if authors[a] == "" then return false end
            if authors[b] == "" then return true end
            return authors[a] < authors[b]
        end
        if titles[a] then
            if titles[a] ~= titles[b] then return titles[a] < titles[b] end
        elseif (a.last_read or 0) ~= (b.last_read or 0) then
            return (a.last_read or 0) > (b.last_read or 0)
        elseif (a.modified or 0) ~= (b.modified or 0) then
            return (a.modified or 0) > (b.modified or 0)
        end
        return a.path < b.path
    end)
    return out
end

function Books:collections()
    local out = {}
    for name, entries in pairs(Collections.coll) do
        local books = {}
        for path, item in pairs(entries) do
            if isFile(path) then
                local b = self:record(path, item.attr and item.attr.modification)
                b.order = item.order
                books[#books+1] = b
            end
        end
        table.sort(books, function(a,b)
            local oa, ob = tonumber(a.order) or math.huge, tonumber(b.order) or math.huge
            if oa ~= ob then return oa < ob end
            return a.path < b.path
        end)
        local label = name == Collections.default_collection_name and _("Favorites") or name
        out[#out+1] = { name = name, display_name = label, count = #books, books = books }
    end
    table.sort(out, function(a,b)
        return util.stringLower(a.display_name) < util.stringLower(b.display_name)
    end)
    return out
end

local function saveCollection(name)
    -- KOReader's write returns nil on success.
    return Collections:write({ [name] = true }) ~= false
end

function Books:createCollection(name)
    name = util.trim(name or "")
    if name == "" then return nil, _("Enter a collection name.") end
    if Collections.coll[name] or name == _("Favorites") then return nil, _("That collection already exists.") end
    local ok, saved = pcall(function()
        Collections:addCollection(name)
        return saveCollection(name)
    end)
    if not ok or not saved then
        Collections:removeCollection(name)
        return nil, _("Couldn’t save this collection.")
    end
    return true
end

-- Only record actual membership changes. Existing members survive undo and
-- removed books get their manual order back. No book files are ever changed.
function Books:changeCollection(name, books, add)
    local collection = Collections.coll[name]
    if not collection then return nil, _("Collection unavailable.") end
    local edits, seen = {}, {}
    for i = 1, #books do
        local book = books[i]
        if not book.is_dir then
            local file = ffiUtil.realpath(book.path)
            if not isFile(file) then return nil, _("Book unavailable.") end
            local member = collection[file]
            if not seen[file] and ((add and not member) or (not add and member)) then
                edits[#edits+1] = { path = file, before = member }
                seen[file] = true
            end
        end
    end
    if #edits == 0 then return nil, _("No books changed.") end
    local function restore(field)
        for _, edit in ipairs(edits) do
            collection[edit.path] = edit[field]
        end
    end
    local ok, saved = pcall(function()
        for _, edit in ipairs(edits) do
            if add then
                Collections:addItem(edit.path, name)
                edit.after = assert(collection[edit.path])
            else
                assert(Collections:removeItem(edit.path, name, true))
            end
        end
        return saveCollection(name)
    end)
    if not ok or not saved then
        restore("before")
        return nil, _("Couldn’t save this collection.")
    end
    return function()
        if not edits or Collections.coll[name] ~= collection then return nil, _("Collection changed.") end
        for i = 1, #edits do
            local edit = edits[i]
            if collection[edit.path] ~= edit.after then return nil, _("Collection changed.") end
        end
        restore("before")
        local success, written = pcall(saveCollection, name)
        if not success or not written then
            restore("after")
            return nil, _("Couldn’t save this collection.")
        end
        edits = nil
        return true
    end
end

local function extractCover(ui, path)
    -- Own exactly one registry reference, except for the already open book.
    -- This lets us close even a corrupt document if KOReader's extractor
    -- throws. Look up the custom cover first so a large book needn't open.
    local custom = require("docsettings"):findCustomCoverFile(path)
    local source = custom or path
    local current = ui.document and ui.document.file == source
    if not current and not Registry:hasProvider(source) then return end
    local doc = current and ui.document or Registry:openDocument(source)
    if not doc then return end
    local ok, bb = pcall(function()
        if doc.is_locked then return end
        if not current and doc.loadDocument and not doc:loadDocument(false) then return end
        return ui.bookinfo:getCoverImage(doc, nil, true)
    end)
    if not current then pcall(doc.close, doc) end
    if ok then return bb end
end

local function loadCover(ui, path)
    -- Use the already loaded Cover Browser implementation, if present. Its
    -- getBookInfo(path, true) creates an independently owned bitmap.
    local manager = ui.coverbrowser and package.loaded.bookinfomanager
    if type(manager) == "table" and manager.getBookInfo then
        local ok, meta = pcall(manager.getBookInfo, manager, path, true)
        if ok and type(meta) == "table" then
            if meta.ignore_cover then
                if meta.cover_bb then meta.cover_bb:free() end
                return
            end
            if meta.cover_bb then return meta.cover_bb end
            if meta.cover_fetched and not meta.has_cover then return end
        end
    end
    if ui.bookinfo then
        local ok, bb = pcall(extractCover, ui, path)
        if ok then return bb end
    end
end

local function fit(bb, w, h)
    local bw, bh = bb:getWidth(), bb:getHeight()
    if bw <= 0 or bh <= 0 then return end
    local ratio = math.min(w / bw, h / bh, 1024 / math.max(bw, bh))
    local width = math.max(1, math.floor(bw * ratio))
    local height = math.max(1, math.floor(bh * ratio))
    return require("ui/renderimage"):scaleBlitBuffer(bb, width, height, false)
end

-- Returned buffers are borrowed for immediate painting (image_disposable =
-- false). Entries live until eviction or release; failed covers cost one slot.
function Books:cover(book, maxw, maxh)
    if book.is_dir or maxw < 1 or maxh < 1 then return end
    local list, larger = self.covers
    for i, entry in ipairs(list) do
        if entry.path == book.path then
            if entry.missing or (entry.w == maxw and entry.h == maxh) then
                if i > 1 then table.insert(list, 1, table.remove(list, i)) end
                return entry.bb
            end
            -- Reuse a larger thumbnail when moving from Home to a list.
            if entry.bb and entry.w >= maxw and entry.h >= maxh then larger = entry.bb end
        end
    end
    if not larger and not isFile(book.path) then return end
    local item = { path = book.path, w = maxw, h = maxh, bytes = 0 }
    local raw = larger or loadCover(self.ui, book.path)
    if raw then
        local ok, bb = pcall(fit, raw, maxw, maxh)
        if larger and ok and bb == raw then return bb end
        if not larger and (not ok or raw ~= bb) then raw:free() end
        if ok and bb then
            item.bb = bb
            item.bytes = bb:getWidth() * bb:getHeight() * 4
        end
    else
        item.missing = true
    end
    self.bytes = self.bytes + item.bytes
    table.insert(list, 1, item)
    while #list > 48 or self.bytes > 16 * 1024 * 1024 do
        local old = table.remove(list)
        self.bytes = self.bytes - old.bytes
        if old.bb then old.bb:free() end
    end
    return item.bb
end

function Books:release()
    for _, item in ipairs(self.covers) do
        if item.bb then item.bb:free() end
    end
    self.covers, self.bytes = {}, 0
end

function Books:open(book)
    if not book or book.is_dir or not isFile(book.path) then return nil, _("Book unavailable.") end
    FM.openFile(self.ui, book.path)
    return true
end

return Books
