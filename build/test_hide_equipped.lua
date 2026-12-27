-- Self-check for hiding worn items from the inventory list.
-- Run with: lua build/test_hide_equipped.lua
--
-- This file has now been wrong in both directions, so both are pinned here.
--
-- Once it kept its own copy of the list and put that back after the draw, and
-- the game rebuilds the list from inside the draw, so every rebuild that
-- happened there was discarded. An eaten item sat in the list at zero weight
-- until something else forced a refresh.
--
-- Before that, the fix for the discarded rebuild let the rest of the draw run
-- on the unfiltered list, so worn items flashed back in while a bottle emptied.
--
-- The stand-in below is vanilla's shape, not vanilla: refreshContainer builds a
-- fresh list, and renderdetails calls refreshContainer when the container is
-- dirty, which is the line the whole thing turns on.

local PATCH = "mod/EquipmentUI/42/media/lua/client/EquipmentUI/Patches/ISInventoryPane_hide_equipped_items.lua"

local failures = 0
local function check(ok, label, detail)
    print(string.format("  %-4s %s%s", ok and "PASS" or "FAIL", label,
        ok and "" or ("  <- " .. tostring(detail))))
    if not ok then failures = failures + 1 end
end

local SETTINGS = { HIDE_EQUIPPED_ITEMS = true, InventoryTetris = nil }

_G.require = function(name)
    if name == "EquipmentUI/Settings" then return SETTINGS end
    return {}
end

local started
_G.Events = { OnGameStart = { Add = function(_, fn) started = fn end } }
-- PZ passes the table as self, so Add(self, fn) lands the function in arg two.
_G.Events.OnGameStart.Add = function(fn) started = fn end

--- The contents of the container, as the game would stack them.
local world = {}

_G.ISInventoryPane = {}

--- Stands in for vanilla. Throws the old list away and builds a new one, the
--- way the real one does, so anything holding the old table is holding a table
--- that is no longer the list.
function ISInventoryPane:refreshContainer()
    self.itemslist = {}
    for _, entry in ipairs(world) do
        table.insert(self.itemslist, entry)
    end
    self.rebuilds = (self.rebuilds or 0) + 1
end

function ISInventoryPane:updateScrollbars()
    self.scrollbarsUpdated = (self.scrollbarsUpdated or 0) + 1
end

function ISInventoryPane:renderdetails()
    -- The line this all turns on: vanilla rebuilds mid-draw when dirty.
    if self.drawDirty then
        self.drawDirty = false
        self:refreshContainer()
    end
    -- Whatever the list is at this point is what the player sees.
    self.drawnList = self.itemslist
end

assert(loadfile(PATCH))()
assert(started, "the patch never registered its OnGameStart handler")
started()

local function newPane()
    local pane = { parent = { onCharacter = true } }
    setmetatable(pane, { __index = ISInventoryPane })
    return pane
end

local function names(list)
    local out = {}
    for _, entry in ipairs(list or {}) do out[#out+1] = entry.name end
    table.sort(out)
    return table.concat(out, ",")
end

world = {
    { name = "apple" },
    { name = "jacket", equipped = true },
    { name = "hammer", inHotbar = true },
    { name = "nails" },
}

-- 1. The plain case.
local pane = newPane()
pane:refreshContainer()
check(names(pane.itemslist) == "apple,nails",
    "gedragen en hotbar-spullen staan niet in de lijst", names(pane.itemslist))

-- 2. A rebuild from inside the draw has to survive it. This is the eaten item
--    that lingered: the list changed halfway through and the change was lost.
pane = newPane()
pane:refreshContainer()
world = { { name = "nails" }, { name = "jacket", equipped = true } }
pane.drawDirty = true
pane:renderdetails()
check(names(pane.itemslist) == "nails",
    "een verversing tijdens het tekenen blijft staan", names(pane.itemslist))

-- 3. And what the player was shown that same frame has to be the filtered list,
--    not the raw rebuild. This is the flicker while drinking.
check(names(pane.drawnList) == "nails",
    "en wat er dat frame getekend is, is ook gefilterd", names(pane.drawnList))

-- 4. Option off: vanilla's list, untouched.
SETTINGS.HIDE_EQUIPPED_ITEMS = false
world = { { name = "apple" }, { name = "jacket", equipped = true } }
pane = newPane()
pane:refreshContainer()
check(names(pane.itemslist) == "apple,jacket",
    "met de optie uit blijft de lijst compleet", names(pane.itemslist))

-- 5. Switching the option while the window is open rebuilds once.
SETTINGS.HIDE_EQUIPPED_ITEMS = true
local before = pane.rebuilds
pane:renderdetails()
check(pane.rebuilds == before + 1, "de optie omzetten bouwt de lijst opnieuw op",
    "rebuilds ging van " .. before .. " naar " .. tostring(pane.rebuilds))
check(names(pane.itemslist) == "apple", "en meteen gefilterd", names(pane.itemslist))

-- 6. A container that is not the player's own is nobody's business.
SETTINGS.HIDE_EQUIPPED_ITEMS = true
world = { { name = "apple" }, { name = "jacket", equipped = true } }
local loot = newPane()
loot.parent.onCharacter = false
loot:refreshContainer()
check(names(loot.itemslist) == "apple,jacket",
    "een kist of ander vak wordt niet gefilterd", names(loot.itemslist))

-- 7. The selection is kept by row number, and vanilla restores it on the full
--    list. Hotbar items sort to the top, so with those taken out the highlight
--    ended up that many rows too low, on other items.
--
--    The three functions below follow vanilla: rows are counted over the list,
--    the first item of a stack is there twice, and an expanded stack takes one
--    row for each of its items.
local vanillaRefresh = ISInventoryPane.refreshContainer
_G.instanceof = function(object) return object.isItem == true end

function ISInventoryPane:saveSelection(selected)
    for _, v in pairs(self.selected) do
        if instanceof(v) then
            selected[v] = selected[v] or "item"
        else
            selected[v.items[1]] = "group"
        end
    end
    return selected
end

function ISInventoryPane:restoreSelection(selected)
    local row = 1
    for _, v in ipairs(self.itemslist) do
        local isGroup = selected[v.items[1]] == "group"
        if isGroup then
            self.selected[row] = v
        elseif selected[v.items[1]] == "item" then
            self.selected[row] = v.items[1]
        end
        row = row + 1
        if not self.collapsed[v.name] then
            for j = 2, #v.items do
                if isGroup or selected[v.items[j]] then
                    self.selected[row] = v.items[j]
                end
                row = row + 1
            end
        end
    end
end

-- Reload the patch over a refreshContainer that also handles the selection.
function ISInventoryPane:refreshContainer()
    local selected = self:saveSelection({})
    self.selected = {}
    self.itemslist = {}
    for _, entry in ipairs(world) do table.insert(self.itemslist, entry) end
    self:restoreSelection(selected)
end
assert(loadfile(PATCH))()
started()

local function stack(name, count, fields)
    local entry = { name = name, items = {} }
    for i = 1, count do entry.items[i] = { isItem = true, name = name .. i } end
    table.insert(entry.items, 1, entry.items[1])
    for key, value in pairs(fields or {}) do entry[key] = value end
    return entry
end

--- Which entry or item stands on each row, the way renderdetails counts them.
local function rowsOf(list)
    local rows = {}
    for _, v in ipairs(list) do
        table.insert(rows, v)
        if not pane.collapsed[v.name] then
            for j = 2, #v.items do table.insert(rows, v.items[j]) end
        end
    end
    return rows
end

local function matches(label)
    local rows, wrong = rowsOf(pane.itemslist), {}
    for row, v in pairs(pane.selected) do
        if rows[row] ~= v then table.insert(wrong, tostring(row)) end
    end
    check(#wrong == 0, label, "rij " .. table.concat(wrong, ","))
end

local hammer = stack("hammer", 1, { inHotbar = true })
local pistol = stack("pistol", 1, { inHotbar = true })
local apple, nails = stack("apple", 1), stack("nails", 3)
local jacket = stack("jacket", 1, { equipped = true })
world = { hammer, pistol, apple, nails, jacket }

SETTINGS.HIDE_EQUIPPED_ITEMS = true
pane = newPane()
pane.selected = {}
pane.collapsed = { hammer = true, pistol = true, apple = true, nails = true, jacket = true }
pane:refreshContainer()
pane.selected = { [2] = nails }
pane:refreshContainer()
check(pane.selected[2] == nails, "de selectie blijft op dezelfde rij staan")
matches("en op het juiste voorwerp")

pane.collapsed.nails = nil
pane.selected = { [4] = nails.items[3] }
pane:refreshContainer()
check(pane.selected[4] == nails.items[3], "ook binnen een opengeklapte stapel")
matches("en daar ook op het juiste voorwerp")

-- An item that gets hidden must not stay selected where nobody can see it.
pane.selected = { [1] = apple }
apple.inHotbar = true
pane:refreshContainer()
check(next(pane.selected) == nil, "een verborgen voorwerp is niet meer geselecteerd")

-- With the option off, vanilla's own selection is left alone.
apple.inHotbar = nil
SETTINGS.HIDE_EQUIPPED_ITEMS = false
pane:refreshContainer()
pane.selected = { [3] = apple }
pane:refreshContainer()
check(pane.selected[3] == apple, "met de optie uit blijft de selectie van het spel staan")
ISInventoryPane.refreshContainer = vanillaRefresh

print(failures == 0 and "\nRESULT: alles ok" or ("\nRESULT: " .. failures .. " fout"))
os.exit(failures == 0 and 0 or 1)
