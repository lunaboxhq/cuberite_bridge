-- A minimal Minecraft client for the server test: offline login (the server runs with Authenticate=0), protocol 340
-- (Java 1.12.2, which Cuberite serves), then it answers keep-alives until the server ends the connection.
-- Compressed packets (chunks, usually) are skipped by their length: only small ones are read, and those are sent
-- uncompressed (a data length of 0).
local net = require("@std.net")
local time = require("@std.time")

local M = {}

local PROTOCOL = 340

local function varint(n)
  local out = {}
  repeat
    local byte = n % 128
    n = math.floor(n / 128)
    if n > 0 then byte = byte + 128 end
    out[#out + 1] = string.char(byte)
  until n == 0
  return table.concat(out)
end

local function mcstring(text) return varint(#text) .. text end

---Reads a varint from the connection. Nil, reason at the end or on a timeout.
local function read_varint(conn, timeout)
  local value, shift = 0, 0
  while true do
    local byte, err, code = conn:read_exact(1, { timeout = timeout })
    if not byte then return nil, err, code end
    local b = byte:byte()
    value = value + (b % 128) * 2 ^ shift
    if b < 0x80 then return value end
    shift = shift + 7
    if shift > 35 then return nil, "varint too long", "invalid" end
  end
end

---Reads one varint of `data` at `pos`; returns it (-1 when the data ends) and the next position.
local function parse_varint(data, pos)
  local value, shift = 0, 0
  while true do
    local b = data:byte(pos)
    if not b then return -1, pos end
    pos = pos + 1
    value = value + (b % 128) * 2 ^ shift
    if b < 0x80 then return value, pos end
    shift = shift + 7
  end
end

local function send(conn, compressed, id, payload)
  local body = varint(id) .. payload
  if compressed then body = varint(0) .. body end
  return conn:write(varint(#body) .. body)
end

---Connects to `port`, retrying until `deadline` (the server may still be starting). Nil, reason when it cannot.
local function connect(port, deadline)
  while time.monotonic() < deadline do
    local conn = net.tcp.connect("127.0.0.1", port, { timeout = 2 })
    if conn then return conn end
    time.sleep(0.25)
  end
  return nil, "the server did not accept connections"
end

---Logs in as `name` and stays connected, answering keep-alives, until the server closes the connection or `seconds`
---pass. Returns a table: `joined` (login succeeded), `join_game` (the world was entered), `ended` ("closed",
---"disconnect" with `reason`, or "timeout"), or nil, reason when the connection or the login did not work.
---@param port integer
---@param name string
---@param seconds number
---@return table|nil, string?
function M.run(port, name, seconds)
  local deadline = time.monotonic() + seconds
  local conn, why = connect(port, deadline)
  if not conn then return nil, why end
  local result = { joined = false, join_game = false }
  local compressed, playing = false, false
  assert(send(conn, false, 0,
    varint(PROTOCOL) .. mcstring("127.0.0.1") .. string.char(math.floor(port / 256), port % 256) .. varint(2)))
  assert(send(conn, false, 0, mcstring(name)))
  while time.monotonic() < deadline do
    local length, _, code = read_varint(conn, 1)
    if not length then
      if code ~= "timeout" then
        conn:close()
        result.ended = "closed"
        return result
      end
    else
      local body, rerr = conn:read_exact(length, { timeout = 10 })
      if not body then
        conn:close()
        if result.joined then
          result.ended = "closed"
          return result
        end
        return nil, rerr
      end
      local pos = 1
      local small = true
      if compressed then
        local data_length
        data_length, pos = parse_varint(body, pos)
        small = data_length == 0
      end
      if small then
        local id
        id, pos = parse_varint(body, pos)
        if not playing then
          if id == 0 then -- login disconnect
            conn:close()
            return nil, "login refused: " .. body:sub(pos)
          elseif id == 3 then -- set compression
            compressed = true
          elseif id == 2 then -- login success
            playing = true
            result.joined = true
          end
        elseif id == 0x1f then -- keep alive: answer with the same id
          send(conn, compressed, 0x0b, body:sub(pos, pos + 7))
        elseif id == 0x23 then
          result.join_game = true
        elseif id == 0x1a then -- disconnect
          result.ended = "disconnect"
          result.reason = body:sub(pos)
          conn:close()
          return result
        end
      end
    end
  end
  conn:close()
  result.ended = "timeout"
  return result
end

return M
