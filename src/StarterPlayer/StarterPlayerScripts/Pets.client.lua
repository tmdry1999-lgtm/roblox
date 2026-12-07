-- 학용품 친구 따라다니기: 모든 플레이어의 장착 친구를 클라이언트에서 그린다 (부드러운 움직임)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

local GameData = require(ReplicatedStorage:WaitForChild("GameData"))

local folder = Instance.new("Folder")
folder.Name = "LocalPets"
folder.Parent = workspace

local OFFSETS = { Vector3.new(-3, 1.2, 3), Vector3.new(3, 1.2, 3), Vector3.new(0, 2.6, 4.5) }

type Entry = { key: string?, models: { Model }, fresh: boolean }
local rendered: { [Player]: Entry } = {}

local function clear(plr: Player)
	local e = rendered[plr]
	if e then
		for _, m in e.models do m:Destroy() end
	end
	rendered[plr] = nil
end

local function rebuild(plr: Player)
	clear(plr)
	local key = plr:GetAttribute("Equipped")
	local models = {}
	local ok, list = pcall(function() return HttpService:JSONDecode(key or "[]") end)
	if ok and type(list) == "table" then
		for i, id in list do
			if GameData.PetById[id] and i <= #OFFSETS then
				local m = GameData.BuildPetModel(id)
				m.Parent = folder
				models[i] = m
			end
		end
	end
	rendered[plr] = { key = key, models = models, fresh = true }
end

Players.PlayerRemoving:Connect(clear)

RunService.RenderStepped:Connect(function(dt)
	local t = os.clock()
	for _, plr in Players:GetPlayers() do
		local e = rendered[plr]
		if not e or e.key ~= plr:GetAttribute("Equipped") then
			rebuild(plr)
			e = rendered[plr]
		end
		local char = plr.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then continue end
		local look = root.CFrame.LookVector
		for i, m in e.models do
			local bob = Vector3.new(0, math.sin(t * 3 + i * 1.7) * 0.35, 0)
			local target = (root.CFrame * CFrame.new(OFFSETS[i])).Position + bob
			local pos = if e.fresh then target else m:GetPivot().Position:Lerp(target, math.min(1, dt * 8))
			m:PivotTo(CFrame.lookAt(pos, pos + Vector3.new(look.X, 0, look.Z)))
		end
		e.fresh = false
	end
end)
