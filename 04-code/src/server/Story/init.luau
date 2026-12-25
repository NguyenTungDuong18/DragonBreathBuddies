--!strict
-- Story: phần server của Mốc 7 (boss, Ấn, rồng phụ, tiến hóa, Hợp Hơi, nhiệm vụ, còi, admin). Main gọi start một lần sau khi dựng xong service.
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local StoryHandlers = require(ServerScriptService.DBB.StoryHandlers)
local Game = require(script.Game)
local Host = require(script.Host)

local Story = {}

function Story.start(services: Host.Services): Game.Game
	local story = Game.new(Host.new(services))
	StoryHandlers.bind(story)
	local timer = 0
	RunService.Heartbeat:Connect(function(dt)
		timer += dt
		if timer >= 0.1 then
			timer = 0
			story:Step(Workspace:GetServerTimeNow())
		end
	end)
	return story
end

return Story
