--[[ Tests for src/shared/PadLogic ]]

local PadLogic = require("../src/shared/PadLogic")

local function lcg(seed: number)
	local state = seed
	return function()
		state = (state * 1103515245 + 12345) % 2147483648
		return state / 2147483648
	end
end

return function(T)
	T.test("about a quarter miss out, never below the target", function()
		T.eq(PadLogic.padsFor(24, 12, 0.25), 18)
		T.eq(PadLogic.padsFor(13, 12, 0.25), 12)
		T.eq(PadLogic.padsFor(6, 1, 0.25), 4)
		T.eq(PadLogic.padsFor(2, 1, 0.25), 1)
		T.eq(PadLogic.padsFor(1, 1, 0.25), 1) -- solo test: one pad
		T.eq(PadLogic.padsFor(0, 1, 0.25), 0)
	end)

	T.test("chosen pads are distinct, sorted and the right number", function()
		local rand = lcg(5)
		for _ = 1, 30 do
			local picked = PadLogic.choosePads(16, 7, rand)
			T.eq(#picked, 7)
			for i = 2, #picked do
				T.expect(picked[i] > picked[i - 1], "sorted and distinct")
			end
			T.expect(picked[1] >= 1 and picked[#picked] <= 16, "in range")
		end
		T.eq(#PadLogic.choosePads(3, 10, rand), 3)
	end)

	T.test("standing on a pad", function()
		local top = Vector3.new(0, 0, 0)
		T.expect(PadLogic.onPad(top, 3, Vector3.new(1, 3, 1)), "on it")
		T.expect(not PadLogic.onPad(top, 3, Vector3.new(4, 3, 0)), "beside it")
		T.expect(not PadLogic.onPad(top, 3, Vector3.new(0, 12, 0)), "jumping way over it")
		T.expect(not PadLogic.onPad(top, 3, Vector3.new(0, -4, 0)), "below it")
	end)

	T.test("claims: closest wins, one pad each, holders keep theirs", function()
		local pads = { Vector3.new(0, 0, 0), Vector3.new(10, 0, 0) }
		local order = { "a", "b", "c" }
		local positions = {
			a = Vector3.new(1.5, 3, 0),
			b = Vector3.new(0.5, 3, 0),
			c = Vector3.new(30, 3, 0),
		}
		local owners = PadLogic.claim(pads, {}, order, positions, 3)
		T.eq(owners[1], "b")
		T.eq(owners[2], nil)
		-- b holds on even when a gets closer.
		positions.a = Vector3.new(0, 3, 0)
		positions.b = Vector3.new(2, 3, 0)
		owners = PadLogic.claim(pads, owners, order, positions, 3)
		T.eq(owners[1], "b")
		-- b steps off: a takes it.
		positions.b = Vector3.new(6, 3, 0)
		owners = PadLogic.claim(pads, owners, order, positions, 3)
		T.eq(owners[1], "a")
		-- Someone can't hold two pads at once.
		local twoPads = { Vector3.new(0, 0, 0), Vector3.new(4, 0, 0) }
		local only = PadLogic.claim(twoPads, {}, { "a" }, { a = Vector3.new(2, 3, 0) }, 3)
		local held = 0
		for _ in only do
			held += 1
		end
		T.eq(held, 1)
	end)

	T.test("knock-outs: farthest first, capped", function()
		local pads = { Vector3.new(0, 0, 0) }
		local order = { "a", "b", "c", "d" }
		local positions = {
			a = Vector3.new(0, 3, 0),
			b = Vector3.new(5, 3, 0),
			c = Vector3.new(20, 3, 0),
			d = Vector3.new(10, 3, 0),
		}
		local owners = { [1] = "a" }
		local all = PadLogic.knockOuts(order, owners, positions, pads, 10)
		T.eq(#all, 3)
		T.eq(all[1], "c")
		T.eq(all[2], "d")
		T.eq(all[3], "b")
		local capped = PadLogic.knockOuts(order, owners, positions, pads, 1)
		T.eq(#capped, 1)
		T.eq(capped[1], "c")
		T.eq(#PadLogic.knockOuts(order, owners, positions, pads, 0), 0)
	end)

	T.test("HUD text", function()
		T.eq(PadLogic.counterText("grab", 9, 7), "PADS 7  ·  PLAYERS 9")
		T.eq(PadLogic.counterText("roam", 9, 7), "ALIVE 9")
		T.expect(string.find(PadLogic.hintText("grab", false), "GRAB") ~= nil, "grab hint")
	end)
end
