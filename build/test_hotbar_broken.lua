-- Self-check for what can be dropped on a hotbar slot.
-- Run with: lua build/test_hotbar_broken.lua
--
-- The game's own menus leave broken items out. Dragging one onto a slot of the
-- panel attached it anyway.

ISPanel = { derive = function() return {} end }
require = function() return {} end
local HotbarSlot = assert(loadfile("mod/EquipmentUI/42/media/lua/client/EquipmentUI/UI/Slots/HotbarSlot.lua"))()

local attached
local hotbar = {
    replacements = { Guitar = "null" },
    availableSlot = { { def = { attachments = { Hammer = "Belt Left", Guitar = "Guitar" } } } },
    attachItem = function(_, item, model, index) attached = { item, model, index } end,
}
local slot = setmetatable({ hotbar = hotbar, index = 1 }, { __index = HotbarSlot })

local function item(kind, broken)
    return {
        getAttachmentType = function() return kind end,
        isBroken = function() return broken end,
    }
end
local function try(what, wanted)
    attached = nil
    assert(slot:canAttachItem(what) == wanted, "canAttachItem should be " .. tostring(wanted))
    slot:attachItemIfPossible(what)
    assert((attached ~= nil) == wanted, "attaching should " .. (wanted and "" or "not ") .. "happen")
end

local hammer = item("Hammer", false)
try(hammer, true)
assert(attached[1] == hammer and attached[2] == "Belt Left" and attached[3] == 1, "attached to the wrong place")
try(item("Hammer", true), false)
try(item("Rifle", false), false)
try(item("Guitar", false), false)

print("ok: broken items cannot be dropped on the hotbar")
