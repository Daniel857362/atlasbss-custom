local GuiService = game:GetService("GuiService")
local source, loader, atlas, retries, place_id, link, fallback = ...
local env = getgenv()
local queue = env.queue_on_teleport or env.queueonteleport or env.queueteleport
while not game:IsLoaded() do
	task.wait(1)
	local ok, code = pcall(function()
		return GuiService:GetErrorCode().Value
	end)
	if ok and type(code) == "number" and code >= 512 and code < 768 and not game:IsLoaded() then
		task.wait(5)
		if game:IsLoaded() then
			break
		end
		local params = { placeId = place_id }
		if retries > 0 and code ~= 524 then
			params.linkCode = link
			queue(loader:format(source, loader, atlas, retries - 1, place_id, link, tostring(fallback)))
		elseif fallback then
			queue(atlas)
		else
			warn("Atlas: VIP unavailable. Public fallback disabled.")
			return
		end
		game:GetService("ExperienceService"):LaunchExperience(params)
		return
	end
end
loadstring(atlas)()
