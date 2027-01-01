const Listeners = require("@s/core/listeners")
const Tasks = require("@s/core/tasks")

const Config = require("@s/core/config")
const StateConfig = Config.State
const OnChange = Config.OnChange

const State = require("@s/state")
const Context = State.Context

const Integrations = require("@s/integrations")
const GetUrl = Integrations.GetUrl
const HttpRequest = Integrations.Req

const Services = require("@s/services")
const GuiService = Services.GuiService :: any
const TeleportService = Services.TeleportService :: any
const ExperienceService = Services.ExperienceService :: any

const HttpService = Services.HttpService
const Player = Services.LocalPlayer
const WaitWhile = Services.WaitWhile

const SAME_SERVER_ATTEMPTS = 3
const PUBLIC_SERVER_ATTEMPTS = 5
const MAX_DELAY = 60

const TELEPORT_TIMEOUT = 15
const PRIVATE_SERVER_TIMEOUT = 30

local teleport_failed = false
local gave_up = false

const function get_fn(names: { string }): ((...any) -> ...any)?
	for _, name in ipairs(names) do
		local fn = getgenv()[name]

		if type(fn) == "function" then
			return fn
		end
	end

	return nil
end

const clear_queue = get_fn({
	"clear_teleport_queue",
	"clearteleportqueue",
	"clearqueueonteleport",
})

const queue = get_fn({
	"queue_on_teleport",
	"queueonteleport",
	"queueteleport",
})

const WATCHER = "__WATCHER_SOURCE__"
const LOADER = "local source = %q loadstring(source)(source, %q, %q, %d, %d, %q, %s)"
local function privateCode(link)
	if type(link) ~= "string" then
		return nil
	end
	link = link:match("^%s*(.-)%s*$"):gsub("&amp;", "&")
	local place = link:match("/games/(%d+)")
	if place and tonumber(place) ~= game.PlaceId then
		return nil
	end
	local query = link:match("^[^#]*") .. "&"
	return query:match("[?&]privateServerLinkCode=([%w_%-]+)&")
		or query:match("[?&]linkCode=([%w_%-]+)&")
		or link:match("^(%d+)$")
end

local function prepare(code)
	if not queue then
		warn("Atlas: teleport queue unavailable. Restart Atlas manually after joining.")
		return
	end
	local atlas = GetUrl("script.lua")
	local payload = atlas
	if code then
		payload = LOADER:format(
			WATCHER,
			LOADER,
			atlas,
			2,
			game.PlaceId,
			code,
			tostring(StateConfig.auto_rejoin_public_fallback == true)
		)
	end
	if clear_queue then
		pcall(clear_queue)
	end
	if not pcall(queue, payload) then
		warn("Atlas: could not queue restart")
	end
end

local function launch(code)
	return ExperienceService:LaunchExperience({ placeId = game.PlaceId, linkCode = code })
end

local function enabled()
	return StateConfig.auto_rejoin and not StateConfig.stop_everything
end
local function attempt(count, timeout, teleport, public)
	local delay = if timeout == PRIVATE_SERVER_TIMEOUT then 0 else 5
	for i = 1, count do
		if delay > 0 then
			task.wait(delay)
		end
		if not enabled() or (public and not StateConfig.auto_rejoin_public_fallback) then
			return
		end
		if delay > 0 then
			pcall(function()
				TeleportService:TeleportCancel()
			end)
		end
		teleport_failed = false
		delay = math.min(MAX_DELAY, math.max(5, delay * 2))
		local ok, result = pcall(teleport)
		if ok and result ~= false then
			WaitWhile(function()
				return enabled() and not teleport_failed
			end, timeout)
		else
			warn("Atlas: rejoin attempt failed", i)
		end
	end
end

local function rejoin()
	local link = StateConfig.private_server_link or ""
	local code = privateCode(link)
	if link:match("%S") and not code then
		warn("Atlas: invalid private server link. Rejoin stopped.")
		return
	end
	prepare(code)
	if code then
		attempt(3, PRIVATE_SERVER_TIMEOUT, function()
			return launch(code)
		end, false)
	else
		attempt(SAME_SERVER_ATTEMPTS, TELEPORT_TIMEOUT, function()
			TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, Player)
		end, false)
	end
	if enabled() and StateConfig.auto_rejoin_public_fallback then
		if code and clear_queue then
			prepare(nil)
		end
		attempt(PUBLIC_SERVER_ATTEMPTS, TELEPORT_TIMEOUT, function()
			TeleportService:Teleport(game.PlaceId, Player)
		end, true)
	end
	if enabled() then
		gave_up = true
		pcall(function()
			TeleportService:TeleportCancel()
		end)
		warn("Atlas: rejoin attempts exhausted")
	end
end

const function on_changed(err: string?)
	if not err or err == "" then
		return
	end

	if StateConfig.stop_everything or gave_up or Tasks.Get("rejoin") then
		return
	end

	if
		err ~= "DisconnectClientRequest"
		and State.Active
		and (
			StateConfig.webhook and StateConfig.webhook_disconnect and StateConfig.webhook_url ~= ""
			or StateConfig.dashboard and StateConfig.dashboard_key ~= ""
		)
	then
		task.spawn(function()
			local url = require("@s/integrations/discord_url")(StateConfig.webhook_url)
			if StateConfig.webhook and StateConfig.webhook_disconnect and url then
				const discord_id = StateConfig.webhook_disconnect_id

				HttpRequest({
					Method = "POST",
					Url = url,
					Headers = { ["Content-Type"] = "application/json" },
					Body = HttpService:JSONEncode({
						username = "Atlas BSS",
						avatar_url = GetUrl("icon.png"),
						content = if discord_id and discord_id:match("^%d+$") then `<@{discord_id}> {err}` else err,
					}),
				}, "Failed to send disconnect webhook")
			end

			--todo dashboard
			--[[ if StateConfig.dashboard and StateConfig.dashboard_key ~= "" then
				HttpRequest({
					Headers = {
						["Content-Type"] = "application/json",
						["X-API-Key"] = StateConfig.dashboard_key,
					},
					Method = "POST",
					Url = GetUrl("logs/batch_new", "dashboard_api"),
					Body = HttpService:JSONEncode({
						roblox_account_id = tostring(Player.UserId),
						logs = { {
							log_level = "error",
							content = "Kick message: " .. err,
						} },
					}),
				})
			end ]]
		end)
	end

	State.Active = false
	Context.Cancelled = true

	if StateConfig.auto_rejoin then
		Tasks.Add("rejoin", rejoin)
	end
end

OnChange("private_server_link", function(value)
	if type(value) ~= "string" or value == "" then
		return
	end

	local code = privateCode(value)
	if code then
		return
	end

	const message = if value:find("share") and value:find("code=")
		then "Open this link in a browser first and copy the address that has privateServerLinkCode in it"
		else "The link needs to have privateServerLinkCode in it"

	const notify = assert(State.Notify)
	notify("Private Server", message, { Type = "error" })
end)

OnChange("private_server_join", function()
	if StateConfig.private_server_link == "" then
		const notify = assert(State.Notify)
		notify("Private Server", "Add a private server link first", { Type = "error" })
		return
	end

	local code = privateCode(StateConfig.private_server_link)
	if not code then
		State.Notify("Private Server", "Check the game and privateServerLinkCode", { Type = "error" })
		return
	end
	prepare(code)
	local ok, result = pcall(launch, code)
	if not ok or result == false then
		State.Notify("Private Server", "VIP launch failed", { Type = "error" })
	end
end)

-- stylua: ignore
Listeners.Add("teleport_failed", TeleportService.TeleportInitFailed:Connect(function(player)
	if player == Player then
		teleport_failed = true
	end
end))

Listeners.Add("disconnect", GuiService.ErrorMessageChanged:Connect(on_changed))
return nil
