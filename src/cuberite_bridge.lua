-- cuberite_bridge: Cuberite's API for luna-side code (`luna bridge`). The functions run inside the server and
-- their results come back (the engine side, src/cuberite_bridge/engine.lua, offers them).
--
--     local cuberite = require("cuberite_bridge")
--     local x, y, z = cuberite.player_pos("ana")
--
-- In the plugin, once, in Initialize: `luna.use("github.com/lunaboxhq/cuberite_bridge/cuberite_bridge").install()`.
local bridge = require("@std.bridge")

---@class cuberite_bridge.cuberite
---@field log fun(text: string) writes to the server's log
---@field broadcast_chat fun(text: string) says something to every player
---@field player_names fun(): string[] the players that are online
---@field player_pos fun(name: string): number?, number?, number? a player's position, nil when not online
---@field send_message fun(name: string, text: string): boolean tells one player; false when not online
---@field world_name fun(): string the default world's name

---@type cuberite_bridge.cuberite
local cuberite = bridge.engine.cuberite

return cuberite
