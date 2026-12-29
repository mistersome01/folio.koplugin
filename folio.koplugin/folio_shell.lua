-- SPDX-License-Identifier: AGPL-3.0-only
local Books = require("folio_books")
local Paint = require("folio_paint")
local Views = require("folio_views")
local Screen = require("device").screen
local InputContainer = require("ui/widget/container/inputcontainer")
local GestureRange = require("ui/gesturerange")
local Geom = require("ui/geometry")
local UIManager = require("ui/uimanager")
local time = require("ui/time")
local logger = require("logger")
-- Standard dialogs must be able to sit above Folio. A modal shell would
-- put KOReader's search, sort and settings dialogs behind the opaque page.
local Shell = InputContainer:extend{ name="Folio", covers_fullscreen=true, stop_events_propagation=true }
local function trim(s) return s:match("^%s*(.-)%s*$") end

function Shell:init()
    self.books = Books.new(self.ui,self.plugin:pref("place_names",{}))
    self.targets, self.selected, self.stack, self.positions = {}, {}, {}, {}
    self.index, self.perPage = 1, 1
    self.sort = self.plugin:pref("sort","recent")
    self.list = self.plugin:pref("list",false)
    self.key_events = {
        FolioBack={{"Back"},{"Esc"}}, FolioNext={{"Tab"}}, FolioPrevious={{"Shift","Tab"}},
        FolioLeft={{"Left"}}, FolioRight={{"Right"}}, FolioUp={{"Up"}}, FolioDown={{"Down"}},
        FolioPress={{"Press"},{"Enter"},{"Space"}}, FolioPageNext={{"RPgFwd"},{"LPgFwd"},{"PageDown"}},
        FolioPagePrev={{"RPgBack"},{"LPgBack"},{"PageUp"}}, FolioSearch={{"Ctrl","F"}},
    }
    self:dimensions(Screen:getWidth(),Screen:getHeight())
    self:go(self.initial and self.initial.tab or "home",self.initial and self.initial.path,true)
end

function Shell:dimensions(w,h)
    self.dimen=Geom:new{x=0,y=0,w=w,h=h}
    self.ges_events={}
    for _,kind in ipairs({"tap","hold","swipe"}) do
        self.ges_events["Folio"..kind:gsub("^%l",string.upper)] = {GestureRange:new{ges=kind,range=self.dimen}}
    end
end

function Shell:onSetDimensions(d)
    local w,h = d and d.w or Screen:getWidth(), d and d.h or Screen:getHeight()
    if w==self.dimen.w and h==self.dimen.h then return end
    self:dimensions(w,h)
    local dialog=self.dialog
    if dialog and not self.resizingDialog then
        self.resizingDialog=true
        -- Android broadcasts SetDimensions and ScreenResize in succession.
        -- Defer until KOReader has finished updating its window stack.
        UIManager:nextTick(function()
            self.resizingDialog=nil
            if not self.closed and self.dialog==dialog then self.resizeDialog() end
        end)
    end
    self:refresh(true)
end
Shell.onScreenResize = Shell.onSetDimensions

function Shell:refresh(full)
    if self.closed then return end
    UIManager:setDirty(self,full and "full" or "ui")
end
function Shell:onShow() self:refresh(true) end
function Shell:onSuspend()
    self:stopSearch()
end

function Shell:onResume()
    -- Android can remount storage while KOReader is in the background.
    if self.closed then return end
    self:stopSearch()
    self.catalog=nil
    if self.tab=="library" or self.tab=="places" or self.tab=="home" or self.tab=="details"
        or self.tab=="catalog" or self.tab=="shelf" then
        self:load()
    elseif self.preparing then self:filterItems() end
    self:refresh()
end

function Shell:onBookMetadataChanged()
    if self.closed then return end
    self:stopSearch()
    self.books:release()
    self.catalog=nil
    self:load()
    self:refresh()
end

function Shell:onCloseWidget()
    self.closed = true
    self:stopSearch()
    if self.dialog then UIManager:close(self.dialog) end
    self.books:release()
    if self.plugin.shell == self then self.plugin.shell = nil end
    UIManager:setDirty(nil,"full")
end

function Shell:showDialog(dialog,resize)
    self.dialog,self.resizeDialog=dialog,resize
    local onClose=dialog.onCloseWidget
    dialog.onCloseWidget=function(widget,...)
        if self.dialog==widget then self.dialog,self.resizeDialog=nil,nil end
        return onClose(widget,...)
    end
    UIManager:show(dialog)
end

function Shell:notify(s)
    UIManager:show(require("ui/widget/infomessage"):new{text=s,timeout=2.5})
end

function Shell:choose(title,choices)
    local dlg
    local p=Paint.new(self.plugin,nil,self.dimen.w,self.dimen.h)
    local buttons={}
    for _,choice in ipairs(choices) do
        buttons[#buttons+1]={{text=choice[1],callback=function()
            UIManager:close(dlg)
            choice[2]()
        end}}
    end
    buttons[#buttons+1]={{text="Cancel",callback=function() UIManager:close(dlg) end}}
    for _,row in ipairs(buttons) do
        row[1].height=p:px(46)
        row[1].font_size=(p.phone and 16 or 19)*p.fontScale
        row[1].background=p.surface
    end
    dlg=require("ui/widget/buttondialog"):new{
        title=title,buttons=buttons,use_info_style=false,
        title_face=require("ui/font"):getFace("tfont",19*p.fontScale),
        width=math.min(self.dimen.w-p:px(24),p:px(470)),
    }
    local frame=dlg.movable[1]
    frame.radius,frame.color,frame.background=p:px(16),p.rim:getColor8(),p.surface
    local function label(widget)
        widget.fgcolor=p.fg:getColor8()
        if widget.update then widget.bgcolor=p.surface widget:update() end
    end
    label(dlg.title_group[1][1])
    for _,row in ipairs(dlg.buttontable.buttons_layout) do
        for _,button in ipairs(row) do label(button.label_widget) end
    end
    local available=self.dimen.h-dlg.movable:getSize().h
    if p.phone and available>p:px(32) then
        dlg.movable:setMovedOffset({x=0,y=math.floor(available/2)-p:px(16)})
    end
    self:showDialog(dlg,function()
        local row=dlg.selected and dlg.selected.y
        UIManager:close(dlg)
        self:choose(title,choices)
        if row and self.dialog.layout then self.dialog:moveFocusTo(1,row) end
    end)
end

function Shell:input(title,key,initial,action,submit,alternative,draftPath)
    local dlg
    local drafts=draftPath and self.plugin:pref(key,{})
    local function save(text)
        if drafts then
            drafts[draftPath]=text~="" and text or nil
            self.plugin:save(key,drafts)
        else self.plugin:save(key,text) end
    end
    local function store()
        if dlg then save(dlg:getInputText()) end
    end
    local function accept(run)
        local text=trim(dlg:getInputText())
        store()
        UIManager:close(dlg)
        if run(text)~=false then save("") end
    end
    local draft = drafts and (drafts[draftPath] or "") or self.plugin:pref(key,"")
    local buttons={{{text="Cancel",id="close",callback=function() store() UIManager:close(dlg) end},
                    {text=action,is_enter_default=true,callback=function() accept(submit) end}}}
    if alternative then
        buttons[2]={{text=alternative[1],callback=function() accept(alternative[2]) end}}
    end
    dlg=require("ui/widget/inputdialog"):new{
        title=title,input=draft~="" and draft or initial,edited_callback=store,
        buttons=buttons,
    }
    self:showDialog(dlg,function()
        store()
        dlg:reinit()
    end)
    dlg:onShowKeyboard()
end

function Shell:load()
    if self.runningJob and self.runningJob~=self.search then self:stopSearch() end
    self.preparing=nil
    self.items, self.err, self.detail, self.group, self.folderJob = nil,nil,nil,nil,nil
    if self.tab=="library" then
        local job,err=self.books:beginFolder(self.path)
        self.folderJob,self.err=job,err
        if job then
            self.items=job.matches
            self.plugin:save("folder",self.path)
            -- Keep a small folder instant. Larger ones continue after the
            -- initial frame and can be stopped or left at any point.
            self:scheduleScan(job,true)
        end
    elseif self.tab=="catalog" or self.tab=="shelf" then
        if self.tab=="shelf" then
            self.group=self.catalog and self.catalog.byId[self.path]
            if not self.group then
                -- An unmount or metadata edit invalidated this group.
                self.tab,self.path,self.index,self.focusKey="catalog",nil,1,nil
                self:clearSelection()
            end
        end
        if not self.catalog then
            self.catalog,self.err=self.books:scan("",nil,"catalog")
            if self.catalog then self:scheduleScan(self.catalog) end
        end
        if self.catalog then
            self.items=self.group and self.group.books or self.catalog.matches
        end
    elseif self.tab=="details" then
        self.detail,self.err=self.books:details(self.path)
        if self.detail and self.detail.folder then
            local dir=self.detail.folder
            self.detail.location=self.books.labels[dir] or dir
            if not self.books.labels[dir] then
                for _,place in ipairs(self.books:places()) do
                    if dir==place.path or dir:sub(1,#place.path+1)==place.path.."/" then
                        self.detail.location=place.title..dir:sub(#place.path+1):gsub("/","  ›  ")
                        break
                    end
                end
            end
        end
    elseif self.tab=="notes" then
        self.items=self.books:history(5)
    elseif self.tab=="places" then
        self.items,self.err=self.books:shortcuts(self.plugin:pref("pins",{}))
    elseif self.tab=="history" then self.items=self.books:history()
    elseif self.tab=="collection" or self.tab=="collections" or self.tab=="pick" then
        self.items=self.books:collections()
        if self.tab=="collection" then
            local current
            for _,item in ipairs(self.items) do
                if item.name==self.path then current=item break end
            end
            self.items=current and current.books or {}
            self.collectionTitle=current and current.display_name or self.path
        end
    elseif self.tab=="home" then
        self.current=self.books:resume()
        if not self.current then self.items=self.books:shortcuts(self.plugin:pref("pins",{})) end
        self.recent={}
        for _,item in ipairs(self.books:history(7)) do
            if not self.current or item.path~=self.current.path then
                self.recent[#self.recent+1]=item
            end
        end
    end
    self:filterItems()
end

function Shell:currentSort()
    if self.group and self.group.kind=="series" then return self.seriesSort or "series" end
    return self.sort
end

function Shell:filterItems()
    if self.preparing then
        self:stopSearch()
        self.preparing=nil
    end
    self.filtered,self.groups=nil,nil
    if self.tab=="catalog" and self.path and self.catalog and self.catalog.done then
        self.groups={}
        local needle=require("util").stringLower(self.query)
        for _,g in ipairs(self.catalog:groupsFor(self.path)) do
            if g.label:find(needle,1,true) then self.groups[#self.groups+1]=g end
        end
    elseif self.tab=="library" or self.tab=="history" or self.tab=="collection"
        or self.tab=="catalog" or self.tab=="shelf" then
        local items,order=self.items or {},self:currentSort()
        if not self.runningJob then
            self.preparing=self.books:prepareView(items,self.query,order,self.filter)
        end
        if self.preparing then
            self.filtered={}
            self:scheduleScan(self.preparing)
        elseif self.runningJob and #items>96 then
            self.filtered={}
        else
            self.filtered=self.books:filter(items,self.query,order,self.filter)
        end
    end
end

function Shell:catalogKind(kind)
    self.path,self.index,self.focusKey=kind,1,nil
    self.query,self.filter="","all"
    self:clearSelection()
    self:filterItems()
    self:refresh()
end

function Shell:refreshCatalog()
    self:stopSearch()
    self.books:release()
    self.catalog,self.index,self.focusKey=nil,1,nil
    self:load()
    self:refresh()
end

function Shell:metadataHelp()
    UIManager:show(require("ui/widget/textviewer"):new{
        title="About book details",
        text="Folio groups books using details saved by KOReader. Genres come from keywords. A book without details still appears under Books by its file name.\n\n"..
            "Open a book in KOReader to save its details. For a whole folder, open it in Folio and choose Menu → Load book details. This option needs Cover Browser in the file browser and an unlocked home folder.\n\n"..
            "Then choose All books → Refresh. Some books have no author, series or keywords.",
    })
end

-- Offer the host's confirmed extraction only from a specific folder.
-- Cover Browser's own recursive scan does not enforce a home-folder lock.
function Shell:cacheFolder()
    local previous=self.stack[#self.stack]
    local browser=self.ui.coverbrowser
    if previous and previous.tab=="library" and previous.path and not self.ui.document
        and browser and type(browser.extractBooksInDirectory)=="function"
        and not G_reader_settings:isTrue("lock_home_folder") then
        return previous.path
    end
end

function Shell:loadBookDetails()
    local folder=self:cacheFolder()
    if not folder or not self.books:canBrowse(folder) then
        return self:notify("Folder unavailable. Check storage.")
    end
    self.catalog=nil
    self.books:release()
    local browser=self.ui.coverbrowser
    local ok=pcall(browser.extractBooksInDirectory,browser,folder)
    if not ok then self:notify("Couldn’t load book details.") end
end

function Shell:go(tab,path,initial,push)
    self:stopSearch()
    if self.filtered and not self.err then
        self.positions[self.tab..(self.path or "")]={index=self.index,query=self.query,filter=self.filter,anchor=self.focusKey}
    end
    if push then
        self.stack[#self.stack+1]={tab=self.tab,path=self.path,index=self.index,query=self.query,
            filter=self.filter,focusKey=self.focusKey,root=self.root,rootTitle=self.rootTitle,
            selected=self.selected,selecting=self.selecting,count=self.count,search=self.search}
    else
        self.stack={}
        self.root,self.rootTitle=nil,nil
    end
    local restore=not push and not path
    if tab=="library" and not path then
        path=self.plugin:pref("folder")
        if not path or path=="" then tab="places" end
    end
    self.tab,self.path,self.search=tab,path,nil
    self.query,self.filter,self.index,self.focusKey="","all",1,nil
    local pos=restore and self.positions[tab..(path or "")]
    if pos then self.query,self.filter,self.index=pos.query,pos.filter,pos.index end
    if tab=="places" then self.root,self.rootTitle=nil,nil end
    if tab~="pick" then self:clearSelection() end
    if tab=="library" and not self.root then self:findRoot() end
    self:load()
    if pos and pos.anchor then self:reveal(pos.anchor)
    elseif restore and tab=="library" and not pos and self.filtered then
        local current=self.books:resume()
        if current then self:reveal(current.path) end
    end
    if not initial then self:refresh() end
end

function Shell:findRoot()
    self.root,self.rootTitle=self.path,self.path
    local best
    for _,place in ipairs(self.books:places()) do
        if (place.path==self.path or (self.path.."/"):sub(1,#place.path+1)==place.path.."/")
           and (not best or #place.path<#best.path) then best=place end
    end
    if best then self.root,self.rootTitle=best.path,best.title end
end

function Shell:folderLabel()
    if self.books.labels[self.path] then return self.books.labels[self.path] end
    if not self.root or self.root==self.path then return self.rootTitle or self.path end
    return self.rootTitle .. self.path:sub(#self.root+1):gsub("/", "  ›  ")
end

function Shell:clearSelection()
    self.selected,self.selecting,self.count={},false,0
end

function Shell:back()
    if self.selecting and self.tab~="pick" then self:clearSelection() self:refresh() return end
    if self.query~="" then self:setQuery("") return end
    self:stopSearch()
    local last=table.remove(self.stack)
    if last then
        self.tab,self.path,self.query,self.filter,self.index=last.tab,last.path,last.query,last.filter,last.index
        self.focusKey,self.root,self.rootTitle=last.focusKey,last.root,last.rootTitle
        self.selected,self.selecting,self.count=last.selected,last.selecting,last.count
        self.search=last.search
        self:load()
        self:refresh()
    elseif self.tab=="library" then self:up()
    elseif self.tab=="collection" then self:go("collections")
    elseif self.tab=="home" or self.tab=="details" then self.plugin:exitShell()
    else self:go("home") end
end

-- Anchor on the book itself. Its position may have changed with a new sort,
-- a rotation, or the addition of files since the previous visit.
function Shell:reveal(path)
    if self.preparing or (self.folderJob and not self.folderJob.done) then self.focusKey=path end
    for i,item in ipairs(self.filtered or {}) do
        if item.path==path then
            self.index,self.focusKey=i,path
            return
        end
    end
end

function Shell:showFolder(book)
    self.root,self.rootTitle=nil,nil
    self:go("library",book.folder,false,true)
    self:reveal(book.path)
end

function Shell:showDetails(book)
    if self.filtered then self.focusKey=book.path end
    self:go("details",book.path,false,true)
end

function Shell:addSingleBook(book)
    -- Keep the original selection state in the navigation stack so that
    -- Back from the picker returns to the same details page.
    self:go("pick",nil,false,true)
    self.selected,self.count,self.selecting={[book.path]=book},1,true
end

function Shell:toggleFavorite(book)
    local undo,err=self.books:changeCollection(book.favoriteName,{book},not book.favorite)
    if not undo then self:notify(err) return end
    self.undo=undo
    self.undoLabel=book.favorite and "Favorite removed" or "Favorite added"
    self:load()
    self:refresh()
end

function Shell:fileInformation(book)
    local info=self.ui.bookinfo
    if info and info.show and (not self.ui.document or book.current) then
        local ok=pcall(info.show,info,book.path)
        if ok then return end
    end
    -- Reader's native information dialog also queries the open page. For
    -- a different book, display just its own data, including long paths.
    local lines={}
    for _,field in ipairs({"title","author","series","format","size","path"}) do
        if book[field] and book[field]~="" then lines[#lines+1]=book[field] end
    end
    UIManager:show(require("ui/widget/textviewer"):new{
        title="Book information",text=table.concat(lines,"\n\n"),
    })
end

-- There is one foreground job per panel. Never let a late callback paint
-- a new screen, or leave an open directory on a drive after navigation.
function Shell:finishScan(job)
    if job==self.preparing then
        self.filtered=self.books:filter(job.matches,self.query,self:currentSort(),self.filter)
        if job.reason=="complete" then self.preparing=nil end
    elseif job==self.catalog or job==self.folderJob then
        self:filterItems()
    end
end

function Shell:stopSearch(keep)
    if self.searchTick then UIManager:unschedule(self.searchTick) end
    local job=self.runningJob
    self.searchTick,self.runningJob=nil,nil
    if job and not job.done then
        job:stop("stopped")
        if keep then self:finishScan(job) end
    end
end

function Shell:scheduleScan(job,immediate)
    local lastPaint=time.now()
    self.runningJob=job
    local function advance(first)
        if self.closed or self.runningJob~=job or job.done then return end
        local deadline=time.now()+time.ms(12)
        local ok,msg=pcall(job.step,job,96,function() return time.now()>=deadline end)
        if not ok then
            logger.warn("Folio scan:",msg)
            job:stop("failed")
        end
        if job.done then
            self.searchTick,self.runningJob=nil,nil
            if not first then
                self:finishScan(job)
                self:refresh()
            end
        else
            -- The folder list stays still until completion. Catalog and
            -- search matches appear in scan order during the scan.
            local now=time.now()
            if now-lastPaint>=time.s(1) and not self.dialog then
                lastPaint=now
                self:refresh()
            end
            UIManager:scheduleIn(0.015,advance)
        end
    end
    self.searchTick=advance
    if immediate then advance(true) else UIManager:scheduleIn(0.015,advance) end
end

function Shell:startSearch(query,scope,mode)
    local job,err=self.books:scan(query,scope,mode,self.catalog)
    if not job then self:notify(err) return false end
    if self.tab~="results" then self:go("results",nil,false,true)
    else self:stopSearch() end
    self.search,self.index,self.focusKey=job,1,nil
    self:scheduleScan(job)
    self:refresh()
    return true
end

function Shell:searchScope()
    local job=self.search
    local choices={{"All storage",function() self:startSearch(job.query,nil,job.mode) end}}
    for _,root in ipairs(job.roots) do
        choices[#choices+1]={root.title,function() self:startSearch(job.query,root,job.mode) end}
    end
    if job.scope then
        local nested=true
        for _,root in ipairs(job.roots) do
            if root.path==job.scope.path then nested=false break end
        end
        if nested then
            choices[#choices+1]={job.scope.title,function() self:startSearch(job.query,job.scope,job.mode) end}
        end
    end
    self:choose("Where to search",choices)
end

function Shell:findBook(mode)
    local job=self.search
    mode=mode or (job and job.mode) or "all"
    local scope=job and job.scope
    local title=mode=="notes" and "Search notes and highlights"
        or mode=="files" and "Find by file name" or "Search books and notes"
    local alternative
    if mode=="all" then
        alternative={"File names only",function(q) return self:startSearch(q,scope,"files") end}
    else
        alternative={"Search books and notes",function(q) return self:startSearch(q,scope,"all") end}
    end
    self:input(title,mode=="notes" and "note_search" or "file_search",job and job.query or "","Search",
        function(q) return self:startSearch(q,scope,mode) end,alternative)
end

function Shell:breadcrumbs()
    local choices={}
    local path=self.path
    while path and path~=self.root and #path>#self.root do
        path=path:match("^(.*)/[^/]+$")
        if path and #path>=#self.root then
            local dest=path
            local label=dest==self.root and self.rootTitle or dest:match("[^/]+$")
            choices[#choices+1]={label,function() self:go("library",dest,false,true) end}
            if #choices==4 then break end
        end
    end
    choices[#choices+1]={"All places",function() self:go("places") end}
    self:choose(self.path,choices)
end

function Shell:up()
    if self.path==self.root then self:go("places") return end
    local parent=self.path:match("^(.*)/[^/]+$")
    if not parent or #parent<#self.root then self:go("places") return end
    local last=self.stack[#self.stack]
    if last and last.path==parent then self.query="" self:back()
    else self:go("library",parent) end
end

function Shell:isPinned(path)
    for _,p in ipairs(self.plugin:pref("pins",{})) do if p==path then return true end end
    return false
end

function Shell:pin(path)
    local pins,found={},false
    for _,p in ipairs(self.plugin:pref("pins",{})) do
        if p==path then found=true else pins[#pins+1]=p end
    end
    if not found then pins[#pins+1]=path end
    self.plugin:save("pins",pins)
    if self.tab=="places" or self.tab=="home" then
        self.index=1
        self:load()
    end
    self:refresh()
end

function Shell:editPlace(place)
    local path=place.path
    local function setName(name)
        self.books.labels[path]=name
        self.plugin:save("place_names",self.books.labels)
        local drafts=self.plugin:pref("place_drafts",{})
        drafts[path]=nil
        self.plugin:save("place_drafts",drafts)
        self:load()
        self:refresh()
    end
    local choices={
        {"Name in Folio",function()
            self:input("Name in Folio","place_drafts",self.books.labels[path] or "","Save",function(value)
                if value=="" then self:notify("Enter a name.") return false end
                setName(value)
            end,nil,path)
        end},
        {place.pinned and "Unpin folder" or "Pin folder",function() self:pin(path) end},
    }
    if self.books.labels[path] then
        choices[#choices+1]={"Use original name",function() setName(nil) end}
    end
    self:choose(place.title.."\n"..path,choices)
end

function Shell:setQuery(text)
    self.index,self.query,self.focusKey=1,text,nil
    self:filterItems()
    self:refresh()
end

function Shell:onFolioSearch()
    if self.tab=="home" or self.tab=="places" or self.tab=="results"
        or (self.tab=="catalog" and not self.path) then
        self:findBook()
    elseif self.tab=="notes" then
        self:findBook("notes")
    elseif self.tab=="catalog" or self.tab=="shelf" then
        local title=self.groups and ("Search "..self.path) or "Filter books"
        self:input(title,"catalog_filter",self.query,"Search",function(q) self:setQuery(q) end,
            {"Search all books and notes",function(q) return self:startSearch(q) end})
    elseif self.tab=="collections" or self.tab=="pick" then
        self:input("Search collections","collection_search",self.query,"Search",function(q) self:setQuery(q) end)
    elseif self.tab=="settings" or self.tab=="tools" then
        self.plugin:native("MenuSearch")
    else
        if not self.filtered then self:go("history",nil,false,true) end
        local title=self.tab=="history" and "Search reading history" or self.tab=="collection" and "Search collection" or "Search this folder"
        local alternative
        if self.tab=="library" then
            alternative={"Find file names in subfolders",function(q)
                return self:startSearch(q,{path=self.path,title=self:folderLabel()},"files")
            end}
        end
        self:input(title,"search",self.query,"Search",function(q) self:setQuery(q) end,alternative)
    end
    return true
end

function Shell:options(title,key,values)
    local choices={}
    for _,v in ipairs(values) do
        local current=(key=="display" and self.plugin:pref("display","auto")
            or key=="accent" and self.plugin:pref("accent","teal") or key=="sort" and self:currentSort() or self[key])==v[1]
        choices[#choices+1]={(current and "✓  " or "")..v[2],function()
            if key=="sort" and self.group and self.group.kind=="series" then
                self.seriesSort=v[1]
            else
                self[key]=v[1]
                if key~="filter" then self.plugin:save(key,v[1]) end
            end
            if key=="sort" or key=="filter" then self.index=1 self:filterItems() end
            self:refresh(key=="display" or key=="accent")
        end}
    end
    self:choose(title,choices)
end

function Shell:bookAction(book,hold)
    if book.is_dir then
        if not self.selecting then self:go("library",book.path,false,true)
        else self:notify("Finish selecting books first.") end
    elseif self.selecting or hold then
        self.selecting=true
        if self.selected[book.path] then self.selected[book.path]=nil self.count=self.count-1
        else self.selected[book.path]=book self.count=self.count+1 end
        self:refresh()
    else
        if book.current then self.plugin:exitShell() return end
        if (self.tab=="results" or self.tab=="details" or self.tab=="shelf" or self.tab=="catalog") and book.folder and self.books:canBrowse(book.folder) then
            self.plugin:save("folder",book.folder)
        end
        self.plugin:exitShell()
        local ok,err=self.books:open(book)
        if not ok then
            self.plugin:showHome()
            local home=self.plugin.shell
            if home then home:choose(err or "Book unavailable",{{"Find book",function() home:findBook() end}}) end
        end
    end
end

function Shell:newCollection()
    self:input("Collection name","collection_draft","","Create",function(name)
        local ok,err=self.books:createCollection(name)
        if not ok then self:notify(err) return false end
        if self.tab=="pick" then self:changeCollection(name,true)
        else self.query="" self.index=1 self:load() self:refresh() end
    end)
end

function Shell:changeCollection(name,add)
    local books={}
    for _,b in pairs(self.selected) do books[#books+1]=b end
    local undo,err=self.books:changeCollection(name,books,add)
    if not undo then self:notify(err) return end
    self.undo=undo
    self.undoLabel=add and "Added to collection" or "Removed from collection"
    if self.tab=="pick" then self.query="" self:back() else self:load() self:refresh() end
    self:clearSelection()
end

function Shell:annotations(book,query)
    if not query and self.ui.document and self.ui.document.file==book.path then
        return self.plugin:native("ShowBookmark")
    end
    local ok, browser=pcall(require,"ui/widget/bookmarkbrowser")
    if not ok then self:notify("Update KOReader to browse annotations.") return end
    self.plugin:exitShell()
    local filter=query and {search_string=query, search_case_sensitive=false}
    local shown=pcall(function() browser:new{ui=self.ui}:show({[book.path]=true},filter) end)
    if not shown then self:notify("Couldn’t open this book’s annotations.") end
end

function Shell:undoChange()
    local ok,err=self.undo()
    if not ok then self:notify(err) return end
    self.undo=nil
    self:load()
    self:refresh()
end

function Shell:page(step)
    local nextIndex=self.index+step*self.perPage
    if nextIndex>=1 and nextIndex<=(self.total or 0) then
        self.index,self.focusKey=nextIndex,nil
        self:refresh()
    end
    return true
end

function Shell:target(x,y,w,h,label,run,hold,key)
    local p=self.p
    local a,b=p:px(x),p:px(y)
    self.targets[#self.targets+1]={x=a,y=b,w=p:px(x+w)-a,h=p:px(y+h)-b,
        label=label,run=run,hold=hold,key=key or label}
end

function Shell:paintTo(bb,x,y)
    if self.closed then return end
    local w,h=Screen:getWidth(),Screen:getHeight()
    if w~=self.dimen.w or h~=self.dimen.h then self:dimensions(w,h) end
    self.targets={}
    local p=Paint.new(self.plugin,bb,w,h)
    self.p=p
    local ok,err=pcall(Views.paint,self,p)
    if not ok then
        logger.err("Folio layout:",err)
        self.targets={}
        p:rect(0,0,p.w,p.h,p.bg)
        p:text("Folio couldn’t open this view.",12,p.h/2-54,p.w-24,50,18,"bold",nil,"center")
        p:text("Return to KOReader",12,p.h/2,p.w-24,50,18,"bold",nil,"center")
        self:target(0,0,p.w,p.h,"Return to KOReader",function() self.plugin:exitShell() end)
        self.paintError=err
    end
    if self.focusKey then
        local i=self:focusIndex()
        local t=self.targets[i]
        if t then bb:paintBorder(t.x,t.y,t.w,t.h,p:px(3),p.fg:getColor8(),p:px(7)) end
    end
    self.p=nil
end

function Shell:invoke(ges,hold)
    local pos=ges.pos
    for _,t in ipairs(self.targets) do
        if pos.x>=t.x and pos.x<t.x+t.w and pos.y>=t.y and pos.y<t.y+t.h then
            self.focusKey=nil
            if hold then
                if t.hold then t.hold() end
            else t.run() end
            break
        end
    end
    return true
end
function Shell:onFolioTap(_,ges) return self:invoke(ges,false) end
function Shell:onFolioHold(_,ges) return self:invoke(ges,true) end
function Shell:onFolioSwipe(_,ges)
    if ges.direction=="west" or ges.direction=="north" then return self:page(1) end
    if ges.direction=="east" or ges.direction=="south" then return self:page(-1) end
    return true
end
function Shell:onFolioBack() self:back() return true end
function Shell:onFolioPageNext() return self:page(1) end
function Shell:onFolioPagePrev() return self:page(-1) end
function Shell:focusIndex()
    for i,t in ipairs(self.targets) do if t.key==self.focusKey then return i end end
    return 0
end
function Shell:move(step,dx,dy)
    local n=#self.targets
    if n==0 then return true end
    local i=self:focusIndex()
    local nextIndex=i==0 and 1 or ((i-1+step)%n+1)
    if i>0 and dx then
        local a=self.targets[i]
        local best=math.huge
        nextIndex=i
        for j,b in ipairs(self.targets) do
            local x,y=b.x+b.w/2-a.x-a.w/2,b.y+b.h/2-a.y-a.h/2
            local forward,side=x*dx+y*dy,math.abs(y*dx-x*dy)
            if forward>0 and forward+side*2<best then
                nextIndex,best=j,forward+side*2
            end
        end
    end
    self.focusKey=self.targets[nextIndex].key
    self:refresh()
    return true
end
function Shell:onFolioNext() return self:move(1) end
function Shell:onFolioPrevious() return self:move(-1) end
function Shell:onFolioLeft() return self:move(0,-1,0) end
function Shell:onFolioRight() return self:move(0,1,0) end
function Shell:onFolioUp() return self:move(0,0,-1) end
function Shell:onFolioDown() return self:move(0,0,1) end
function Shell:onFolioPress()
    local target=self.targets[self:focusIndex()]
    if target then target.run() else self:move(1) end
    return true
end

return Shell
