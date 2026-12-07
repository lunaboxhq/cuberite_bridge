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
---@field player_health fun(name: string): number? a player's health (0 to 20), nil when not online
---@field player_food fun(name: string): number? a player's food level (0 to 20), nil when not online
---@field player_gamemode fun(name: string): number? a player's game mode (0 survival, 1 creative, 2 adventure, 3 spectator)
---@field player_world fun(name: string): string? the name of the world a player is in, nil when not online
---@field kick_player fun(name: string, reason: string): boolean kicks one player; false when not online
---@field world_names fun(): string[] the names of all the worlds
---@field world_time fun(world?: string): number? the time of day in ticks (0 to 23999) of a world (default: the default world), nil when there is no such world
---@field set_world_time fun(time: number, world?: string): boolean sets the time of day of a world; false when there is no such world
---@field console_command fun(command: string) queues a console command, as if typed in the server's console

---@type cuberite_bridge.cuberite
local cuberite = bridge.engine.cuberite

return cuberite
