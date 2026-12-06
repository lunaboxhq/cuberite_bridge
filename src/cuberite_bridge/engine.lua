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
  local function root() return api.cRoot:Get() end

  luna.expose("cuberite.log", function(text) api.LOG(tostring(text)) end)
  luna.expose("cuberite.broadcast_chat", function(text) root():BroadcastChat(tostring(text)) end)
  luna.expose("cuberite.player_names", function()
    local names = {}
    root():ForEachPlayer(function(player)
      names[#names + 1] = player:GetName()
    end)
    return names
  end)
  luna.expose("cuberite.player_pos", function(name)
    local x, y, z
    root():FindAndDoWithPlayer(name, function(player)
      x, y, z = player:GetPosX(), player:GetPosY(), player:GetPosZ()
      return true
    end)
    return x, y, z
  end)
  luna.expose("cuberite.send_message", function(name, text)
    local sent = false
    root():FindAndDoWithPlayer(name, function(player)
      player:SendMessageInfo(tostring(text))
      sent = true
      return true
    end)
    return sent
  end)
  luna.expose("cuberite.world_name", function() return root():GetDefaultWorld():GetName() end)
  return { "cuberite.log", "cuberite.broadcast_chat", "cuberite.player_names", "cuberite.player_pos",
    "cuberite.send_message", "cuberite.world_name" }
end

return M
