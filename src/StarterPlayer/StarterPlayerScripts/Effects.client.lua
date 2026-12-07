-- 연출: 효과음, 반짝임·색종이, 큰 글씨, 숙제 괴물 접근 경고
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local GameData = require(ReplicatedStorage:WaitForChild("GameData"))
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer

-- 다른 클라이언트 스크립트(메뉴)에서도 연출을 부를 수 있게
local localEffect = Instance.new("BindableEvent")
localEffect.Name = "LocalEffect"
localEffect.Parent = script.Parent

local sounds = {}
for name, id in GameData.Sounds do
	local s = Instance.new("Sound")
	s.Name = "SFX_" .. name
	s.SoundId = id
	s.Volume = if name == "warn" then 0.8 else 0.6
	s.Parent = SoundService
	sounds[name] = s
end
local function play(name: string)
	local s = sounds[name]
	if s then SoundService:PlayLocalSound(s) end
end

local function rootPart(): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- 캐릭터 주변 파티클 터뜨리기 (색마다 에미터 1개)
local function burst(colors: { Color3 }, perColor: number, speed: number)
	local root = rootPart()
	if not root then return end
	local att = Instance.new("Attachment")
	att.Position = Vector3.new(0, 2, 0)
	att.Parent = root
	for _, c in colors do
		local pe = Instance.new("ParticleEmitter")
		pe.Color = ColorSequence.new(c)
		pe.LightEmission = 0.4
		pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0.1) })
		pe.Lifetime = NumberRange.new(0.8, 1.6)
		pe.Speed = NumberRange.new(speed * 0.5, speed)
		pe.SpreadAngle = Vector2.new(180, 180)
		pe.Acceleration = Vector3.new(0, -20, 0)
		pe.RotSpeed = NumberRange.new(-200, 200)
		pe.Rate = 0
		pe.Parent = att
		pe:Emit(perColor)
	end
	Debris:AddItem(att, 2.5)
end

local CONFETTI = {
	Color3.fromRGB(255, 90, 90), Color3.fromRGB(255, 200, 60), Color3.fromRGB(90, 200, 255),
	Color3.fromRGB(120, 230, 120), Color3.fromRGB(220, 120, 255),
}

-- 화면 가운데 큰 글씨
local gui = Instance.new("ScreenGui")
gui.Name = "EffectsGui"
gui.ResetOnSpawn = false
gui.DisplayOrder = 5
gui.Parent = player:WaitForChild("PlayerGui")

local function bigText(text: string, color: Color3)
	local l = Instance.new("TextLabel")
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Position = UDim2.fromScale(0.5, 0.32)
	l.Size = UDim2.fromOffset(700, 90)
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = true
	l.TextColor3 = color
	l.TextStrokeTransparency = 0
	l.Text = text
	local scale = Instance.new("UIScale")
	scale.Scale = 0.3
	scale.Parent = l
	l.Parent = gui
	TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(1.6, function()
		TweenService:Create(l, TweenInfo.new(0.4), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	end)
	Debris:AddItem(l, 2.2)
end

-- 문제 결과
remotes:WaitForChild("QuizResult").OnClientEvent:Connect(function(r)
	if r.ok then
		play("correct")
		burst({ Color3.fromRGB(255, 230, 90), Color3.fromRGB(255, 255, 255) }, 15, 14)
		if (r.combo or 0) >= 2 then
			bigText(string.format("🔥 %d콤보!", r.combo), Color3.fromRGB(255, 150, 60))
		end
	else
		play("wrong")
	end
end)

local function handle(kind: string, data: any)
	if kind == "arrive" then
		play("arrive")
		burst(CONFETTI, 14, 22)
		bigText(string.format("🎉 %d학년 교실 도착!", data or 0), Color3.fromRGB(255, 230, 120))
	elseif kind == "goal" then
		play("arrive")
		burst(CONFETTI, 20, 26)
		bigText("🏆 우리 반 목표 달성!", Color3.fromRGB(255, 210, 60))
	elseif kind == "attend" then
		play("draw")
		bigText("📅 출석 도장 꾹!", Color3.fromRGB(255, 140, 160))
	elseif kind == "quest" then
		play("correct")
		burst(CONFETTI, 8, 16)
		bigText("📒 숙제 완료!", Color3.fromRGB(140, 230, 255))
	elseif kind == "pet" then
		play("draw")
		burst({ data or Color3.new(1, 1, 1) }, 30, 18)
	elseif kind == "sound" then
		play(data)
	end
end
remotes:WaitForChild("Effect").OnClientEvent:Connect(handle)
localEffect.Event:Connect(handle)

-- 숙제 괴물이 가까우면 경고음 + 빨간 화면 테두리
local vignette = Instance.new("Frame")
vignette.Size = UDim2.fromScale(1, 1)
vignette.BackgroundTransparency = 1
vignette.BorderSizePixel = 0
vignette.Parent = gui
local vStroke = Instance.new("UIStroke")
vStroke.Thickness = 40
vStroke.Color = Color3.fromRGB(255, 40, 40)
vStroke.Transparency = 1
vStroke.Parent = vignette

local lastWarn = 0
RunService.RenderStepped:Connect(function()
	local near = false
	if player:GetAttribute("ChaseActive") then
		local root = rootPart()
		local chasers = workspace:FindFirstChild("Chasers")
		local m = chasers and chasers:FindFirstChild("HomeworkMonster_" .. player.Name)
		if root and m and m:IsA("Model") then
			local gap = root.Position.Z - m:GetPivot().Position.Z
			near = gap < 18
		end
	end
	if near then
		vStroke.Transparency = 0.45 + 0.35 * math.abs(math.sin(os.clock() * 6))
		if os.clock() - lastWarn > 0.6 then
			lastWarn = os.clock()
			play("warn")
		end
	else
		vStroke.Transparency = 1
	end
end)
