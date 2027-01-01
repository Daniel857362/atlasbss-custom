const list: { [string]: RBXScriptConnection? } = {}

const function Add(name: string, listener: RBXScriptConnection)
	const old = list[name]
	list[name] = listener

	if old then
		pcall(old.Disconnect, old)
	end
end

const function Get(name: string): RBXScriptConnection?
	return list[name]
end

const function Disconnect(name: string)
	const listener = list[name]
	if listener then
		pcall(listener.Disconnect, listener)
		list[name] = nil
	end
end

const function DisconnectAll()
	for name in list do
		Disconnect(name)
	end
end

local registry = require("@s/features/lag_registry")
registry.register("links", "connections", 0, 512, function()
	return registry.count(list)
end, function(_, _, limit)
	local n = 0
	for key, c in list do
		if c.Connected == false then
			Disconnect(key)
			n += 1
			if n >= limit then
				break
			end
		end
	end
	return n
end)
return {
	Add = Add,
	Get = Get,
	Disconnect = Disconnect,
	DisconnectAll = DisconnectAll,
}
