--[[
	TestKit: a tiny test runner for Lune (no dependencies).
	Run all tests from the repo root:   lune run tests/run
]]

local TestKit = {}

local results = { passed = 0, failed = 0, failures = {} :: { string } }

function TestKit.test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		results.passed += 1
	else
		results.failed += 1
		table.insert(results.failures, name .. ": " .. tostring(err))
	end
end

function TestKit.expect(cond: any, message: string?)
	if not cond then
		error(message or "expectation failed", 2)
	end
end

function TestKit.near(a: number, b: number, eps: number?, message: string?)
	if math.abs(a - b) > (eps or 1e-6) then
		error(string.format("%s: expected %.5f, got %.5f", message or "near", b, a), 2)
	end
end

function TestKit.eq(a: any, b: any, message: string?)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", message or "eq", tostring(b), tostring(a)), 2)
	end
end

function TestKit.results()
	return results
end

return TestKit
