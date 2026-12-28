-- Integration checks exercise KOReader's normal key and gesture dispatch.
return function(plugin, screen, paint)
    local Key = require("device/key")
    local Geom = require("ui/geometry")
    local Event = require("ui/event")
    local manager = require("ui/uimanager")
    local shell = plugin.shell
    local function key(name, modifiers)
        local event = Event:new("KeyPress", Key:new(name, modifiers or {}))
        assert(shell:handleEvent(event), "Unhandled key " .. name)
    end
    local function target(name)
        for _, t in ipairs(shell.targets) do
            if t.label == name or t.key == name then return t end
        end
        error("Target missing on " .. shell.tab .. " / " .. name)
    end
    local function tap(name, kind)
        local t = target(name)
        local pos = Geom:new{ x = math.floor(t.x + t.w/2), y = math.floor(t.y + t.h/2), w = 1, h = 1 }
        local gesture = { ges = kind or "tap", pos = pos }
        assert(shell:handleEvent(Event:new("Gesture", gesture)), "Unmatched gesture " .. name)
    end
    local function rotate(mode)
        screen:setRotationMode(mode)
        plugin:onSetDimensions(screen:getSize())
        paint()
        assert(shell.dimen.w == screen:getWidth() and shell.dimen.h == screen:getHeight())
    end
    local function reach(name)
        for _=1,10 do
            for _,t in ipairs(shell.targets) do
                if t.key==name or t.label==name then return tap(name) end
            end
            tap("Next")
            paint()
        end
        error("Unreachable "..name)
    end

    shell:go("home")
    paint()
    for i = 1, #shell.targets do
        key("Tab")
        assert(shell:focusIndex() == i, "Keyboard could not reach " .. shell.targets[i].label)
    end
    key("Tab")
    assert(shell:focusIndex() == 1)
    key("Tab", { Shift = true })
    assert(shell:focusIndex() == #shell.targets)
    local current=shell.current.path
    tap("Details · "..current)
    paint()
    assert(shell.tab=="details" and shell.detail.path==current and shell.detail.favorite)
    local info=plugin.ui.bookinfo
    local previous,shown=info.show
    info.show=function(_,path) shown=path end
    reach("Book information")
    info.show=previous
    assert(shown==current)
    local original=shell.detail
    shell:handleEvent(Event:new("BookMetadataChanged"))
    assert(shell.detail~=original and shell.detail.path==current)
    paint()
    tap("Remove from Favorites")
    paint("details-undo")
    assert(not shell.detail.favorite)
    tap("Undo")
    paint()
    assert(shell.detail.favorite)
    for _,mode in ipairs({1,3,0}) do rotate(mode) assert(shell.detail.path==current) end
    reach("Add to collection")
    paint()
    tap("Classics")
    paint()
    assert(shell.tab=="details" and not shell.selecting and shell.detail.memberships:find("Classics"))
    tap("Undo")
    paint()
    assert(not shell.detail.memberships:find("Classics"))
    reach("Open folder")
    paint()
    assert(shell.tab=="library" and shell.focusKey==current and shell:focusIndex()>0)
    key("Back")
    paint()
    assert(shell.tab=="details" and shell.detail.path==current)
    key("Back")
    paint()
    assert(shell.tab=="home")
    tap("Library")
    assert(shell.tab == "library")
    paint()
    local initial = #shell.filtered
    assert(initial > 2)
    assert(shell.focusKey==shell.books:resume().path and shell:focusIndex()>0)
    local initialIndex=shell.index
    if shell.perPage < initial then
        key("PageDown")
        paint()
        assert(shell.index > initialIndex)
        key("PageUp")
        paint()
        assert(shell.index == initialIndex)
    end

    key("F", { Ctrl = true })
    local input = assert(manager.stack[2])
    input:addTextToInput("Woolf")
    paint("search")
    assert(plugin:pref("search") == "Woolf", "Search draft did not autosave")
    for _,mode in ipairs({1,3,0}) do
        rotate(mode)
        assert(input:getInputText()=="Woolf" and manager:getTopmostVisibleWidget()==input)
    end
    input.buttons[1][1].callback()
    key("F", { Ctrl = true })
    input = assert(manager.stack[2])
    assert(input:getInputText() == "Woolf", "Missing restored search draft")
    input.buttons[1][2].callback()
    paint("result")
    assert(shell.query == "Woolf" and #shell.filtered == 1)
    assert(plugin:pref("search") == "")
    local path = shell.filtered[1].path
    tap("Details · "..path)
    paint("grid-details")
    assert(shell.detail.path==path)
    key("Back")
    paint()
    assert(shell.query=="Woolf" and #shell.filtered==1)
    tap(path, "hold")
    paint("selection")
    assert(shell.count == 1 and shell.selected[path])
    key("Tab")
    local focus = shell.focusKey
    for _, mode in ipairs({ 1, 3, 0 }) do
        rotate(mode)
        assert(shell.focusKey == focus and shell.query == "Woolf" and shell.selected[path])
    end
    key("Back")
    assert(not shell.selecting)
    key("Back")
    assert(shell.query == "" and #shell.filtered == initial)

    -- Add a book to a second collection, then undo the membership change.
    shell:setQuery("Woolf")
    paint()
    tap(path, "hold")
    paint()
    tap("Add to")
    paint("pick")
    local classics = require("readcollection").coll.Classics
    assert(not classics[path])
    tap("Classics")
    paint("undo")
    assert(shell.tab == "library" and shell.query == "Woolf" and classics[path] and shell.undo and not shell.selecting)
    tap("Undo")
    assert(not classics[path] and not shell.undo)
    shell:go("collection", "Classics")
    paint("collection")
    assert(#shell.filtered > 0)

    local home = shell.books:homeDir()
    shell:go("library", home)
    shell:pin(home)
    assert(shell:isPinned(home))
    shell:go("places")
    paint("pinned")
    shell:pin(home)
    assert(not shell:isPinned(home))
    shell:go("library", home .. "/Travel", false, true)
    paint("empty-folder")
    assert(#shell.filtered == 0)
    shell:up()
    assert(shell.path == home)
    shell:go("library", "/storage/removed-card")
    paint("unavailable")
    assert(shell.err)

    -- Exercise actual UI routes through Places, the file browser, menu and dialogs.
    local card="/storage/49B2-FA37"
    tap("Places")
    paint()
    reach("Edit · "..card)
    manager:getTopmostVisibleWidget().buttons[1][1].callback()
    local naming=manager:getTopmostVisibleWidget()
    naming:addTextToInput("Travel card")
    naming.buttons[1][1].callback()
    paint()
    reach("Edit · "..card)
    manager:getTopmostVisibleWidget().buttons[1][1].callback()
    naming=manager:getTopmostVisibleWidget()
    assert(naming:getInputText()=="Travel card")
    naming.buttons[1][2].callback()
    assert(plugin:pref("place_names")[card]=="Travel card")
    paint("named-place")
    reach("Edit · "..card)
    manager:getTopmostVisibleWidget().buttons[2][1].callback()
    paint("pinned-drive")
    assert(shell.items[1].pinned and shell.items[1].title=="Travel card")
    tap("Travel card")
    paint()
    assert(shell.path==card and shell:folderLabel()=="Travel card")
    tap("Places")
    paint()
    tap("Edit · "..card)
    manager:getTopmostVisibleWidget().buttons[2][1].callback()
    paint()
    assert(not shell:isPinned(card))
    reach("Edit · "..card)
    manager:getTopmostVisibleWidget().buttons[3][1].callback()
    paint()
    assert(not plugin:pref("place_names")[card])
    reach(card)
    paint("external")
    assert(shell.path==card and shell.root==card)
    tap("Magazines")
    paint()
    assert(shell.path==card.."/Magazines")
    tap("Pin folder")
    paint()
    tap("Up")
    paint()
    assert(shell.path==card)
    tap("Menu")
    paint()
    reach("Browse storage")
    paint()
    reach("Internal storage")
    paint()
    assert(shell.root=="/storage/emulated/0")
    tap("Books")
    paint()
    assert(shell.path==home)
    tap("Folder path")
    local dialog=manager:getTopmostVisibleWidget()
    assert(dialog~=shell)
    dialog.buttons[1][1].callback()
    paint()
    assert(shell.path=="/storage/emulated/0")
    key("Back")
    paint()
    assert(shell.path==home)
    tap("Filter")
    paint("filter-options")
    dialog=manager:getTopmostVisibleWidget()
    assert(dialog~=shell)
    dialog.buttons[4][1].callback()
    paint("filtered")
    assert(shell.filter=="finished" and #shell.filtered==1)
    tap("List view")
    paint("list")
    assert(shell.list)
    tap("Details · "..shell.filtered[1].path)
    paint("list-details")
    assert(shell.detail.status=="finished")
    key("Back")
    paint()
    assert(shell.filter=="finished" and shell.list)
    tap("Settings")
    paint()
    tap("Display")
    paint("display")
    for _,mode in ipairs({1,3,0}) do rotate(mode) end
    dialog=manager:getTopmostVisibleWidget()
    assert(dialog~=shell)
    dialog.buttons[3][1].callback()
    assert(plugin:pref("display")=="mono")
    plugin:save("display",arg[3] or "color")
    paint()
    if arg[3]~="mono" then
        tap("Accent color")
        manager:getTopmostVisibleWidget().buttons[2][1].callback()
        assert(plugin:pref("accent")=="ocean")
        paint("ocean")
        plugin:save("accent","clay")
        paint("clay")
        plugin:save("accent","teal")
    end
    tap("Library")
    paint()
    assert(shell.path==home and shell.filter=="finished")

    -- Execute the real scheduled search callback under a controlled event loop.
    local schedule,unschedule=manager.scheduleIn,manager.unschedule
    local queue={}
    function manager:scheduleIn(_,fn)
        if fn==shell.searchTick then queue[fn]=true end
    end
    function manager:unschedule(fn) queue[fn]=nil end
    local function finish()
        for _=1,30 do
            local run=next(queue)
            if not run then break end
            queue[run]=nil
            run()
        end
        assert(not next(queue) and shell.search.done and not shell.searchTick)
    end
    shell:go("home")
    paint()
    tap("Search")
    input=manager:getTopmostVisibleWidget()
    input:addTextToInput("Waves")
    paint("find")
    input.buttons[1][2].callback()
    assert(shell.tab=="results" and shell.searchTick)
    paint("scanning")
    local old=shell.searchTick
    tap("Stop")
    old()
    assert(shell.search.reason=="stopped" and not next(queue))
    paint()
    tap("Retry")
    finish()
    assert(#shell.search.matches==2)
    paint("results")
    local removable=card.."/Magazines/The Waves.pdf"
    reach("Folder · "..removable)
    paint("found-folder")
    assert(shell.path==card.."/Magazines" and shell.focusKey==removable)
    tap("Details · "..removable)
    paint("pdf-details")
    assert(shell.detail.format=="PDF" and shell.detail.status=="unread")
    key("Back")
    paint()
    for _,mode in ipairs({1,3,0}) do rotate(mode) assert(shell.focusKey==removable) end
    key("Back")
    paint()
    assert(shell.tab=="results" and #shell.search.matches==2)
    tap("Where to search")
    dialog=manager:getTopmostVisibleWidget()
    dialog.buttons[2][1].callback()
    finish()
    assert(#shell.search.matches==1 and shell.search.matches[1].path==path)
    paint("internal-results")
    shell:go("library",card)
    paint()
    tap("Search")
    input=manager:getTopmostVisibleWidget()
    input:addTextToInput("waves")
    input.buttons[2][1].callback()
    finish()
    assert(#shell.search.matches==1 and shell.search.matches[1].path==removable)
    shell:startSearch("never-a-match")
    finish()
    paint("no-results")
    assert(#shell.search.matches==0)
    shell:startSearch("Waves")
    shell:handleEvent(Event:new("Suspend"))
    shell:handleEvent(Event:new("Resume"))
    assert(shell.search.reason=="stopped" and not next(queue))
    shell:startSearch("epub")
    local abandoned=shell.search
    key("Back")
    assert(abandoned.reason=="stopped" and not next(queue) and not shell.searchTick)
    manager.scheduleIn,manager.unschedule=schedule,unschedule

    shell:go("home")
    paint()
    tap("Resume")
    assert(not plugin.shell and plugin.ui.opened[1] == "The Quiet Sea")
    plugin:openSettings()
    assert(plugin.shell.tab == "settings")
    plugin.shell:onFolioSearch()
    assert(not plugin.shell and plugin.ui.event.handler == "onMenuSearch")

    -- Verify which book is handed to the native browser, and that opening
    -- details from a live document never reopens the book on Return.
    local widget="ui/widget/bookmarkbrowser"
    local previousBrowser,selected=package.loaded[widget]
    package.loaded[widget]={new=function(_,opts)
        assert(opts.ui==plugin.ui)
        return {show=function(_,paths) selected=paths end}
    end}
    plugin:showHome()
    local panel=plugin.shell
    panel:showDetails(panel.current)
    panel:annotations(panel.detail)
    package.loaded[widget]=previousBrowser
    assert(not plugin.shell and selected[current] and not next(selected,current))
    plugin.ui.opened=nil
    plugin.ui.document={file=current,getPageCount=function() return 220 end}
    plugin.ui.getCurrentPage=function() return 85 end
    plugin:openBookDetails()
    panel=plugin.shell
    assert(panel.detail.current and panel.detail.page==85 and panel.detail.pages==220)
    panel:bookAction(panel.detail)
    assert(not plugin.shell and not plugin.ui.opened)
    plugin:openBookDetails()
    panel=plugin.shell
    panel:annotations(panel.detail)
    assert(not plugin.shell and plugin.ui.event.handler=="onShowBookmark")
    plugin.ui.document,plugin.ui.getCurrentPage=nil,nil
end
