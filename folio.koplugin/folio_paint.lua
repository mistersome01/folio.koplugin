-- SPDX-License-Identifier: AGPL-3.0-only
-- Geometry is in logical units until the final draw and hit-test calls.
local BB = require("ffi/blitbuffer")
local Device = require("device")
local Screen = Device.screen
local Font = require("ui/font")
local Text = require("ui/widget/textwidget")
local Icon = require("ui/widget/iconwidget")
local Image = require("ui/widget/imagewidget")
local Paint = {}
Paint.__index = Paint
local min, max, floor = math.min, math.max, math.floor
local function round(n) return floor(n + 0.5) end
local colors = {}
local function rgb(hex)
    if not colors[hex] then colors[hex] = BB.colorFromString(hex) end
    return colors[hex]
end
local palettes = {
    color = {"ffffff","ffffff","e5f9f1","b9e6da","005750","163d39","000000","303d3b","b3cbc5","ffffff"},
    mono  = {"ffffff","ffffff","ffffff","e6e6e6","000000","000000","000000","262626","888888","ffffff"},
    light = {"f9f6f0","fffefa","e9f1eb","c6e6da","09594f","91ada2","192a27","465954","d2dfd9","e4e4da"},
    dark  = {"0e191c","19282a","182f31","2d5552","9be3cf","49716c","fff7ed","c4d8d3","365251","091012"},
}
local accents = {
    ocean = {light={"e6f1fa","c4dff5","174e7d","527b9c"},dark={"172d43","204f75","abd9fd","6389a9"}},
    clay  = {light={"fcf0e6","f5d6c2","813d28","986b59"},dark={"322824","603b30","ffccac","987266"}},
}

function Paint.new(plugin, bb, w, h)
    local self = setmetatable({plugin=plugin, bb=bb},Paint)
    local mode = plugin:pref("display", "auto")
    local eink = Device.hasEinkScreen and Device:hasEinkScreen()
    -- Older Android launchers may not yet include this model. This fallback
    -- only changes composition, never the device driver or refresh API.
    local model = tostring(Device.model or ""):lower():gsub("[^a-z0-9]","")
    if model:find("noteair6c",1,true) then eink=true end
    local color = Screen.isColorEnabled and Screen:isColorEnabled()
    if mode == "auto" or not palettes[mode] then
        mode = eink and (color and "color" or "mono") or "light"
    end
    -- Night mode is applied by KOReader after composition, including on e-ink.
    if Screen.night_mode and mode == "dark" then mode = "light" end
    self.mode, self.dark, self.ink, self.mono = mode, mode=="dark", eink or mode=="mono" or mode=="color", mode=="mono"
    for i,k in ipairs({"bg","surface","rail","tint","accent","rim","fg","dim","line","shadow"}) do
        self[k] = rgb(palettes[mode][i])
    end
    if color==false then self.mono = true end
    local accent=accents[plugin:pref("accent","teal")]
    if accent and not self.mono then
        local tones=accent[self.dark and "dark" or "light"]
        self.rail,self.tint,self.accent,self.rim=rgb(tones[1]),rgb(tones[2]),rgb(tones[3]),rgb(tones[4])
        self.customAccent=true
    end
    self.white, self.black = rgb("ffffff"), rgb("000000")
    self.contrast = self.dark and self.black or self.white
    self.phone = w/h < 0.68 or w < 620 or h < 465
    self.wide = not self.phone and w > h*1.07
    self.scale = max(1, min(w,h)/(self.phone and 400 or 900))
    self.w, self.h = w/self.scale, h/self.scale
    self.fontScale = self.scale/(Screen:scaleBySize(100)/100)
    self.edge = max(1/self.scale, self.ink and 1.6 or 1.1)
    return self
end

-- Diffuse the color behind the rail once into a small gradient. No capture
-- of the book page, timed redraws or GPU compositing are required.
local lightBands = {}
function Paint:glass(x,y,w,h,r)
    self:panel(x,y,w,h,self.rail,r,self.rim,true)
    if self.ink or self.mono or self.customAccent then return end
    local bands=lightBands[self.mode]
    if not bands then
        bands={}
        local from=self.dark and {36,64,67} or {249,253,249}
        local to=self.dark and {31,42,48} or {230,239,234}
        local middle=self.dark and {20,43,45} or {216,234,226}
        for i=0,63 do
            local t=i/63
            local function channel(n)
                return round(from[n]*(1-t)^2+middle[n]*2*t*(1-t)+to[n]*t^2)
            end
            bands[i]=BB.ColorRGB32(channel(1),channel(2),channel(3),255)
        end
        lightBands[self.mode]=bands
    end
    local t=self.edge
    local dy=(h-2*t)/64
    for i=0,63 do
        local d=max(0,r-t-min(i,63-i)*dy)
        local dx=r-math.sqrt(max(0,(r-t)^2-d*d))
        self:rect(x+dx,y+t+dy*i,w-2*dx,dy,bands[i])
    end
end

function Paint:px(n) return round(n*self.scale) end

function Paint:rect(x,y,w,h,col,r)
    local a,b = self:px(x),self:px(y)
    local width,height = self:px(x+w)-a,self:px(y+h)-b
    if width < 1 or height < 1 then return end
    if self.bb.paintRoundedRectRGB32 then
        local ink=self.mono and col:getColor8():getColorRGB32() or col
        self.bb:paintRoundedRectRGB32(a,b,width,height,ink,self:px(r or 0))
    else
        self.bb:paintRoundedRect(a,b,width,height,col:getColor8(),self:px(r or 0))
    end
end

function Paint:panel(x,y,w,h,fill,r,edge,shadow)
    local t = self.edge
    if shadow and not self.ink then self:rect(x,y+3,w,h,self.shadow,r) end
    self:rect(x,y,w,h,edge or self.rim,r)
    self:rect(x+t,y+t,w-2*t,h-2*t,fill,r-t)
end

local faces = {serif="NotoSerif-Bold.ttf", bold="tfont", regular="cfont"}
function Paint:text(s,x,y,w,h,size,style,col,align)
    if not s or s=="" or w < 2 then return end
    local face = Font:getFace(faces[style] or faces.regular, size*self.fontScale)
    local widget = Text:new{
        text=tostring(s):gsub("[\r\n\t]+"," "), face=face or Font:getFace("tfont",size*self.fontScale),
        fgcolor=(col or self.fg):getColor8(), padding=0,
        max_width=self:px(w), truncate_with_ellipsis=true,
    }
    local dim = widget:getSize()
    local dx = align=="center" and 0.5 or align=="right" and 1 or 0
    widget:paintTo(self.bb,self:px(x)+round((self:px(w)-dim.w)*dx),self:px(y)+round((self:px(h)-dim.h)/2))
    widget:free()
end

-- Prefer breaking at a word boundary. Let TextWidget handle truncation and
-- bidirectional shaping when an individual word cannot fit.
function Paint:title(s,x,y,w,h,size,align,col)
    s = (s or ""):gsub("[\r\n\t]+"," ")
    local face = Font:getFace(faces.serif, size*self.fontScale) or Font:getFace("tfont",size*self.fontScale)
    local function fits(str)
        local tw = Text:new{text=str,face=face,padding=0}
        local width = tw:getSize().w
        tw:free()
        return width <= self:px(w)
    end
    local first, rest
    if h >= 2.35*size and not fits(s) then
        local line=""
        for word in s:gmatch("%S+") do
            local test = line=="" and word or (line.." "..word)
            if line~="" and not fits(test) then
                first,rest=line,s:sub(#line+1):gsub("^%s+","")
                break
            end
            line=test
        end
    end
    if first then
        self:text(first,x,y,w,h/2,size,"serif",col,align)
        self:text(rest,x,y+h/2,w,h/2,size,"serif",col,align)
    else self:text(s,x,y,w,h,size,"serif",col,align) end
end

function Paint:icon(name,cx,cy,n,invert)
    local x,y,size = self:px(cx-n/2),self:px(cy-n/2),self:px(n)
    if invert == nil then invert = self.dark end
    local ico = Icon:new{icon=name,width=size,height=size,alpha=true,invert=invert}
    -- ImageWidget inverts the entire target area, including the background.
    if invert then self.bb:invertRect(x,y,size,size) end
    ico:paintTo(self.bb,x,y)
    ico:free()
end

function Paint:coast(x,y,w,h)
    local art = Image:new{file=self.plugin.path.."/assets/coast.png",width=self:px(w),height=self:px(h)}
    art:paintTo(self.bb,self:px(x),self:px(y))
    art:free()
end

function Paint:cover(books,book,x,y,w,h)
    local ok, img
    if self.plugin:pref("covers",true) then
        ok,img = pcall(books.cover,books,book,self:px(w),self:px(h))
    end
    if ok and img then
        local iw,ih=img:getWidth(),img:getHeight()
        local ix,iy=self:px(x+(w-iw/self.scale)/2),self:px(y+(h-ih/self.scale)/2)
        self:rect(ix/self.scale-1,iy/self.scale-1,iw/self.scale+2,ih/self.scale+2,self.rim,3)
        local source=img
        if self.mono and img:getType()~=BB.TYPE_BB8 then
            source=BB.new(iw,ih,BB.TYPE_BB8)
            source:blitFrom(img,0,0,0,0,iw,ih)
        end
        local widget=Image:new{image=source,image_disposable=false}
        widget:paintTo(self.bb,ix,iy)
        widget:free()
        if source~=img then source:free() end
        return true
    end
    local bw = min(w,h*0.72)
    x=x+(w-bw)/2
    self:panel(x,y,bw,h,self.rail,4,self.rim)
    self:rect(x+bw*.055,y+2,1,h-4,self.rim)
    if bw>78 then
        self:icon("book.opened",x+bw*.52,y+h*.19,min(bw*.24,38))
        self:title(book.title,x+bw*.09,y+h*.32,bw*.84,h*.34,min(bw*.126,h*.117,26),"center")
        self:text(book.author,x+bw*.1,y+h*.74,bw*.82,h*.15,min(bw*.095,18),"regular",self.dim,"center")
    else self:icon("book.opened",x+bw*.52,y+h*.5,bw*.55) end
    return false
end

return Paint
