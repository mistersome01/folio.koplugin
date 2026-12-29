-- SPDX-License-Identifier: AGPL-3.0-only
-- Metadata and annotations come from KOReader. Nothing is written to a
-- second database, including the text of matches in private notes.
local BookList = require("ui/widget/booklist")
local Collections = require("readcollection")
local util = require("util")
local _ = require("gettext")
local Index = {}

local function clean(s)
    return type(s) == "string" and util.trim(s:gsub("%s+", " ")) or ""
end

-- KOReader separates multiple authors with newlines. Preserve commas in
-- family-name-first credits. Keywords may also be comma-separated.
local function values(source, pattern)
    local names, seen = {}, {}
    if type(source) == "string" then
        for token in source:gmatch(pattern) do
            local label = clean(token)
            local key = util.stringLower(label)
            if key ~= "" and not seen[key] then
                names[#names+1], seen[key] = label, true
            end
        end
    end
    return names
end

function Index.describe(book, props)
    book.authors = values(props.authors, "[^\r\n;]+")
    book.author = table.concat(book.authors, ", ")
    book.series = clean(props.series)
    book.series_index = tonumber(props.series_index) or math.huge
    local tags = clean(props.genre) ~= "" and props.genre or props.keywords
    book.genres = values(tags, "[^\r\n;,]+")
end

-- Groups share the original book records. An author with several spellings
-- differing only by case gets one entry, and no empty groups are shown.
function Index.groups(job, kind)
    if job.groups[kind] then return job.groups[kind] end
    local groups = {}
    for _, book in ipairs(job.matches) do
        local names = kind == "series" and {book.series} or book[kind]
        for _, title in ipairs(names) do
            if title ~= "" then
                local label = util.stringLower(title)
                local id = kind.."\n"..label
                local group = job.byId[id]
                if not group then
                    group = { title=title, label=label, key=id, books={}, kind=kind }
                    job.byId[id] = group
                    groups[#groups+1] = group
                end
                group.books[#group.books+1] = book
            end
        end
    end
    table.sort(groups, function(a,b) return a.label < b.label end)
    job.groups[kind] = groups
    return groups
end

local function contains(text, needle)
    return type(text) == "string" and util.stringLower(text):find(needle, 1, true)
end

-- Use membership lookups only for collections whose names match. A file
-- outside the scan roots cannot appear via history or a collection.
function Index.collections(needle)
    local matches = {}
    for name, entries in pairs(Collections.coll) do
        local label = name == Collections.default_collection_name and _("Favorites") or name
        if contains(label, needle) then
            matches[#matches+1] = { name=label, entries=entries }
        end
    end
    table.sort(matches, function(a,b) return a.name < b.name end)
    return matches
end

function Index.match(book, job)
    local q = job.needle
    if contains(book.filename, q) then return "file" end
    if contains(book.title, q) then return "title" end
    if contains(book.author, q) then return "author", book.author end
    if contains(book.series, q) then return "series", book.series end
    for _, tag in ipairs(book.genres) do
        if contains(tag, q) then return "genre", tag end
    end
    for _, group in ipairs(job.collections) do
        if group.entries[book.path] then return "collection", group.name end
    end
end

local function annotations(book)
    local ui = book.ui
    if ui.document and ui.document.file == book.path and ui.annotation then
        return ui.annotation.annotations
    end
    if not BookList.hasBookBeenOpened or not BookList.getDocSettings then return end
    if not BookList.hasBookBeenOpened(book.path) then return end
    local cache = BookList.book_info_cache and BookList.book_info_cache[book.path]
    if cache and cache.has_annotations == false then return end
    local settings = BookList.getDocSettings(book.path)
    if settings then return settings:readSetting("annotations") end
end

function Index.annotations(book)
    local ok, entries = pcall(annotations, book)
    if not ok then return nil, true end
    if type(entries) == "table" and #entries > 0 then return entries end
end

function Index.annotationMatch(entry, needle)
    if type(entry) ~= "table" then return end
    if contains(entry.note, needle) then return "note", _("Note") end
    if contains(entry.text, needle) then
        return "note", entry.drawer and _("Highlight") or _("Bookmark")
    end
end

return Index
