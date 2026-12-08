-- The engine side without a server: `install()` against fakes of `luna` and of Cuberite's `cRoot`, so each exposed
-- function is checked on its own (the real server is tests/engine_test.lua).
local test = require("@std.test")

---Loads src/cuberite_bridge/engine.lua with a fake `luna` that records what is exposed.
local function load_engine()
  local exposed = {}
  local luna = { expose = function(name, fn) exposed[name] = fn end }
  local chunk = assert(loadfile("src/cuberite_bridge/engine.lua"))
  return chunk(luna), exposed
end

local function fake_player(name, x, y, z)
  local player = { name = name, messages = {}, kicked = nil }
  function player:GetName() return self.name end

  function player:GetPosX() return x end

  function player:GetPosY() return y end

  function player:GetPosZ() return z end

  function player:GetHealth() return 17 end

  function player:GetFoodLevel() return 12 end

  function player:GetEffectiveGameMode() return 1 end

  function player:GetWorld() return { GetName = function() return "nether" end } end

  function player:SendMessageInfo(text) self.messages[#self.messages + 1] = text end

  function player:GetClientHandle()
    local owner = self
    return { Kick = function(_, reason) owner.kicked = reason end }
  end

  return player
end

local function fake_api()
  local ana = fake_player("ana", 1, 64, -3)
  local world = { name = "world", time = 100 }
  function world:GetName() return self.name end

  function world:GetTimeOfDay() return self.time end

  function world:SetTimeOfDay(time) self.time = time end

  local nether = { name = "nether", time = 5 }
  nether.GetName, nether.GetTimeOfDay, nether.SetTimeOfDay = world.GetName, world.GetTimeOfDay, world.SetTimeOfDay
  local root = { chat = {}, commands = {}, players = { ana }, worlds = { world, nether } }
  function root:BroadcastChat(text) self.chat[#self.chat + 1] = text end

  function root:ForEachPlayer(fn) for _, p in ipairs(self.players) do fn(p) end end

  function root:ForEachWorld(fn) for _, w in ipairs(self.worlds) do fn(w) end end

  function root:FindAndDoWithPlayer(name, fn)
    for _, p in ipairs(self.players) do
      if p.name:lower():find(name:lower(), 1, true) == 1 then return fn(p) end
    end
  end

  function root:GetDefaultWorld() return world end

  function root:GetWorld(name)
    for _, w in ipairs(self.worlds) do if w.name == name then return w end end
  end

  function root:QueueExecuteConsoleCommand(command) self.commands[#self.commands + 1] = command end

  local logged = {}
  return { cRoot = { Get = function() return root end }, LOG = function(text) logged[#logged + 1] = text end },
    root, ana, logged
end

test("install offers every function and returns their names", function()
  local engine, exposed = load_engine()
  local api = fake_api()
  local offered = engine.install(api)
  test.eq(#offered, 15)
  for _, name in ipairs(offered) do test.ok(exposed[name], name) end
  test.ok(exposed["cuberite.world_time"])
end)

test("the original functions", function()
  local engine, exposed = load_engine()
  local api, root, ana, logged = fake_api()
  engine.install(api)
  exposed["cuberite.log"]("hi")
  test.eq(logged[1], "hi")
  exposed["cuberite.broadcast_chat"]("all")
  test.eq(root.chat[1], "all")
  test.eq(exposed["cuberite.player_names"]()[1], "ana")
  local x, y, z = exposed["cuberite.player_pos"]("ana")
  test.eq({ x, y, z }, { 1, 64, -3 })
  test.eq(exposed["cuberite.player_pos"]("nobody"), nil)
  test.eq(exposed["cuberite.send_message"]("ana", "yo"), true)
  test.eq(ana.messages[1], "yo")
  test.eq(exposed["cuberite.send_message"]("nobody", "yo"), false)
  test.eq(exposed["cuberite.world_name"](), "world")
end)

test("player queries and kick", function()
  local engine, exposed = load_engine()
  local api, _, ana = fake_api()
  engine.install(api)
  test.eq(exposed["cuberite.player_health"]("ana"), 17)
  test.eq(exposed["cuberite.player_food"]("ana"), 12)
  test.eq(exposed["cuberite.player_gamemode"]("ana"), 1)
  test.eq(exposed["cuberite.player_world"]("ana"), "nether")
  test.eq(exposed["cuberite.player_health"]("nobody"), nil)
  test.eq(exposed["cuberite.player_world"]("nobody"), nil)
  test.eq(exposed["cuberite.kick_player"]("nobody", "bye"), false)
  test.eq(exposed["cuberite.kick_player"]("ana", "bye"), true)
  test.eq(ana.kicked, "bye")
end)

test("worlds and the console", function()
  local engine, exposed = load_engine()
  local api, root = fake_api()
  engine.install(api)
  test.eq(exposed["cuberite.world_names"](), { "world", "nether" })
  test.eq(exposed["cuberite.world_time"](), 100)
  test.eq(exposed["cuberite.world_time"]("nether"), 5)
  test.eq(exposed["cuberite.world_time"]("nowhere"), nil)
  test.eq(exposed["cuberite.set_world_time"](6000), true)
  test.eq(exposed["cuberite.world_time"](), 6000)
  test.eq(exposed["cuberite.set_world_time"](1, "nether"), true)
  test.eq(exposed["cuberite.world_time"]("nether"), 1)
  test.eq(exposed["cuberite.set_world_time"](1, "nowhere"), false)
  exposed["cuberite.console_command"]("save-all")
  test.eq(root.commands[1], "save-all")
end)
