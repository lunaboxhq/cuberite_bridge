# cuberite_bridge

[Cuberite](https://cuberite.org) for luna: a **bridge package** for `luna bridge`. A Cuberite plugin keeps its own Lua
(5.1) and reaches luna's `@std` (JSON, SQLite, HTTP…) through luna's SDK. This package adds the other direction:
luna-side code calls the server's API (chat, players, the world) with annotations, so the editor completes it.

Tested against **Cuberite Linux x86_64 build #445** (7 August 2025) and **macOS x86_64 build #576**, headless. CI runs it on Linux and macOS with luna 0.2.0 (no Windows: see Tests).

## Install

In the server's directory (a luna bridge project: `luna bridge init` once, next to the `Cuberite` program):

```sh
luna bridge init
luna bridge add github.com/lunaboxhq/cuberite_bridge
```

## Use

In the plugin, once, in `Initialize`; `luna.update()` from a tick hook:

```lua
-- Plugins/Chat/main.lua
local luna

function Initialize(Plugin)
  luna = require("luna")
  luna.use("github.com/lunaboxhq/cuberite_bridge/cuberite_bridge").install()
  cPluginManager.AddHook(cPluginManager.HOOK_TICK, function() luna.update() end)
  cPluginManager.AddHook(cPluginManager.HOOK_CHAT, function(player, message)
    luna.async("chat.record", player:GetName(), message)
  end)
  return true
end

function OnDisable() if luna then luna.close() end end
```

On the luna side (a file of `bridge/`), `require("cuberite_bridge")` is the server's API:

```lua
-- bridge/chat.lua
local cuberite = require("cuberite_bridge")
local M = {}

function M.record(name, message)
  local x, y, z = cuberite.player_pos(name)
  cuberite.log(("%s said %q at %s,%s,%s"):format(name, message, x, y, z))
  cuberite.broadcast_chat(name .. " was heard")
end

return M
```

What is offered (see [docs/API.md](docs/API.md) for each function):

- server: `log`, `broadcast_chat`, `console_command`
- players: `player_names`, `player_pos`, `send_message`, `player_health`, `player_food`, `player_gamemode`,
  `player_world`, `kick_player`
- worlds: `world_name`, `world_names`, `world_time`, `set_world_time`

`install(api)` takes the table that holds `cRoot` and `LOG` (the global table by default) and returns the names it
offered. Luna's `luna.expose` is the way to add more of the server's API in your own plugin.

## Layout

| File | What |
|---|---|
| `src/cuberite_bridge.lua` | the luna side: LuaLS annotations of the API, `require("cuberite_bridge")` |
| `src/cuberite_bridge/engine.lua` | the engine side: `luna.expose` of the server's functions, loaded by `luna.use` |
| `scripts/engine.lua`, `scripts/pin.lua` | `luna task engine`: downloads the pinned Cuberite |
| `tests/engine_unit_test.lua` | the engine side against fakes of `luna` and `cRoot` (no server needed) |
| `tests/engine_test.lua` | the real Cuberite, headless, both ways |
| `docs/API.md` | the API reference |

That is the contract of a bridge package (luna's `internals/specs/luna-bridge.md`): the engine side of a module `m` is
`m/engine.lua`.

## Tests

`luna task check` runs the format check, the lint and the tests; `luna test` runs only the tests. The unit tests
(`tests/engine_unit_test.lua`) need nothing else; the server test is skipped when Cuberite is not downloaded.

The tests run the real Cuberite, headless: a server with one world and a plugin that uses the SDK through this
package, with `luna bridge serve` beside it. The plugin calls luna (`luna.std`, `luna.call`, `luna.async`), luna-side
code calls the server back through this package, and the plugin then stops the server by itself.

```sh
luna task engine     # downloads the pinned Cuberite into build/engine/ (once)
luna test
```

**Why a build number.** Cuberite publishes rolling builds: `download.cuberite.org` always answers with the latest
successful one, and the continuous integration (builds.cuberite.org) is not promised to keep old builds. `scripts/pin.lua` names build
#445's artifact by URL and records its sha256, so the test always runs the same server. `luna task engine` checks the
hash before it trusts anything and unpacks the archive with `@std.archive` (which cannot write outside its target)
into a new directory under `build/engine/`. If that build is ever removed from the CI, move the pin to a newer one
(URL and hash together). `scripts/pin.lua` pins one build per system (Linux, and macOS's `darwin-x86_64` job; an arm64 Mac
needs Rosetta). There is no Windows pin: Cuberite's Windows builds exist only as AppVeyor artifacts, which expire. Without
the download, or on a machine that cannot run it (Cuberite's Linux binary is glibc), the test is skipped with the reason.

Cuberite's Lua API has no sleep, so the package leaves the SDK's default waiting (the system's `sleep`) as it is.

The server runs offline (`Authenticate=0`) and the test joins it with a minimal Minecraft client written in Lua
(`tests/mc_client.lua`, protocol 340 = 1.12.2 over `@std.net`; no extra dependency). So `player_names`, `player_pos`,
`send_message`, `player_health`, `player_food`, `player_gamemode`, `player_world` and `kick_player` run against a real
player (the client then must be disconnected by the kick), `set_world_time`/`world_time` against the real clock, and
`console_command` by the output of a `say`. With nobody connected they answer `nil`/`false`, which is tested too. If
the client cannot connect or log in on a machine, the test prints a note and leaves out only the player part.

## License

MIT (see `LICENSE`).
