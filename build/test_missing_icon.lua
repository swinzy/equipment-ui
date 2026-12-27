-- Self-check for held items without an icon.
-- Run with: lua build/test_missing_icon.lua
--
-- The hand slots and the dragged item are drawn with this mod's own helper. It
-- asked the texture for its size first, so an item without an icon threw an
-- error in every frame it was held.

require = function() end
ISUIElement = {}
assert(loadfile("mod/EquipmentUI/42/media/lua/client/EquipmentUI/Patches/ISUIElement_helper_functions.lua"))()

local drawn = {}
local element = setmetatable({
    drawTextureScaled = function(_, texture, x, y, w, h)
        table.insert(drawn, { texture = texture, x = x, y = y, w = w, h = h })
    end,
}, { __index = ISUIElement })

local ok, err = pcall(element.notloc_drawTextureCenteredAndSquare, element, nil, 20, 20, 32, 1, 1, 1, 1)
assert(ok, "an item without an icon threw: " .. tostring(err))
assert(#drawn == 0, "nothing should be drawn for a missing icon")

local icon = { getWidth = function() return 64 end, getHeight = function() return 32 end }
element:notloc_drawTextureCenteredAndSquare(icon, 20, 20, 32, 1, 1, 1, 1)
local d = drawn[1]
assert(d and d.texture == icon, "a normal icon should still be drawn")
assert(d.w == 32 and d.h == 16 and d.x == 4 and d.y == 12, "and scaled and centred as before")

print("ok: a missing icon is skipped, a normal one is drawn as before")
