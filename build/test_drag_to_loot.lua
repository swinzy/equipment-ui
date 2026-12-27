-- Self-check for dragging from the panel into the loot window.
-- Run with: lua build/test_drag_to_loot.lua
--
-- Worn items could be dropped on the loot window, held and hotbar items could
-- not: their slots had no case for it, so nothing happened at all.

local ROOT = "mod/EquipmentUI/42/media/lua/client/"

local Settings = {}
ISPanel = { derive = function() return {} end }
ISUIElement = {}
local modules = { ["EquipmentUI/Settings"] = Settings }
require = function(name) return modules[name] or {} end

local over      -- which window the pointer is over
local log       -- what the drop did
local vehicle

local function pane(name)
    return {
        inventory = name .. " container",
        isMouseOver = function() return over == name end,
        transferItemsByWeight = function(_, items, container)
            table.insert(log, "transfer " .. #items .. " " .. items[1] .. " to " .. container)
        end,
    }
end
local inventoryPane, lootPane = pane("inventory"), pane("loot")
getPlayerLoot = function() return { inventoryPane = lootPane } end
getSpecificPlayer = function()
    return { getVehicle = function() return vehicle end }
end
ISUIElement.notloc_isMouseOverAnyUI = function() return over ~= nil end
ISInventoryPaneContextMenu = {
    unequipItem = function(item) table.insert(log, "unequip " .. item) end,
    dropItem = function(item) table.insert(log, "drop " .. item) end,
}

local SLOTS = ROOT .. "EquipmentUI/UI/Slots/"
local EquipmentSlot = assert(loadfile(SLOTS .. "EquipmentSlot.lua"))()
modules["EquipmentUI/UI/Slots/EquipmentSlot"] = EquipmentSlot
local WeaponSlot = assert(loadfile(SLOTS .. "WeaponSlot.lua"))()
local HotbarSlot = assert(loadfile(SLOTS .. "HotbarSlot.lua"))()

local function slot(class, fields)
    fields.inventoryPane, fields.playerNum = inventoryPane, 0
    return setmetatable(fields, { __index = class })
end
local slots = {
    worn = slot(EquipmentSlot, { item = "item" }),
    held = slot(WeaponSlot, { getHandItem = function() return "item" end }),
    hotbar = slot(HotbarSlot, {
        getItem = function() return "item" end,
        hotbar = { removeItem = function(_, item) table.insert(log, "unequip " .. item) end },
    }),
}

local function drop(name, target, inVehicle)
    over, log, vehicle = target, {}, inVehicle and {} or nil
    slots[name]:dropOrUnequip()
    return table.concat(log, "; ")
end
local function expect(name, target, inVehicle, wanted)
    local got = drop(name, target, inVehicle)
    assert(got == wanted, string.format("%s item over %s%s: expected '%s', got '%s'",
        name, tostring(target), inVehicle and " in a vehicle" or "", wanted, got))
end

for name in pairs(slots) do
    expect(name, "loot", false, "transfer 1 item to loot container")
    expect(name, "loot", true, "transfer 1 item to loot container")
    expect(name, "inventory", false, "unequip item")
    expect(name, nil, false, "drop item")
    expect(name, nil, true, "")
    expect(name, "another window", false, "")
end

-- Inventory Tetris handles its own windows.
Settings.InventoryTetris = true
for name in pairs(slots) do
    expect(name, "loot", false, "")
end

print("ok: worn, held and hotbar items can be dragged into the loot window")
