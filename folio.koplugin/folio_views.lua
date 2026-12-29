-- SPDX-License-Identifier: AGPL-3.0-only
local Views = {}
local min, max, floor, ceil = math.min, math.max, math.floor, math.ceil
local tabs = {
    {"home","Home","home"}, {"library","Library","book.opened"},
    {"collections","Collections","column.three"}, {"notes","Notes","edit"},
    {"settings","Settings","appbar.settings"},
}
local heading = {catalog="All books",home="Home",library="Library",places="Places",history="History",collections="Collections",results="Results",
    notes="Notes",tools="Menu",settings="Settings",pick="Add to",about="About Folio",storage="Storage help",details="Book details"}
local modes = {{"auto","Automatic"},{"color","Color e-ink"},{"mono","Monochrome"},{"light","Light"},{"dark","Dark"}}
local accents = {{"teal","Teal"},{"ocean","Ocean"},{"clay","Clay"}}
local sorts = {{"recent","Recent"},{"title","Title"},{"author","Author"}}
local seriesSorts = {{"series","Volume"},sorts[1],sorts[2],sorts[3]}
local categories = {{"books","Books"},{"authors","Authors"},{"series","Series"},{"genres","Genres"}}
local filters = {{"all","All books"},{"reading","Reading"},{"unread","Unread"},{"finished","Finished"},{"onhold","On hold"}}
local function label(values,key)
    for _,v in ipairs(values) do if v[1]==key then return v[2] end end
    return values[1][2]
end

local function button(s,x,y,w,h,title,fn,primary,icon,key)
    local p=s.p
    local fill=primary and p.accent or p.surface
    p:panel(x+2,y+2,w-4,h-4,fill,(h-4)/2,primary and p.accent or p.rim,false)
    local fs=max(p.phone and 14 or 16,min(p.phone and 15 or 20,(w-16)/max(3,#title*.55)))
    if icon and title=="" then
        p:icon(icon,x+w/2,y+h/2,min(30,h*.55))
    else
        local withIcon=icon and w>150
        if withIcon then p:icon(icon,x+30,y+h/2,26,primary~=p.dark) end
        p:text(title,x+(withIcon and 48 or 7),y,w-(withIcon and 60 or 14),h,fs,"bold",
            primary and p.contrast or p.fg,"center")
    end
    s:target(x,y,w,h,key or title,fn)
end

local function navigation(s,p)
    local tab=s.tab
    if tab=="results" and s.search and s.search.mode=="notes" then tab="notes" end
    if tab=="details" then tab=s.stack[#s.stack] and s.stack[#s.stack].tab or "library" end
    if tab=="history" or tab=="places" or tab=="storage" or tab=="results" or tab=="catalog" or tab=="shelf" then tab="library" end
    if tab=="collection" or tab=="pick" then tab="collections" end
    if tab=="about" then tab="settings" end
    local phone,wide=p.phone,p.wide
    local gap=phone and (p.h<380 and 4 or 8) or 12
    local rw=phone and p.w-gap*2 or wide and min(232,p.w*.172) or max(103,p.w*.128)
    local rh=phone and (p.h<380 and 52 or p.h<500 and 56 or 70) or p.h-gap*2
    local rx,ry=gap,phone and p.h-gap-rh or gap
    p:glass(rx,ry,rw,rh,phone and 26 or 30)
    local top=min(148,max(92,p.h*.14))
    if not phone then
        if wide then
            p:icon("book.opened",rx+rw*.26,ry+top*.49,42)
            p:text("Folio",rx+rw*.42,ry,rw*.55,top,min(35,rw*.19),"serif")
        else
            p:icon("book.opened",rx+rw/2,ry+top*.32,48)
            p:text("Folio",rx+5,ry+top*.46,rw-10,top*.38,30,"serif",nil,"center")
        end
    end
    local step=phone and rw/5 or min(wide and 75 or 122,(rh-top-8)/5)
    for i,item in ipairs(tabs) do
        local id,title,icon=unpack(item)
        local extra=phone and min(16,step*.18) or 0
        local x=phone and rx+(i-1)*(step-extra/4)+(i>3 and extra*1.25 or 0) or rx+6
        local y=phone and ry+4 or i==5 and ry+rh-step-4 or ry+top+(i-1)*step
        local w=phone and (i==3 and step+extra or step-extra/4) or rw-12
        local h=phone and rh-8 or step
        if id==tab then
            local margin=phone and 2 or 5
            p:panel(x+margin,y+margin,w-2*margin,h-2*margin,p.tint,min(22,h*.25),p.accent)
        end
        if wide then
            p:icon(icon,x+29,y+h/2,min(34,w*.2))
            p:text(title,x+56,y,w-61,h,min(21,(w-63)/5.9),"bold")
        else
            local size=phone and min(25,h*.46) or min(37,h*.38)
            p:icon(icon,x+w/2,y+h*.35,size)
            local fs=phone and min(13,(step+extra-4)/6.1) or min(18,(w-2)/5.9)
            p:text(title,x+1,y+h*.55,w-2,h*.32,fs,"bold",nil,"center")
        end
        s:target(x,y,w,h,title,function() s:go(id) end)
    end
    s.x=phone and 12 or rx+rw+gap*1.4
    s.w=p.w-s.x-(phone and 12 or 18)
    s.bottom=phone and ry-gap or p.h-16
end

local function header(s,p)
    local x,w=s.x,s.w
    local h=p.phone and 64 or min(100,p.h*.112)
    if p.h<500 then h=52 end
    local side=p.phone and 48 or min(62,h-4)
    local y=(h-side)/2
    local right=x+w
    local function action(icon,name,fn)
        right=right-side
        button(s,right,y,side,side,"",fn,false,icon,name)
        right=right-6
    end
    if s.tab=="tools" then
        action("close","Close menu",function() s:back() end)
    else
        action("appbar.menu","Menu",function() s:go("tools",nil,false,true) end)
    end
    if s.tab=="home" or s.tab=="collections" or s.tab=="pick" or s.tab=="results" or s.filtered or s.groups or s.tab=="notes" then
        action("appbar.search","Search",function() s:onFolioSearch() end)
    elseif s.tab=="places" then
        action("info","Storage help",function() s:go("storage",nil,false,true) end)
    end
    if s.undo and s.bottom-h-3<=300 then
        right=right-82
        button(s,right,y,82,side,"Undo",function() s:undoChange() end,true)
    end
    if s.tab~="home" and s.tab~="tools" and (#s.stack>0 or s.tab=="history" or s.tab=="collection" or s.tab=="details") then
        button(s,x,y,side,side,"",function() s:back() end,false,"chevron.left","Back")
        x=x+side+6
    end
    local title=heading[s.tab] or (s.group and s.group.title) or s.collectionTitle or "Folio"
    if s.tab=="results" and s.search and s.search.mode=="notes" then title="Notes" end
    local size=p.phone and 29 or min(50,h*.54)
    if s.group then size=min(size,max(p.phone and 18 or 26,(right-x-5)/max(1,#title*.59))) end
    p:text(title,x+4,0,right-x-5,h,size,"serif")
    return h+(p.h<380 and 0 or 3)
end

local function pages(s,p,total,top,capacity,anchor)
    local h=p.phone and (p.h<380 and 44 or 48) or 56
    local count=capacity(s.bottom-top)
    local paginate=total>count
    local y=s.bottom-(paginate and h or 0)
    if paginate then count=capacity(y-top-4) end
    count=max(1,count)
    s.perPage,s.total=count,total
    s.index=1+floor((max(1,min(total,anchor or s.index))-1)/count)*count
    if paginate then
        local x,w=s.x,s.w
        local bw=min(w*.27,140)
        if s.index>1 then button(s,x,y,bw,h,"Previous",function() s:page(-1) end) end
        if s.index+count<=total then button(s,x+w-bw,y,bw,h,"Next",function() s:page(1) end) end
        p:text((1+floor((s.index-1)/count)).." / "..ceil(total/count),x+bw,y,w-bw*2,h,p.phone and 16 or 20,"bold",nil,"center")
    end
    return y-top-(paginate and 4 or 0)
end

local function infoButton(s,p,book,x,y)
    p:icon("info",x+24,y+24,p.phone and 22 or 26)
    s:target(x,y,48,48,"Details for "..book.title,function() s:showDetails(book) end,nil,"Details · "..book.path)
end

local function copyLabel(s,b,compact)
    if not b.duplicate or not s.catalog then return end
    local format=(b.filename:match("%.([^%.]+)$") or ""):upper()
    return format.."  ·  "..s.catalog:location(b.folder,compact)
end

local function bookTile(s,p,b,x,y,w,h,home)
    local active=s.selected[b.path]
    local details=not home and not b.is_dir and not s.selecting and h>=96
    local fs=p.phone and 15 or min(21,w*.108)
    local footer=home and max(24,fs*1.56) or 48
    local gap=min(w*.06,12)
    local iw,ih=w-gap*2,h-footer-2*gap
    if active then p:panel(x+1,y+1,w-2,h-2,p.tint,16,p.accent) end
    local art
    if b.is_dir then
        p:panel(x+gap,y+gap,iw,ih,p.rail,14,p.line)
        p:icon("appbar.filebrowser",x+w/2,y+gap+ih*.49,min(iw,ih)*.5)
    elseif ih>=44 then art=p:cover(s.books,b,x+gap,y+gap,iw,ih) end
    local caption=home and art and b.author and b.author~="" and b.author or b.title
    if home and art and caption==b.author and #caption*fs*.54>iw then
        -- Keep surnames visible on small covers without cutting into UTF-8.
        local given,surname=caption:match("^([A-Za-z])[%a. ]+ ([%a'-]+)$")
        if given then caption=given..". "..surname end
    end
    if details then
        local source=copyLabel(s,b,true)
        p:text(caption,x+gap,y+h-footer,w-gap-34,source and 26 or footer,fs,"bold")
        if source then p:text(source,x+gap,y+h-22,w-gap-34,22,p.phone and 12 or 15,"regular",p.dim) end
        p:icon("info",x+w-18,y+h-24,p.phone and 19 or 23)
    else
        p:text(caption,x+gap,y+h-footer-(home and gap*.5 or 0),iw,footer,fs,"bold",nil,"center")
    end
    if s.selecting and not b.is_dir then
        local d=min(36,w*.23)
        p:panel(x+w-gap-d,y+gap,d,d,active and p.accent or p.surface,d/2,p.accent)
        if active then p:icon("check",x+w-gap-d/2,y+gap+d/2,d*.76,not p.dark) end
    end
    local function hold() if home then s:showDetails(b) else s:bookAction(b,true) end end
    s:target(x,y,w,details and h-footer or h,b.title,function() s:bookAction(b) end,hold,b.path)
    if details then
        s:target(x,y+h-footer,w,footer,"Details for "..b.title,function() s:showDetails(b) end,hold,"Details · "..b.path)
    end
end

local places
local function home(s,p,y)
    local x,w,b=s.x,s.w,s.current
    local room=s.bottom-y
    local compact=p.phone or room<580
    local h=min(compact and 224 or p.wide and 350 or 330,room*(p.wide and .445 or compact and .36 or .3))
    h=max(min(room,compact and 160 or 210),h)
    if room<340 then h=room end
    local pad=compact and 12 or min(25,w*.03)
    p:panel(x,y,w,h,p.surface,compact and 22 or 30,p.ink and p.fg or p.rim,true)
    local cw=compact and min(w*.30,(h-2*pad)*.68) or min(w*.247,(h-2*pad)*.69)
    local tx=x+(b and cw+pad*2 or pad*1.7)
    local art=not p.mono and not p.dark and not compact and s.plugin:pref("art",true)
    local aw=art and min(h*1.26,(x+w-tx)*.52) or 0
    if x+w-tx-aw<234 then aw=0 end
    local tw=x+w-tx-aw-pad*.65
    if aw>0 then
        local ah=aw*.75
        pcall(p.coast,p,x+w-aw-pad*.6,y+(h-ah)/2,aw,ah)
    end
    if b then
        p:cover(s.books,b,x+pad,y+pad,cw,h-pad*2)
        local size=min(compact and 22 or 35,h*.116,tw*.124)
        if h>=205 then p:text("Continue reading",tx,y+h*.065,tw,h*.12,compact and 14 or 19,"bold",p.dim) end
        local titleY=h>=205 and .18 or .035
        p:title(b.title,tx,y+h*titleY,tw,h*.29,size)
        p:text(b.author,tx,y+h*(titleY+.29),tw,h*.125,compact and 14 or 21,"regular",p.dim)
        local bh=min(60,max(48,h*.21))
        local by=y+h-bh-pad*.78
        if type(b.progress)=="number" and h>=180 then
            local progress=max(0,min(1,b.progress))
            local pw=min(tw-58,compact and 140 or 190)
            local py=by-(h>=220 and 24 or 15)
            p:panel(tx,py-5,pw,10,p.surface,5,p.fg)
            p:rect(tx,py-5,pw*progress,10,p.fg,5)
            p:text(floor(progress*100+.5).."%",tx+pw+8,py-15,tw-pw-8,30,compact and 14 or 18,"bold")
        end
        local bw=min(tw-50,compact and 152 or 192)
        local function resume() s:bookAction(b) end
        button(s,tx-2,by,bw,bh,"Resume",resume,true,"book.opened")
        infoButton(s,p,b,tx+bw+2,by+(bh-48)/2)
        s:target(x+pad,y+pad,cw,h-2*pad,b.title,resume,nil,b.path)
    else
        p:title("Find your first book",tx,y+h*.12,tw,h*.34,min(compact and 25 or 36,h*.15))
        button(s,tx-2,y+h*.56,min(tw,230),min(60,max(48,h*.25)),"All books",function() s:go("catalog",nil,false,true) end,true)
    end
    y=y+h+6
    if s.bottom-y<145 then return end
    if #s.recent==0 then
        if b then button(s,x,y+6,min(w,245),54,"Browse storage",function() s:go("places") end)
        elseif s.bottom-y>=205 then
            p:text("Places",x+5,y,w-10,60,compact and 23 or 34,"serif")
            places(s,p,y+60)
        end
        return
    end
    local line=compact and 50 or 72
    local bw=compact and 90 or 136
    p:text("Recent books",x+5,y,w-bw-5,line,compact and 23 or 35,"serif")
    p:text("See all",x+w-bw,y,bw-29,line,compact and 15 or 20,"bold",nil,"right")
    p:icon("chevron.right",x+w-12,y+line/2,compact and 21 or 25)
    s:target(x+w-bw,y,bw,line,"See all",function() s:go("history",nil,false,true) end)
    y=y+line
    local cols=compact and max(2,floor(w/160)) or p.wide and 5 or 3
    local rows=(not p.wide and s.bottom-y>=min(w/cols*(compact and 1.95 or 2.28),470)) and 2 or 1
    local row=min((s.bottom-y)/rows,w/cols*1.55+34)
    local width=w/cols
    for i=1,min(#s.recent,cols*rows) do
        bookTile(s,p,s.recent[i],x+((i-1)%cols)*width,y+floor((i-1)/cols)*row,width,row,true)
    end
end

local function itemRow(s,p,x,y,w,h,item)
    local center=y+h/2
    if item.info then
        infoButton(s,p,item.book,x+w-52,center-24)
        w=w-52
    end
    if item.extra then
        local bw=p.phone and 75 or 123
        button(s,x+w-bw-8,center-24,bw,48,item.extra[1],item.extra[2],false,nil,item.extra[1].." · "..item.key)
        w=w-bw-10
    end
    local iw=p.phone and 46 or 68
    local right=item.value and min(w*.36,max(40,#item.value*(p.phone and 9 or 13)+12)) or 0
    local gutter=(item.extra or item.info) and 5 or item.action and (p.phone and 28 or 42) or 12
    local fs=p.phone and 16 or 22
    if item.selected then p:rect(x+2,y+2,w-4,h-4,p.tint,14) end
    if item.book and not item.book.is_dir then
        s.p:cover(s.books,item.book,x+7,y+6,iw-14,h-12)
    else p:icon(item.icon or "book.opened",x+iw/2,center,p.phone and 25 or 32) end
    local left=x+iw+4
    local width=w-iw-gutter-right-4
    if item.sub and item.sub~="" then
        p:text(item.title,left,y+h*.09,width,h*.45,fs,"bold")
        p:text(item.sub,left,y+h*.51,width,h*.39,p.phone and 13 or 17,"regular",p.dim)
    else p:text(item.title,left,y,width,h,fs,"bold") end
    if item.value then p:text(item.value,x+w-gutter-right,y,right-4,h,p.phone and 14 or 19,"regular",p.dim,"right") end
    if item.action then
        if not item.extra and not item.info then p:icon(item.selected and "check" or "chevron.right",x+w-gutter/2,center,p.phone and 20 or 26) end
        s:target(x,y,w,h,item.title,item.action,item.hold,item.key)
    end
end

local function rows(s,p,y,items,rh,makeRow)
    local x,w=s.x,s.w
    rh=rh or (p.phone and 72 or 88)
    if p.h<500 then rh=min(rh,58) end
    local anchor
    if s.focusKey then
        for i,it in ipairs(items) do if (it.key or it.path or it.title)==s.focusKey then anchor=i break end end
    end
    local available=pages(s,p,#items,y,function(space) return floor(space/rh) end,anchor)
    rh=min(available,rh)
    local count=min(s.perPage,#items-s.index+1)
    if count<=0 then return end
    -- Keep related tasks together while preserving fixed-size rows and paging.
    local gap=p.phone and 9 or 16
    local start=0
    for i=0,count-1 do
        local item=items[s.index+i]
        if makeRow then item=makeRow(item) end
        if i==start then
            local last=i
            while last<count-1 and not items[s.index+last+1].section do last=last+1 end
            start=last+1
            p:panel(x,y,w,rh*(last-i+1)-(start<count and gap or 0),p.surface,18,p.rim,true)
        else
            p:rect(x+(p.phone and 48 or 68),y,w-(p.phone and 60 or 86),p.edge,p.line)
        end
        itemRow(s,p,x,y,w,rh-((i+1==start and start<count) and gap or 0),item)
        y=y+rh
    end
end

local function empty(s,p,y,title,action,fn)
    local room=s.bottom-y
    local base=y+min(95,max(0,(room-130)/3))
    if room>=160 then p:icon("book.opened",s.x+s.w/2,base+24,42) base=base+58 end
    p:title(title,s.x+5,base,s.w-10,54,min(p.phone and 18 or 23,s.w/17),"center")
    if action and room>=104 then
        local width=min(s.w,235)
        button(s,s.x+(s.w-width)/2,base+56,width,50,action,fn,true)
    end
end

local function details(s,p,y)
    local b=s.detail
    if not b then
        empty(s,p,y,"Book unavailable","Find a book",function() s:findBook() end)
        return
    end
    local room=s.bottom-y
    local x,w=s.x,s.w
    local beside=room<345 and w>=460
    local pane=beside and math.floor(w*.51) or w
    local compact=p.phone or pane<560 or room<500
    local gap=compact and 12 or 22
    local h=beside and room or min(room-115,compact and 245 or 390,max(170,room*.4))
    local pad=compact and 12 or 24
    local cw=min(pane*.31,(h-pad*2)*.70)
    local tx=x+cw+2*pad
    local tw=pane-cw-3*pad
    local size=min(compact and 23 or 38,tw*.125,h*.105)
    p:panel(x,y,pane,h,p.surface,compact and 21 or 28,p.rim,true)
    p:cover(s.books,b,x+pad,y+pad,cw,h-2*pad)

    local meta=b.format
    if b.pages and b.pages>0 then
        meta=meta.."  ·  "..(b.page and (b.page.." / "..b.pages) or (b.pages.." pages"))
    end
    if b.size and not compact then meta=meta.."  ·  "..b.size end
    local bh=compact and 48 or 60
    local by=y+h-pad-bh
    local space=by-y-pad
    local line=compact and 20 or 32
    local top=y+pad
    if space>=line*5.3 then
        p:text(meta,tx,top,tw,line,compact and 13 or 17,"bold",p.dim)
        top=top+line+3
    end
    local author=b.author
    if b.series~="" then author=(author~="" and author.."  ·  " or "")..b.series end
    local progress=b.progress
    local ty=by-line-8
    local authorHeight=author~="" and line or 0
    local titleHeight=min(ty-top-authorHeight,size*2.55)
    local titleTop=top+(ty-top-authorHeight-titleHeight)/2
    p:title(b.title,tx,titleTop,tw,titleHeight,min(size,titleHeight*.40))
    p:text(author,tx,titleTop+titleHeight,tw,authorHeight,compact and 14 or 21,"regular",p.dim)
    if progress and b.status~="finished" then
        local pw=min(tw-(compact and 46 or 65),232)
        p:rect(tx,ty+line/2-4,pw,8,p.line,4)
        p:rect(tx,ty+line/2-4,pw*progress,8,p.ink and p.fg or p.accent,4)
        p:text(floor(progress*100+.5).."%",tx+pw+7,ty,tw-pw-7,line,compact and 13 or 18,"bold")
    else
        local status=({finished="Finished",unread="Unread",reading="Reading",onhold="On hold"})[b.status]
        p:text(status,tx,ty,tw,line,compact and 13 or 18,"bold",p.dim)
    end
    local bw=min(tw-(b.favoriteName and bh+5 or 0),compact and 154 or 215)
    button(s,tx-2,by,bw,bh,b.current and "Return" or b.canResume and "Resume" or "Read",
        function() s:bookAction(b) end,true,"book.opened")
    if b.favoriteName then
        button(s,tx+bw+3,by,bh,bh,"",function() s:toggleFavorite(b) end,false,
            b.favorite and "star.full" or "star.empty",b.favorite and "Remove from Favorites" or "Add to Favorites")
    end

    local actions={
        {title="Notes and highlights",icon="edit",action=function() s:annotations(b) end},
        {title="Add to collection",sub=b.memberships,icon="column.three",action=function() s:addSingleBook(b) end},
        {title="Open folder",sub=b.location,icon="appbar.filebrowser",action=function() s:showFolder(b) end},
        {title="Book information",sub=b.filename,icon="info",action=function() s:fileInformation(b) end},
    }
    if beside then
        s.x,s.w=x+pane+gap,w-pane-gap
    else
        y=y+h+gap
    end
    local rh=max(48,min(compact and 74 or 100,floor((s.bottom-y)/#actions)))
    if rh<60 then for _,item in ipairs(actions) do item.sub=nil end end
    rows(s,p,y,actions,rh)
    s.x,s.w=x,w
end

local function queryBar(s,p,y)
    if s.query=="" then return y end
    local w=s.w
    local h=48
    p:rect(s.x,y,w,h,p.rail,17)
    p:text("“"..s.query.."”",s.x+12,y,w-100,h,p.phone and 16 or 20,"bold")
    button(s,s.x+w-86,y,86,h,"Clear",function() s:setQuery("") end)
    return y+h+5
end

local function results(s,p,y)
    local job=s.search
    local x,w=s.x,s.w
    local short=p.h<500
    local h=p.phone and 48 or 56
    local scope=job.scope and (job.scope.title:match(".*  ›  (.+)$") or job.scope.title) or "All storage"
    local width=min(w*.48,p.phone and 162 or 306)
    p:rect(x,y,w,h,p.rail,18)
    p:text("“"..job.query.."”",x+12,y,w-width-22,h,p.phone and 16 or 22,"bold")
    s:target(x,y,w-width,h,"Edit search",function() s:findBook() end)
    button(s,x+w-width,y,width,h,scope,function() s:searchScope() end,false,nil,"Where to search")
    y=y+h+3
    local n=#job.matches
    local count=n==1 and "1 book" or n.." books"
    local status=job.done and count or "Searching  ·  "..count
    if job.reason=="limit" then status=count.."  ·  Refine your search"
    elseif job.reason=="stopped" then status="Stopped  ·  "..count
    elseif job.reason=="failed" then status="Search interrupted"
    elseif job.done and (job.skipped>0 or job.warning) then status=count.."  ·  Partial results" end
    local action
    if not job.done then action="Stop"
    elseif job.reason~="complete" or job.skipped>0 or job.warning then action="Retry" end
    local bw=action and (p.phone and 74 or 102) or 0
    local line=short and (action and 48 or 32) or p.phone and 50 or 62
    p:text(status,x+5,y,w-bw-12,line,p.phone and 14 or 19,"bold",p.dim)
    if action then
        button(s,x+w-bw,y+(line-48)/2,bw,48,action,function()
            if job.done then s:startSearch(job.query,job.scope,job.mode)
            else s:stopSearch() s:refresh() end
        end)
    end
    y=y+line
    if n==0 then
        if job.done then
            local message=job.skipped>0 or job.warning
            empty(s,p,y,message and "Some folders were unavailable" or "No matches",
                  message and "Browse storage" or "Try another search",function()
                      if message then s:go("places",nil,false,true) else s:findBook() end
                  end)
        end
        return
    end
    rows(s,p,y,job.matches,p.phone and 76 or 90,function(b)
        local path=job:location(b.folder,p.phone)
        local note=b.match=="note"
        local title=b.match=="file" and b.filename or b.title
        if b.hint then title=title.."  ·  "..b.hint end
        return {title=title,sub=path,key=b.path,icon=note and "edit" or "book.opened",
            action=function() s:bookAction(b) end,hold=function() s:showDetails(b) end,
            extra=note and {"Notes",function() s:annotations(b,job.query) end}
                or {"Folder",function() s:showFolder(b) end}}
    end)
end

local function toolbar(s,p,y)
    local x,w=s.x,s.w
    local h=p.phone and 48 or 56
    if s.selecting then
        local portion=w/(s.tab=="collection" and 4 or 3)
        p:text(s.count.." selected",x+4,y,portion-6,h,p.phone and 14 or 20,"bold")
        if s.count>0 then
            button(s,x+portion,y,portion,h,"Add to",function() s:go("pick",nil,false,true) end,true)
            if s.tab=="collection" then
                button(s,x+portion*2,y,portion,h,"Remove",function() s:changeCollection(s.path,false) end)
            end
        end
        button(s,x+w-portion,y,portion,h,"Done",function() s:clearSelection() s:refresh() end)
    else
        local n=p.phone and 0 or max(0,w-610)
        local part=(w-n-h-4)/3
        local order=s.group and s.group.kind=="series" and seriesSorts or sorts
        button(s,x,y,part,h,label(order,s:currentSort()),function() s:options("Sort by","sort",order) end)
        button(s,x+part,y,part,h,s.filter=="all" and "Filter" or label(filters,s.filter),function() s:options("Filter","filter",filters) end,s.filter~="all")
        button(s,x+w-h-part-4,y,part,h,"Select",function() s.selecting=true s:refresh() end)
        button(s,x+w-h,y,h,h,"",function()
            s.list=not s.list s.plugin:save("list",s.list) s:refresh()
        end,false,s.list and "column.three" or "appbar.menu",s.list and "Grid view" or "List view")
    end
    return y+h+6
end

local function bookCount(n)
    return n==1 and "1 book" or n.." books"
end

-- Keep the number of refreshes independent of the number of files. A single
-- small status line doubles as Stop, Retry or Refresh without a spinner.
local function scanLine(s,p,y,job)
    local x,w=s.x,s.w
    local count=job.mode=="folder" and (#job.matches.." items") or bookCount(#job.matches)
    local status=count
    if not job.done and job.mode=="prepare" then status="Organizing  ·  "..#job.matches.." / "..#job.source
    elseif not job.done then status="Scanning  ·  "..count
    elseif job.reason=="failed" then status="Scan interrupted"
    elseif job.reason=="limit" then status="Limit reached  ·  "..count
    elseif job.reason=="stopped" then status="Stopped  ·  "..count
    elseif job.warning or job.skipped>0 then status="Partial results  ·  "..count
    elseif job.mode=="catalog" and #job.roots>1 then status=count.."  ·  "..#job.roots.." locations" end
    local bw=p.phone and 87 or 122
    local action=not job.done and "Stop" or job.reason=="complete" and "Refresh" or "Retry"
    local places=job.mode=="catalog" and job.done and w>=520 and bw or 0
    p:text(status,x+6,y,w-bw-places-12,48,p.phone and 14 or 19,"bold",p.dim)
    if places>0 then
        button(s,x+w-bw-places,y,places,48,"Places",function() s:go("places",nil,false,true) end)
    end
    button(s,x+w-bw,y,bw,48,action,function()
        if not job.done then s:stopSearch(true) s:refresh()
        elseif job.mode=="prepare" then s:filterItems() s:refresh()
        elseif job.mode=="catalog" then s:refreshCatalog()
        else s:load() s:refresh() end
    end)
    return y+52
end

local function catalogBar(s,p,y)
    local x,w=s.x,s.w
    local h=p.phone and 48 or 58
    if s.selecting then return y end
    if not s.catalog.done then return scanLine(s,p,y,s.catalog) end
    if s.query~="" and s.bottom-y<240 then return y end
    local part=w/#categories
    p:panel(x,y,w,h,p.rail,h/2,p.rim)
    for i,category in ipairs(categories) do
        local key,title=category[1],category[2]
        local left=x+(i-1)*part
        local current=(s.path or "books")==key
        if current then p:panel(left+3,y+3,part-6,h-6,p.surface,h/2-3,p.accent) end
        p:text(title,left+2,y,part-4,h,p.phone and 14 or 20,current and "bold" or "regular",p.fg,"center")
        s:target(left,y,part,h,title,function()
            if not current then s:catalogKind(key~="books" and key or nil) end
        end)
    end
    y=y+h+5
    if s.query=="" then y=scanLine(s,p,y,s.catalog) end
    return y
end

local function library(s,p,y)
    local x,w=s.x,s.w
    local h=p.phone and 48 or 56
    if s.tab=="library" and not (p.h<380 and s.query~="") then
        local pinned=s:isPinned(s.path)
        button(s,x,y,h,h,"",function() s:up() end,false,"chevron.up","Up")
        button(s,x+w-h,y,h,h,"",function() s:pin(s.path) end,false,pinned and "star.full" or "star.empty",pinned and "Unpin folder" or "Pin folder")
        local bw=p.phone and 74 or 108
        button(s,x+h+2,y,bw,h,"Places",function() s:go("places") end)
        local all=w>=525 and 125 or 0
        if all>0 then button(s,x+w-h-all,y,all,h,"All books",function() s:go("catalog",nil,false,true) end) end
        local pathWidth=w-2*h-bw-20-all
        local text=s:folderLabel()
        if #text*10>pathWidth and s.path~=s.root then text="…  ›  "..(s.path:match("[^/]+$") or s.path) end
        p:text(text,x+h+bw+12,y,pathWidth,h,p.phone and 14 or 19,"bold")
        s:target(x+h+bw+4,y,w-h*2-bw-4-all,h,"Folder path",function()
            s:breadcrumbs()
        end)
        y=y+h+6
    end
    if s.err then empty(s,p,y,s.err,"Show places",function() s:go("places") end) return end
    if s.preparing then
        y=scanLine(s,p,y,s.preparing)
        if not s.preparing.done then return end
    elseif s.tab=="catalog" then
        y=catalogBar(s,p,y)
        if not s.catalog.done then
            if #s.items>0 then
                rows(s,p,y,s.items,p.phone and 70 or 86,function(b)
                    return {title=b.title,sub=s.catalog:location(b.folder,p.phone),key=b.path,
                        action=function() s:bookAction(b) end}
                end)
            end
            return
        end
    elseif s.folderJob and not s.selecting and (s.query=="" or s.runningJob) then
        local job=s.folderJob
        if job.reason~="complete" or job.skipped>0 then y=scanLine(s,p,y,job) end
    end
    if not s.runningJob then y=queryBar(s,p,y) end
    if s.groups then
        if #s.groups==0 then
            local missing=s.path=="genres" and "No saved genres or keywords" or "No saved "..s.path
            if s.query=="" then
                empty(s,p,y,missing,"How to add details",function() s:metadataHelp() end)
            else empty(s,p,y,"No matches") end
        else
            rows(s,p,y,s.groups,p.phone and 76 or 98,function(group)
                return {title=group.title,sub=bookCount(#group.books),book=group.books[1],key=group.key,
                    action=function()
                        s.focusKey=group.key
                        s:go("shelf",group.key,false,true)
                    end}
            end)
        end
        return
    end
    if s.bottom-y>=h+98 and not s.runningJob and (#s.items>0 or s.selecting) then y=toolbar(s,p,y) end
    local items=s.filtered
    if #items==0 then
        if s.runningJob then return end
        if s.query~="" or s.filter~="all" then
            empty(s,p,y,"No matches","Clear filters",function() s.filter="all" s:setQuery("") end)
        else
            local title=s.tab=="catalog" and "No books found" or s.tab=="history" and "No recently opened books" or s.tab=="collection" and "Select books in Library to add them" or "No books in this folder"
            empty(s,p,y,title,s.tab=="collection" and "Open Library" or "Browse storage",function() s:go(s.tab=="collection" and "library" or "places") end)
        end
        return
    end
    if s.list or s.bottom-y<160 then
        -- Title and author can trigger a sidecar read. Resolve only the
        -- visible page when browsing a large folder in recent order.
        rows(s,p,y,items,p.phone and 75 or 94,function(b)
            local sub=b.is_dir and "Folder" or copyLabel(s,b,p.phone) or b.author
            if s.group and s.group.kind=="series" and b.series_index<math.huge then
                sub="Vol. "..b.series_index..(sub~="" and "  ·  "..sub or "")
            end
            return {title=b.title,sub=sub,icon="appbar.filebrowser",book=b,
                info=not s.selecting and not b.is_dir,
                selected=s.selected[b.path],key=b.path,action=function() s:bookAction(b) end,
                hold=not b.is_dir and function() s:bookAction(b,true) end or nil}
        end)
        return
    end
    local cols=p.phone and max(2,floor(w/158)) or p.wide and max(4,floor(w/180)) or 3
    local width=w/cols
    local anchor
    if s.focusKey then for i,b in ipairs(items) do if b.path==s.focusKey then anchor=i break end end end
    local avail=pages(s,p,#items,y,function(space) return max(1,floor(space/(width*1.17+10)))*cols end,anchor)
    local row=min(avail/(s.perPage/cols),width*1.62)
    for i=0,min(s.perPage,#items-s.index+1)-1 do
        bookTile(s,p,items[s.index+i],x+(i%cols)*width,y+floor(i/cols)*row,width,row)
    end
end

local function collections(s,p,y)
    local h=p.phone and 48 or 58
    local w=min(236,s.w*.66)
    button(s,s.x,y,w,h,"New collection",function() s:newCollection() end,true,"plus")
    y=queryBar(s,p,y+h+10)
    local items={}
    for _,group in ipairs(s.items) do
        if s.query=="" or require("util").stringLower(group.display_name):find(require("util").stringLower(s.query),1,true) then
            items[#items+1]={title=group.display_name,icon="column.three",book=group.books[1],key="collection:"..group.name,
                sub=group.count==1 and "1 book" or group.count.." books",
                action=function()
                    if s.tab=="pick" then s:changeCollection(group.name,true)
                    else s:go("collection",group.name,false,true) end
                end}
        end
    end
    if #items==0 then empty(s,p,y,s.query=="" and "No collections yet" or "No matches") return end
    rows(s,p,y,items,p.phone and 84 or 116)
end

places=function(s,p,y)
    local items={}
    for _,v in ipairs(s.items or {}) do
        local removable=v.kind=="usb" or v.kind=="external"
        local title=v.title
        local sub=v.kind=="internal" and "Books, downloads and folders" or
            v.kind=="books" and "Books on this device" or v.kind=="downloads" and "Files saved on this device" or
            v.path
        if removable then
            if title==v.original then title=title:match("^(.-) · ") or title end
            sub="Drive  ·  "..(v.path:match("[^/]+$") or v.path)
        end
        if v.pinned then sub=v.offline and "Unavailable  ·  Check storage" or "Pinned  ·  "..sub end
        local function edit() s:editPlace(v) end
        items[#items+1]={title=title,sub=sub,key=v.path,section=v.section,icon=v.pinned and "star.full" or "appbar.filebrowser",
            action=function() s:go("library",v.path,false,true) end,
            extra=(removable or v.pinned or title~=v.original) and {"Edit",edit} or nil,hold=edit}
    end
    if s.tab=="places" then
        table.insert(items,1,{title="All books",sub="Browse by author, series or genre",icon="book.opened",
            action=function() s:go("catalog",nil,false,true) end})
        items[#items+1]={title="Find a book",sub="Search books and notes across storage",icon="appbar.search",
            section=true,action=function() s:findBook() end}
        items[#items+1]={title="Refresh storage",sub=s.err or "Check for a card or USB drive",icon="appbar.rotation",
            action=function() s:load() s:refresh(true) end}
    end
    rows(s,p,y,items,p.phone and 78 or 100)
end

local function menus(s,p,y)
    local items={}
    local plugin=s.plugin
    local function add(title,icon,sub,fn,value)
        items[#items+1]={title=title,icon=icon,sub=sub,action=fn,value=value}
    end
    local function link(tab) return function() s:go(tab,nil,false,true) end end
    local function native(id) return function() plugin:native(id) end end
    local function toggle(title,icon,sub,key,default,after)
        local val=plugin:pref(key,default)
        add(title,icon,sub,function()
            plugin:save(key,not val)
            if after then after(not val) end
            s:refresh()
        end,val and "On" or "Off")
    end
    local function leave()
        add(s.ui.document and "Return to book" or "Open KOReader","exit",
            s.ui.document and "Close Folio" or "Use the original file browser",function() plugin:exitShell() end)
    end
    if s.tab=="settings" then
        add("Display","appbar.contrast",nil,function() s:options("Display","display",modes) end,label(modes,plugin:pref("display","auto")))
        if not p.mono then
            add("Accent color","appbar.typeset",nil,function() s:options("Accent color","accent",accents) end,label(accents,plugin:pref("accent","teal")))
        end
        toggle("Book covers","book.opened","Show original covers","covers",true)
        toggle("Home artwork","home","Light and color e-ink","art",true)
        toggle("Start in Folio","appbar.filebrowser","Open with file browser","startup",false)
        items[#items].section=true
        toggle("Center tap","appbar.navigation","Show reading tools","center_tap",false,function(enabled)
            if s.ui.document then require("folio_reader").configure(plugin,enabled) end
        end)
        add("About Folio","info","Credits and license",link("about"))
        items[#items].section=true
        leave()
    elseif s.tab=="tools" then
        if s.ui.document then add("Reading tools","appbar.textsize","Page, text and writing",function() plugin:onFolioReadingTools() end) end
        add("All books","book.opened","Authors, series and genres",link("catalog"))
        add("Browse storage","appbar.filebrowser","Internal, removable and pinned",link("places"))
        add("Reading history","book.opened","Recently opened books",link("history"))
        add("Find a book","appbar.search","Search books and notes across storage",function() s:findBook() end)
        local folder=s:cacheFolder()
        if folder then
            add("Load book details","info",folder:match("([^/]+)$") or folder,function() s:loadBookDetails() end)
        end
        add("Folio settings","appbar.settings","Display, covers and gestures",link("settings"))
        items[#items].section=true
        add("Search KOReader menu","appbar.search","Find an action by name",native("MenuSearch"))
        add("Full KOReader menu","appbar.menu","All settings and plugins",native("ShowMenu"))
        leave()
        items[#items].section=true
    elseif s.tab=="notes" then
        add("Search notes","appbar.search","Across all books",function() s:findBook("notes") end)
        if s.ui.document then
            add("In this book","bookmark","Notes, highlights and bookmarks",native("ShowBookmark"))
            add("Reading tools","edit","Writing and page controls",function() plugin:onFolioReadingTools() end)
        else
            add("Browse annotations","bookmark","Choose a collection or folder",native("ShowBookmarkBrowser"))
        end
        local first=true
        for _,book in ipairs(s.items) do
            if not s.ui.document or book.path~=s.ui.document.file then
                items[#items+1]={title=book.title,book=book,sub="Notes and highlights",key=book.path,section=first,
                    action=function() s:annotations(book) end}
                first=false
            end
        end
    elseif s.tab=="storage" then
        add("Missing a drive?","appbar.filebrowser","Check the card or USB connection.")
        add("Folder unavailable?","appbar.settings","Check Android file access for KOReader.")
        add("Home folder locked?","appbar.search","Search for the lock setting in KOReader.",native("MenuSearch"))
        add("Refresh storage","appbar.rotation","Check for connected drives",function() s:go("places") end)
    elseif s.tab=="about" then
        add("Folio 0.4.0","book.opened","Independent plugin  ·  AGPL-3.0-only")
        add("KOReader","appbar.tools","Reader, library, icons and fonts")
        add("Project: Title and SimpleUI","home","Covers, Home and navigation")
        add("Bookshelf and Bookends","column.three","Collections and reading progress")
        add("App Store and Visual Overhaul","appbar.menu","Browsing, filters and e-ink details")
        add("KindleModShelf and Solar","star.empty","Icon references")
        add("Ink Away and Onyx","edit","Optional pen actions and device guidance")
        add("Source and credits","info","github.com/mistersome01/folio.koplugin")
    end
    rows(s,p,y,items)
end

function Views.paint(s,p)
    p:rect(0,0,p.w,p.h,p.bg)
    s.total=0
    navigation(s,p)
    local y=header(s,p)
    if s.undo and s.bottom-y>300 then
        s.bottom=s.bottom-54
        p:rect(s.x,s.bottom+2,s.w,50,p.tint,18)
        p:text(s.undoLabel,s.x+12,s.bottom,s.w-125,54,p.phone and 15 or 19,"bold")
        button(s,s.x+s.w-103,s.bottom+2,100,50,"Undo",function() s:undoChange() end)
    end
    if s.tab=="home" then home(s,p,y)
    elseif s.tab=="details" then details(s,p,y)
    elseif s.tab=="places" then places(s,p,y)
    elseif s.tab=="results" then results(s,p,y)
    elseif s.filtered or s.groups then library(s,p,y)
    elseif s.tab=="collections" or s.tab=="pick" then collections(s,p,y)
    else menus(s,p,y) end
end
return Views
