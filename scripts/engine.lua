-- `luna task engine`: downloads Cuberite (pinned in scripts/pin.lua by URL and sha256), checks the hash and unpacks
-- it into a new directory under build/engine/ (gitignored). The archive is unpacked by @std.archive, which cannot
-- write outside the directory. Nothing downloaded is trusted before its hash matches, and nothing is run from here.
package.path = "scripts/?.lua;" .. package.path
local archive = require("@std.archive")
local crypto = require("@std.crypto")
local env = require("@std.env")
local fs = require("@std.fs")
local http = require("@std.http.client")
local pin = require("pin")

local root = assert(env.cwd())
local target = root .. "/" .. pin.dir
local stamp = target .. "/ok"

if fs.read(stamp) == pin.sha256 .. "\n" and fs.is_file(target .. "/" .. pin.server .. "/Cuberite") then
  print(("%s %s is already in %s"):format(pin.name, pin.version, pin.dir))
  return
end

-- A new, empty directory of its own.
if fs.exists(target) then assert(fs.remove(target, { recursive = true })) end
assert(fs.mkdir(target, { parents = true }))

print("downloading " .. pin.url)
local response, message = http.fetch(pin.url, { timeout = 300 })
if not response then error("engine: " .. tostring(message), 0) end
if not response.ok then error(("engine: %s answered %d"):format(pin.url, response.status), 0) end
local data = assert(response:body())
local digest = crypto.hash("sha256", data)
if digest ~= pin.sha256 then
  assert(fs.remove(target, { recursive = true }))
  error(("engine: sha256 mismatch: expected %s, got %s"):format(pin.sha256, digest), 0)
end
assert(fs.write(target .. "/" .. pin.file, data))

assert(archive.extract(target .. "/" .. pin.file, target .. "/" .. pin.server))
if not fs.is_file(target .. "/" .. pin.server .. "/Cuberite") then
  error("engine: the archive has no Cuberite program", 0)
end
assert(fs.write(stamp, pin.sha256 .. "\n"))
print(("%s %s is ready in %s"):format(pin.name, pin.version, pin.dir))
