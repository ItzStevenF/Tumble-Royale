--[[
	Runs every *.spec.luau in this folder with Lune.
	From the repo root:  lune run tests/run
	Exit code is 1 if any test fails (so CI can use it).

	Shared game modules use Roblox datatypes (Vector3, CFrame...) as
	globals, like they are inside Roblox. Lune doesn't have those globals,
	so this runner loads each module itself with them injected, and gives
	every loaded chunk a `require` that resolves paths relative to the file.
]]

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local cache: { [string]: any } = {}

local function normalize(path: string): string
	local parts = {}
	for segment in string.gmatch(path, "[^/]+") do
		if segment == ".." then
			table.remove(parts)
		elseif segment ~= "." then
			table.insert(parts, segment)
		end
	end
	return table.concat(parts, "/")
end

local function dirname(path: string): string
	return string.match(path, "^(.*)/[^/]*$") or "."
end

local loadFile

local function makeRequire(fromFile: string)
	return function(target: string)
		local resolved = normalize(dirname(fromFile) .. "/" .. target)
		return loadFile(resolved)
	end
end

function loadFile(path: string): any
	local file = path
	if not fs.isFile(file) then
		file = path .. ".luau"
	end
	if cache[file] ~= nil then
		return cache[file]
	end
	local source = fs.readFile(file)
	local chunk = luau.load(source, {
		debugName = file,
		environment = {
			Vector3 = roblox.Vector3,
			CFrame = roblox.CFrame,
			Color3 = roblox.Color3,
			require = makeRequire(file),
		},
	})
	local result = chunk()
	cache[file] = result
	return result
end

local TestKit = loadFile("tests/TestKit")

local specs = {}
for _, name in fs.readDir("tests") do
	if string.sub(name, -10) == ".spec.luau" then
		table.insert(specs, name)
	end
end
table.sort(specs)

for _, name in specs do
	print("Running " .. name)
	local spec = loadFile("tests/" .. name)
	spec(TestKit)
end

local r = TestKit.results()
for _, failure in r.failures do
	print("FAIL  " .. failure)
end
print(string.format("\n%d passed, %d failed", r.passed, r.failed))
process.exit(if r.failed > 0 then 1 else 0)
