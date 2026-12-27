-- Self-check for closing the panel with a controller.
-- Run with: lua build/test_panel_controller.lua
--
-- The inventory page compares the pressed button with the bound button. The
-- panel compared it with the option's number, which never matches, so the
-- button that opened the panel did not close it while the panel had focus.

local ROOT = "mod/EquipmentUI/42/media/lua/client/"

getActivatedMods = function()
    return { contains = function() return false end }
end
getTexture = function() return {} end

local Settings = assert(loadfile(ROOT .. "EquipmentUI/Settings.lua"))()
local SidePanel = { derive = function() return {} end }
require = function(name)
    if name == "EquipmentUI/Settings" then return Settings end
    if name == "Notloc/UI/SidePanels/SidePanel" then return SidePanel end
    return {}
end

Joypad = { YButton = {}, Back = {}, LBumper = {}, RBumper = {}, AButton = {} }

local toggles, focus = 0, nil
local inventory = {
    toggleEquipmentUIForController = function() toggles = toggles + 1 end,
    onLoseJoypadFocus = function() end,
}
getPlayerInventory = function() return inventory end
setJoypadFocus = function(_, target) focus = target end

local EquipmentPanel = assert(loadfile(ROOT .. "EquipmentUI/UI/EquipmentPanel.lua"))()
local panel = setmetatable({ playerNum = 0 }, { __index = EquipmentPanel })

panel:onJoypadDown(Joypad.AButton)
assert(toggles == 0, "another button should not close the panel")

panel:onJoypadDown(Joypad.Back)
assert(toggles == 1, "the bound button should close the panel once, got " .. toggles)
assert(focus == inventory, "focus should go back to the inventory")

print("ok: the bound button closes the panel")
