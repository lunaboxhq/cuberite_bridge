-- cuberite_bridge against the real Cuberite: a server runs with a plugin that uses the SDK through this package,
-- with `luna bridge serve` beside it, and calls go both ways; the plugin then stops the server itself.
-- `luna task engine` downloads the pinned Cuberite first (scripts/pin.lua); without it, or when it cannot start
-- here, the test is skipped with the reason.
package.path = "scripts/?.lua;tests/?.lua;" .. package.path
local env = require("@std.env")
local client = require("mc_client")
local fs = require("@std.fs")
local net = require("@std.net")
local pin = require("pin")
local process = require("@std.process")
local test = require("@std.test")
local time = require("@std.time")

local root = assert(env.cwd())
local luna = assert(env.executable())
local system = pin.systems[env.os]
local server = system and root .. "/" .. system.dir .. "/" .. pin.server

---Why Cuberite cannot run here, or nil.
local function unavailable()
  if not system then return "no Cuberite is pinned for " .. env.os end
  if not fs.is_file(server .. "/Cuberite") then
    return "Cuberite " .. system.version .. " is not downloaded: run `luna task engine`"
  end
  if env.os == "linux" and not fs.is_file("/lib64/ld-linux-x86-64.so.2") then
    return "Cuberite is a glibc program and this machine has no /lib64/ld-linux-x86-64.so.2"
  end
  if env.os == "macos" and env.arch ~= "amd64" and not fs.is_file("/Library/Apple/usr/share/rosetta/rosetta") then
    return "Cuberite's macOS build is x86_64 and this Mac has no Rosetta"
  end
end

-- One world and no web admin; the game port is a free one, so a server that is running here does not matter.
local SETTINGS = [[
[Server]
Ports=%d
MaxPlayers=2

[Authentication]
Authenticate=0

[Worlds]
DefaultWorld=world

[WorldPaths]
world=world

[Plugins]
BridgeTest=1

[DeadlockDetect]
Enabled=0
]]

---A port nobody listens on.
local function free_port()
  local probe = assert(net.tcp.listen("127.0.0.1", 0))
  local _, port = probe:address()
  probe:close()
  return port
end

local WEBADMIN = "[WebAdmin]\nEnabled=0\n"

-- The plugin: the SDK through the bridge package, in both directions, then it stops the server.
local PLUGIN = [[
package.path = "./?/init.lua;" .. package.path
local luna
local ticks = 0

local function say(name, ...)
  local parts = { "@", name }
  for index = 1, select("#", ...) do parts[#parts + 1] = tostring((select(index, ...))) end
  LOG(table.concat(parts, "\t"))
end

local function check()
  luna = require("luna")
  luna.config{ server = "attach", timeout = 30 }
  local bridge = luna.use("github.com/lunaboxhq/cuberite_bridge/cuberite_bridge")
  local offered = bridge.install()
  table.sort(offered)
  say("offered", table.concat(offered, ","))
  -- plugin -> luna: @std through the SDK
  say("json", luna.std.json.encode({ a = 1 }))
  say("trim", luna.std.text.trim("  hi  "))
  -- luna -> server: luna-side code calls Cuberite through require("cuberite_bridge")
  say("world", luna.call("ui.world"))
  say("log", luna.call("ui.log", "hello from luna"))
  say("names", luna.call("ui.names"))
  say("pos", luna.call("ui.pos", "nobody"))
  say("tell", luna.call("ui.tell", "nobody", "hi"))
  say("shout", luna.call("ui.shout", "listen"))
  say("health", luna.call("ui.health", "nobody"))
  say("worlds", luna.call("ui.worlds"))
  say("time", type(luna.call("ui.time")))
  local job = luna.async("ui.world")
  while not job:done() do luna.update() end
  say("async", job:result())
  -- the world's clock and the console, with the real server
  say("set_time", luna.call("ui.set_time", 6000))
  say("time_after", luna.call("ui.time"))
  say("set_time_unknown", luna.call("ui.set_time_in", 100, "no such world"))
  say("console", luna.call("ui.console", "say marker-from-console"))
end

-- The functions of a player, once the test's client is in the world (it may not be: Minecraft clients do not join
-- everywhere); the plugin waits for it a while, and then the test only ends.
local function player_checks()
  say("p_names", luna.call("ui.names")[1])
  say("p_health", luna.call("ui.player_health", "Bot"))
  say("p_food", luna.call("ui.player_food", "Bot"))
  say("p_gamemode", luna.call("ui.player_gamemode", "Bot"))
  say("p_world", luna.call("ui.player_world", "Bot"))
  say("p_tell", luna.call("ui.tell", "Bot", "hello player"))
  say("p_pos", luna.call("ui.pos_is_number", "Bot"))
  say("p_kick", luna.call("ui.kick", "Bot", "bye from test"))
end

local function online()
  local count = 0
  cRoot:Get():ForEachPlayer(function() count = count + 1 end)
  return count
end

function Initialize(Plugin)
  Plugin:SetName("BridgeTest")
  Plugin:SetVersion(1)
  local phase, waited, joined = "start", 0, 0
  cPluginManager.AddHook(cPluginManager.HOOK_TICK, function()
    ticks = ticks + 1
    if phase == "start" and ticks == 5 then
      local ok, err = pcall(check)
      say("done", ok, err)
      phase = ok and "wait_player" or "stop"
    elseif phase == "wait_player" then
      waited = waited + 1
      -- a second after it joined, so the client handle is settled (a kick in the tick of the join is not honoured)
      if online() > 0 then joined = joined + 1 end
      if joined > 20 then
        local ok, err = pcall(player_checks)
        say("player_done", ok, err)
        phase, waited = ok and "wait_gone" or "stop", 0
      elseif waited > 20 * 60 then
        say("player_done", "none")
        phase = "stop"
      end
    elseif phase == "wait_gone" then
      waited = waited + 1
      if online() == 0 then
        say("gone", "true")
        phase = "stop"
      elseif waited > 20 * 10 then
        say("gone", "false")
        phase = "stop"
      end
    end
    if phase == "stop" then
      phase = "stopped"
      pcall(function() luna.close() end)
      cRoot:Get():QueueExecuteConsoleCommand("stop")
    end
  end)
  return true
end
]]

-- What the host runs for the server: luna-side code written against the package's annotations.
local UI = [[
local cuberite = require("cuberite_bridge")
local M = {}
function M.world() return cuberite.world_name() end
function M.log(text) cuberite.log(text) return true end
function M.names() return cuberite.player_names() end
function M.pos(name) local x, y, z = cuberite.player_pos(name) return x == nil and y == nil and z == nil end
function M.tell(name, text) return cuberite.send_message(name, text) end
function M.health(name) return cuberite.player_health(name) == nil end
function M.worlds() return cuberite.world_names() end
function M.time() return cuberite.world_time() end
function M.set_time(time) return cuberite.set_world_time(time) end
function M.set_time_in(time, world) return cuberite.set_world_time(time, world) end
function M.console(command) cuberite.console_command(command) return true end
function M.player_health(name) return (cuberite.player_health(name)) end
function M.player_food(name) return (cuberite.player_food(name)) end
function M.player_gamemode(name) return (cuberite.player_gamemode(name)) end
function M.player_world(name) return (cuberite.player_world(name)) end
function M.pos_is_number(name) return type(cuberite.player_pos(name)) == "number" end
function M.kick(name, reason) return cuberite.kick_player(name, reason) end
function M.shout(text) cuberite.broadcast_chat(text) return true end
return M
]]

---Waits until `fn()` is true, for up to `seconds`.
local function wait(fn, what, seconds)
  local deadline = time.monotonic() + seconds
  while time.monotonic() < deadline do
    local value = fn()
    if value then return value end
    time.sleep(0.05)
  end
  error("timed out waiting for " .. what)
end

local function write(path, text) assert(fs.write(path, text, { parents = true })) end

local function run_server()
  local port = free_port()
  local project = assert(fs.realpath(assert(fs.temp_dir({ prefix = "cuberite_bridge-" }))))
  local base = {
    LUNA_CACHE_DIR = project .. "/cache",
    HOME = project .. "/home",
    LUNA_LANG = "en",
  }
  -- (the host's directory is under the cache, `<cache>/run`)
  assert(fs.mkdir(project .. "/cache", { parents = true }))
  -- the server's directory is the bridge's project: the SDK, Luna.toml and bridge/ sit beside Cuberite
  assert(fs.copy(server, project .. "/server", { recursive = true }))
  local work = project .. "/server"
  local init = assert(process.run({ luna, "bridge", "init", work }, { clear_env = true, env = base, timeout = 60 }))
  assert(init.ok, init.stderr)
  -- the package, laid out as `luna bridge add` leaves it: the luna side as a module, the engine side in the mirror
  write(work .. "/bridge/cuberite_bridge.lua", assert(fs.read(root .. "/src/cuberite_bridge.lua")))
  write(work .. "/.luna/deps/github.com%2Flunaboxhq%2Fcuberite_bridge/cuberite_bridge/engine.lua",
    assert(fs.read(root .. "/src/cuberite_bridge/engine.lua")))
  write(work .. "/bridge/ui.lua", UI)
  write(work .. "/settings.ini", SETTINGS:format(port))
  write(work .. "/webadmin.ini", WEBADMIN)
  write(work .. "/Plugins/BridgeTest/main.lua", PLUGIN)
  local host = assert(process.spawn({ luna, "bridge", "serve" }, {
    cwd = work, clear_env = true, env = base, stdin = "null", stdout = "pipe", stderr = "stdout", group = true,
  }))
  local ok, result = pcall(function()
    wait(function()
      for _, name in ipairs(fs.list(project .. "/cache/run") or {}) do
        if fs.exists(project .. "/cache/run/" .. name .. "/token") then return true end
      end
    end, "the host to serve", 30)
    -- stdin stays open: the console of a server that reads an end of file stops it
    local server_child = assert(process.spawn({ work .. "/Cuberite" }, {
      cwd = work, clear_env = true, env = base, stdin = "pipe", stdout = "capture", stderr = "stdout", group = true,
    }))
    local _, session, why = pcall(client.run, port, "Bot", 60)
    local finished = server_child:wait(150)
    if not finished then
      server_child:kill("KILL")
      error("Cuberite did not stop within 150 s")
    end
    return { finished = finished, session = session, why = why }
  end)
  pcall(function() host:kill("KILL") end)
  pcall(function() host:wait() end)
  assert(fs.remove(project, { recursive = true }))
  if not ok then error(result, 0) end
  return result
end

local reason = unavailable()
if reason then
  test.skip("Cuberite runs the bridge package, both ways (skipped: " .. reason .. ")")
else
  test("Cuberite runs the bridge package, both ways", function()
    local run = run_server()
    local result = run.finished
    local output = result.stdout .. result.stderr
    local seen = {}
    for line in output:gmatch("[^\n]+") do
      local name, value = line:match("@\t([^\t]+)\t?(.*)$")
      if name then seen[name] = value end
    end
    test.ok(seen.done, output)
    test.eq(seen.done, "true\tnil", output)
    test.eq(result.code, 0, output)
    test.ok(seen.offered:find("cuberite.world_name", 1, true), output)
    test.eq(seen.json, '{"a":1}')
    test.eq(seen.trim, "hi")
    test.eq(seen.world, "world")
    test.eq(seen.log, "true")
    test.ok(output:find("hello from luna", 1, true), output)
    test.ok(seen.names:find("^table"), seen.names)
    test.eq(seen.pos, "true")
    test.eq(seen.tell, "false")
    test.eq(seen.shout, "true")
    test.eq(seen.health, "true")
    test.ok(seen.worlds:find("^table"), seen.worlds)
    test.eq(seen.time, "number")
    test.eq(seen.async, "world")
    -- the clock and the console
    test.eq(seen.set_time, "true")
    local after = tonumber(seen.time_after)
    test.ok(after and after >= 6000 and after < 6000 + 400, "time after set_world_time: " .. tostring(seen.time_after))
    test.eq(seen.set_time_unknown, "false")
    test.ok(output:find("marker-from-console", 1, true), output)
    -- the players' functions, with a client that logs in offline
    local session = run.session
    if not session then
      -- the client could not connect or log in at all: say so and leave the player part out
      print("note: the players' functions were not tested, the test client could not log in: " .. tostring(run.why))
      return
    end
    test.ok(session.joined and session.join_game, "the test client logged in but did not enter the world")
    test.eq(seen.player_done, "true\tnil", output)
    test.eq(seen.p_names, "Bot")
    test.eq(seen.p_health, "20")
    test.eq(seen.p_food, "20")
    test.ok(seen.p_gamemode:find("^%d+$"), seen.p_gamemode)
    test.eq(seen.p_world, "world")
    test.eq(seen.p_tell, "true")
    test.eq(seen.p_pos, "true")
    test.eq(seen.p_kick, "true")
    test.eq(session.ended, "disconnect", "the client was not told: " .. tostring(session.ended))
    test.eq(seen.gone, "true", output)
    test.ok(session.ended == "disconnect" or session.ended == "closed", tostring(session.ended))
  end)
end
