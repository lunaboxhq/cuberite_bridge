# API reference

Everything here is called from luna-side code (a file of `bridge/`) as `require("cuberite_bridge").<name>(...)`.
The functions run inside the Cuberite server and their results come back; the LuaLS annotations are in
`src/cuberite_bridge.lua`, the implementation in `src/cuberite_bridge/engine.lua`.

Player functions find the player the way Cuberite's `cRoot:FindAndDoWithPlayer` does: the name is matched as a
case-insensitive prefix. When nobody matches, they return `nil` (queries) or `false` (actions).

## Engine side

### `install(api?) -> string[]`

Module `cuberite_bridge/engine` (loaded with `luna.use`). Offers the API below through `luna.expose` and returns the
offered names (`"cuberite.log"`, ...). Call it once, in the plugin's `Initialize`.

- `api`: the table holding `cRoot` and `LOG`. Default: the global table. Tests pass fakes here.

## Server

| Function | Returns | Cuberite call |
|---|---|---|
| `log(text)` | nothing: writes to the server's log | `LOG` |
| `broadcast_chat(text)` | nothing: says it to every player | `cRoot:BroadcastChat` |
| `console_command(command)` | nothing: queues a console command, as if typed in the console | `cRoot:QueueExecuteConsoleCommand` |

## Players

| Function | Returns | Cuberite call |
|---|---|---|
| `player_names()` | `string[]`, the players online | `cRoot:ForEachPlayer`, `cPlayer:GetName` |
| `player_pos(name)` | `x, y, z` or `nil` | `cPlayer:GetPosX/Y/Z` |
| `send_message(name, text)` | `true`, or `false` when not online | `cPlayer:SendMessageInfo` |
| `player_health(name)` | health (0 to 20) or `nil` | `cPlayer:GetHealth` |
| `player_food(name)` | food level (0 to 20) or `nil` | `cPlayer:GetFoodLevel` |
| `player_gamemode(name)` | 0 survival, 1 creative, 2 adventure, 3 spectator, or `nil` | `cPlayer:GetEffectiveGameMode` (the world's mode when the player has none of its own) |
| `player_world(name)` | the world's name or `nil` | `cPlayer:GetWorld`, `cWorld:GetName` |
| `kick_player(name, reason)` | `true`, or `false` when not online | `cClientHandle:Kick` |

## Worlds

| Function | Returns | Cuberite call |
|---|---|---|
| `world_name()` | the default world's name | `cRoot:GetDefaultWorld`, `cWorld:GetName` |
| `world_names()` | `string[]`, all the worlds | `cRoot:ForEachWorld` |
| `world_time(world?)` | time of day in ticks (0 to 23999), `nil` for an unknown world | `cWorld:GetTimeOfDay` |
| `set_world_time(time, world?)` | `true`, or `false` for an unknown world | `cWorld:SetTimeOfDay` |

`world` defaults to the default world.

## Example

```lua no-run
local cuberite = require("cuberite_bridge")

function M.dawn()
  for _, name in ipairs(cuberite.world_names()) do cuberite.set_world_time(0, name) end
  cuberite.broadcast_chat("Good morning")
end
```
