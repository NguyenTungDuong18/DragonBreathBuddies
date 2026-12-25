--!strict
-- DragonPreview: khung 3D xoay một con rồng. Mỗi lúc chỉ dựng một con để nhẹ máy.
-- Trong lúc dựng (hoặc nếu tắt ở Config) thì hiện mặt rồng vẽ sẵn.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DBB.Config)
local GrowthRules = require(ReplicatedStorage.DBB.GrowthRules)
local Species = require(ReplicatedStorage.DBB.Species)
local DragonCard = require(script.Parent.DragonCard)
local DragonFactory = require(script.Parent.DragonFactory)
local Palette = require(script.Parent.Palette)
local Settings = require(script.Parent.Settings)
local UiKit = require(script.Parent.UiKit)

local C = Palette.Ui
local DragonPreview = {}
DragonPreview.__index = DragonPreview

type State = {
	frame: Frame,
	viewport: ViewportFrame,
	world: WorldModel,
	camera: Camera,
	dragon: any,
	drawn: ImageLabel?,
	shown: string,
	ticket: number,
	angle: number,
	distance: number,
	height: number,
}
export type DragonPreview = typeof(setmetatable({} :: State, DragonPreview))

local DISTANCE: { [string]: number } = { Baby = 7.5, Youth = 17, Adult = 38 }
local HEIGHT: { [string]: number } = { Baby = 1.5, Youth = 3, Adult = 6 }

function DragonPreview.new(parent: Instance): DragonPreview
	local frame = UiKit.frame(parent, UDim2.new(), UDim2.new(), C.Row, UiKit.RADIUS)
	frame.ClipsDescendants = true
	UiKit.stroke(frame, C.Bronze, 1.5).Transparency = 0.3
	UiKit.drum(frame, UDim2.fromScale(0.5, 0.52), 220, 0.72) -- bệ trống sau lưng rồng
	local viewport = Instance.new("ViewportFrame")
	viewport.Size = UDim2.fromScale(1, 1)
	viewport.BackgroundTransparency = 1
	viewport.Ambient = Color3.fromRGB(190, 186, 200)
	viewport.LightColor = Color3.fromRGB(255, 246, 228)
	viewport.LightDirection = Vector3.new(-1, -1.4, 0.8)
	viewport.Parent = frame
	local world = Instance.new("WorldModel")
	world.Parent = viewport
	local camera = Instance.new("Camera")
	camera.FieldOfView = 40
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	local state: State = {
		frame = frame,
		viewport = viewport,
		world = world,
		camera = camera,
		dragon = nil,
		drawn = nil,
		shown = "",
		ticket = 0,
		angle = 0,
		distance = 8,
		height = 1.5,
	}
	return setmetatable(state, DragonPreview)
end

local function destroyDragon(self: DragonPreview)
	if self.dragon then
		pcall(self.dragon.Destroy, self.dragon)
		self.dragon = nil
	end
end

function DragonPreview.Clear(self: DragonPreview)
	self.ticket += 1 -- bỏ con đang dựng dở
	self.shown = ""
	destroyDragon(self)
	if self.drawn then
		self.drawn:Destroy()
		self.drawn = nil
	end
end

function DragonPreview.Show(self: DragonPreview, speciesId: string, level: number, known: boolean)
	local info = Species.get(speciesId)
	local stage = GrowthRules.stageOf(level, Config.Growth).name
	local shown = `{speciesId}/{stage}/{known}`
	if not info or self.shown == shown then
		return
	end
	self:Clear()
	self.shown = shown
	self.frame.BackgroundColor3 = if known then C.Row:Lerp(Palette.of(info.element).dark, 0.18) else C.Row
	self.drawn = DragonCard.face(self.frame, info.id, known, 96, UDim2.fromScale(0.5, 0.5))
	if not known or not Config.Client.ViewportDragons or not DragonFactory.isReady() then
		return
	end
	local ticket = self.ticket
	self.distance = DISTANCE[stage] or 8
	self.height = HEIGHT[stage] or 1.5
	task.spawn(function()
		local ok, dragon = pcall(function(): any
			return (DragonFactory.new :: any)(info.element, DragonFactory.lookOf(stage), self.world, Settings.quality(), info.id)
		end)
		if self.ticket ~= ticket then
			if ok and dragon then
				pcall(dragon.Destroy, dragon)
			end
			return
		end
		if not ok then
			warn("[DBB] Không dựng được rồng trong khung xem: " .. tostring(dragon))
			return
		end
		self.dragon = dragon
		dragon:SetState("Idle")
		dragon:SetTarget(CFrame.identity)
		if self.drawn then
			self.drawn.Visible = false
		end
	end)
end

function DragonPreview.Step(self: DragonPreview, dt: number)
	local dragon = self.dragon
	if not dragon then
		return
	end
	self.angle += dt * 0.6
	local focus = Vector3.new(0, self.height, 0)
	local eye = focus + Vector3.new(math.sin(self.angle), 0.28, -math.cos(self.angle)) * self.distance
	self.camera.CFrame = CFrame.lookAt(eye, focus)
	local ok, err = pcall(dragon.Update, dragon, dt)
	if not ok then
		warn("[DBB] Rồng trong khung xem bị lỗi: " .. tostring(err))
		destroyDragon(self)
		if self.drawn then
			self.drawn.Visible = true
		end
	end
end

return DragonPreview
