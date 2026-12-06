# cuberite_bridge

[Cuberite](https://cuberite.org) for luna: a **bridge package** for `luna bridge`. A Cuberite plugin keeps its own Lua
(5.1) and reaches luna's `@std` (JSON, SQLite, HTTP…) through luna's SDK. This package adds the other direction:
luna-side code calls the server's API (chat, players, the world) with annotations, so the editor completes it.

Tested against **Cuberite Linux x86_64 build #445** (7 August 2025), headless.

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

What is offered: `log`, `broadcast_chat`, `player_names`, `player_pos`, `send_message` and `world_name`.
`install(api)` takes the table that holds `cRoot` and `LOG` (the global table by default) and returns the names it
offered. Luna's `luna.expose` is the way to add more of the server's API in your own plugin.

## Layout

| File | What |
|---|---|
| `src/cuberite_bridge.lua` | the luna side: LuaLS annotations of the API, `require("cuberite_bridge")` |
| `src/cuberite_bridge/engine.lua` | the engine side: `luna.expose` of the server's functions, loaded by `luna.use` |

That is the contract of a bridge package (luna's `internals/specs/luna-bridge.md`): the engine side of a module `m` is
`m/engine.lua`.

## Tests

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
(URL and hash together). Without the download, or on a machine that cannot run it (Cuberite's binary is glibc), the
test is skipped with the reason.

The players' functions are tested with nobody connected (no Minecraft client joins a headless test): the answers for
a player that is not online (`nil` position, `false` for a message).

## License

MPL-2.0.
