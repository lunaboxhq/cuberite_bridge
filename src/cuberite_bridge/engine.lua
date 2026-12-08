-- cuberite_bridge's engine side: runs inside Cuberite (Lua 5.1), loaded by
-- `luna.use("github.com/lunaboxhq/cuberite_bridge/cuberite_bridge")`. `install()` offers the server's API to the luna
-- side through `luna.expose`, so luna-side code calls `require("cuberite_bridge").player_pos("ana")`
-- (see src/cuberite_bridge.lua). Call it in the plugin's Initialize, and `luna.update()` from a tick hook.
local luna = ...

local M = {}

--- Offers the server's API to the luna side. Returns the names offered.
---@param api? table the table holding `cRoot` and `LOG` (default: the global table)
---@return string[]
function M.install(api)
  api = api or _G
  local offered = {}

  local function root() return api.cRoot:Get() end

  ---Offers `fn` as `cuberite.<name>`.
  local function expose(name, fn)
    local full = "cuberite." .. name
    luna.expose(full, fn)
    offered[#offered + 1] = full
  end

  ---Runs `fn(player)` on the player called `name` (a case-insensitive prefix match, as Cuberite finds players).
  ---Returns whatever `fn` returns, or nil when nobody is online by that name.
  local function with_player(name, fn)
    local found = false
    local a, b, c
    root():FindAndDoWithPlayer(name, function(player)
      found = true
      a, b, c = fn(player)
      return true
    end)
    if found then return a, b, c end
  end

  ---The world called `name`, or the default world when `name` is nil. Nil when there is no such world.
  local function find_world(name)
    if name == nil then return root():GetDefaultWorld() end
    return root():GetWorld(tostring(name))
  end

  expose("log", function(text) api.LOG(tostring(text)) end)
  expose("broadcast_chat", function(text) root():BroadcastChat(tostring(text)) end)
  expose("player_names", function()
    local names = {}
    root():ForEachPlayer(function(player)
      names[#names + 1] = player:GetName()
    end)
    return names
  end)
  expose("player_pos", function(name)
    return with_player(name, function(player) return player:GetPosX(), player:GetPosY(), player:GetPosZ() end)
  end)
  expose("send_message", function(name, text)
    return with_player(name, function(player)
      player:SendMessageInfo(tostring(text))
      return true
    end) or false
  end)
  expose("world_name", function() return root():GetDefaultWorld():GetName() end)

  expose("player_health", function(name)
    return with_player(name, function(player) return player:GetHealth() end)
  end)
  expose("player_food", function(name)
    return with_player(name, function(player) return player:GetFoodLevel() end)
  end)
  expose("player_gamemode", function(name)
    return with_player(name, function(player) return player:GetEffectiveGameMode() end)
  end)
  expose("player_world", function(name)
    return with_player(name, function(player) return player:GetWorld():GetName() end)
  end)
  expose("kick_player", function(name, reason)
    return with_player(name, function(player)
      player:GetClientHandle():Kick(tostring(reason))
      return true
    end) or false
  end)

  expose("world_names", function()
    local names = {}
    root():ForEachWorld(function(world)
      names[#names + 1] = world:GetName()
    end)
    return names
  end)
  expose("world_time", function(world_name)
    local world = find_world(world_name)
    if world then return world:GetTimeOfDay() end
  end)
  expose("set_world_time", function(time, world_name)
    local world = find_world(world_name)
    if not world then return false end
    world:SetTimeOfDay(time)
    return true
  end)

  expose("console_command", function(command) root():QueueExecuteConsoleCommand(tostring(command)) end)
  return offered
end

return M
