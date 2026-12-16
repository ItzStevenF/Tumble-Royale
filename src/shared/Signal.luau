--!strict
--[[
	Signal
	======
	Minimal event object for module-to-module communication on one machine.
	(Use Remotes for server <-> client.)

		local changed = Signal.new()
		local conn = changed:Connect(function(a, b) print(a, b) end)
		changed:Fire(1, 2)
		conn:Disconnect()
]]

export type Connection = { Disconnect: (self: Connection) -> (), Connected: boolean }

export type Signal = {
	Connect: (self: Signal, fn: (...any) -> ()) -> Connection,
	Once: (self: Signal, fn: (...any) -> ()) -> Connection,
	Fire: (self: Signal, ...any) -> (),
	DisconnectAll: (self: Signal) -> (),
}

local Signal = {}
Signal.__index = Signal

function Signal.new(): Signal
	local self = setmetatable({ _handlers = {} :: { any } }, Signal)
	return (self :: any) :: Signal
end

function Signal.Connect(self: any, fn: (...any) -> ()): Connection
	local connection = { Connected = true, _fn = fn }
	function connection.Disconnect(c: any)
		c.Connected = false
		local list = self._handlers
		local index = table.find(list, c)
		if index then
			table.remove(list, index)
		end
	end
	table.insert(self._handlers, connection)
	return connection :: any
end

function Signal.Once(self: any, fn: (...any) -> ()): Connection
	local connection
	connection = Signal.Connect(self, function(...)
		connection:Disconnect()
		fn(...)
	end)
	return connection
end

function Signal.Fire(self: any, ...: any)
	-- Copy so handlers can disconnect while firing.
	for _, connection in table.clone(self._handlers) do
		if connection.Connected then
			task.spawn(connection._fn, ...)
		end
	end
end

function Signal.DisconnectAll(self: any)
	for _, connection in self._handlers do
		connection.Connected = false
	end
	table.clear(self._handlers)
end

return Signal
