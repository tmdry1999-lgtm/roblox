-- HUD(지식·스티커·학년·부스트), 칠판 퀴즈 창, 환생 버튼, 알림
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local QuizOpen = remotes:WaitForChild("QuizOpen")
local QuizAnswer = remotes:WaitForChild("QuizAnswer")
local QuizResult = remotes:WaitForChild("QuizResult")
local Notify = remotes:WaitForChild("Notify")
local RebirthRF = remotes:WaitForChild("Rebirth")

local FONT = Enum.Font.FredokaOne

local function corner(parent: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = parent
end

local function label(parent: Instance, text: string, size: UDim2, pos: UDim2, color: Color3?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = size
	l.Position = pos
	l.Font = FONT
	l.TextScaled = true
	l.TextColor3 = color or Color3.new(1, 1, 1)
	l.TextStrokeTransparency = 0.6
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Text = text
	l.Parent = parent
	return l
end

local gui = Instance.new("ScreenGui")
gui.Name = "SchoolHUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.Parent = player:WaitForChild("PlayerGui")

-- 왼쪽 상태 패널
local panel = Instance.new("Frame")
panel.Size = UDim2.fromOffset(240, 170)
panel.Position = UDim2.new(0, 12, 0.5, -85)
panel.BackgroundColor3 = Color3.fromRGB(30, 60, 45)
panel.BackgroundTransparency = 0.15
panel.Parent = gui
corner(panel, 12)
local pad = Instance.new("UIPadding")
pad.PaddingLeft = UDim.new(0, 12)
pad.PaddingTop = UDim.new(0, 8)
pad.Parent = panel

local knowledgeL = label(panel, "", UDim2.new(1, -12, 0, 30), UDim2.fromOffset(0, 0), Color3.fromRGB(140, 220, 255))
local stickerL = label(panel, "", UDim2.new(1, -12, 0, 26), UDim2.fromOffset(0, 32), Color3.fromRGB(255, 220, 90))
local gradeL = label(panel, "", UDim2.new(1, -12, 0, 22), UDim2.fromOffset(0, 60))
local correctL = label(panel, "", UDim2.new(1, -12, 0, 22), UDim2.fromOffset(0, 84))
local multL = label(panel, "", UDim2.new(1, -12, 0, 22), UDim2.fromOffset(0, 108), Color3.fromRGB(255, 170, 120))
local boostL = label(panel, "", UDim2.new(1, -12, 0, 20), UDim2.fromOffset(0, 132), Color3.fromRGB(120, 255, 150))

-- 환생 버튼
local rebirthBtn = Instance.new("TextButton")
rebirthBtn.Size = UDim2.fromOffset(240, 44)
rebirthBtn.Position = UDim2.new(0, 12, 0.5, 95)
rebirthBtn.BackgroundColor3 = Color3.fromRGB(150, 90, 220)
rebirthBtn.Font = FONT
rebirthBtn.TextScaled = true
rebirthBtn.TextColor3 = Color3.new(1, 1, 1)
rebirthBtn.Text = "환생"
rebirthBtn.Parent = gui
corner(rebirthBtn, 10)

-- 알림
local toast = Instance.new("TextLabel")
toast.Size = UDim2.fromOffset(520, 46)
toast.Position = UDim2.new(0.5, -260, 0, 70)
toast.BackgroundColor3 = Color3.fromRGB(20, 20, 30)
toast.BackgroundTransparency = 0.2
toast.Font = FONT
toast.TextScaled = true
toast.TextColor3 = Color3.new(1, 1, 1)
toast.Visible = false
toast.Parent = gui
corner(toast, 10)
local toastToken = 0
local function showToast(text: string, color: Color3?)
	toastToken += 1
	local token = toastToken
	toast.Text = text
	toast.TextColor3 = color or Color3.new(1, 1, 1)
	toast.Visible = true
	task.delay(3, function()
		if token == toastToken then toast.Visible = false end
	end)
end

-- 숙제 괴물 추격 경고
local chaseL = Instance.new("TextLabel")
chaseL.Size = UDim2.fromOffset(560, 44)
chaseL.Position = UDim2.new(0.5, -280, 0, 16)
chaseL.BackgroundColor3 = Color3.fromRGB(120, 20, 30)
chaseL.BackgroundTransparency = 0.15
chaseL.Font = FONT
chaseL.TextScaled = true
chaseL.TextColor3 = Color3.new(1, 1, 1)
chaseL.Visible = false
chaseL.Parent = gui
corner(chaseL, 10)

-- 퀴즈 창 (칠판 느낌)
local quiz = Instance.new("Frame")
quiz.Size = UDim2.fromOffset(520, 330)
quiz.Position = UDim2.new(0.5, -260, 0.5, -165)
quiz.BackgroundColor3 = Color3.fromRGB(35, 80, 55)
quiz.BorderSizePixel = 0
quiz.Visible = false
quiz.Parent = gui
corner(quiz, 14)
local stroke = Instance.new("UIStroke")
stroke.Thickness = 8
stroke.Color = Color3.fromRGB(130, 85, 45)
stroke.Parent = quiz

local quizTitle = label(quiz, "", UDim2.new(1, -40, 0, 30), UDim2.fromOffset(20, 14), Color3.fromRGB(255, 230, 150))
local quizText = label(quiz, "", UDim2.new(1, -40, 0, 56), UDim2.fromOffset(20, 66))
quizText.TextXAlignment = Enum.TextXAlignment.Center
local resultL = label(quiz, "", UDim2.new(1, -40, 0, 28), UDim2.new(0, 20, 1, -40))
resultL.TextXAlignment = Enum.TextXAlignment.Center

local closeBtn = Instance.new("TextButton")
closeBtn.Size = UDim2.fromOffset(36, 36)
closeBtn.Position = UDim2.new(1, -46, 0, 10)
closeBtn.BackgroundColor3 = Color3.fromRGB(200, 70, 70)
closeBtn.Text = "X"
closeBtn.Font = FONT
closeBtn.TextScaled = true
closeBtn.TextColor3 = Color3.new(1, 1, 1)
closeBtn.Parent = quiz
corner(closeBtn, 8)

local WHITE = Color3.fromRGB(245, 245, 235)
local typeL = label(quiz, "", UDim2.new(1, -120, 0, 20), UDim2.fromOffset(20, 44), Color3.fromRGB(190, 230, 200))

-- 수 배열표 격자 (3줄 × 10칸)
local grid = Instance.new("Frame")
grid.BackgroundTransparency = 1
grid.Size = UDim2.fromOffset(540, 148)
grid.Position = UDim2.fromOffset(20, 128)
grid.Visible = false
grid.Parent = quiz
local gridLayout = Instance.new("UIGridLayout")
gridLayout.CellSize = UDim2.fromOffset(50, 44)
gridLayout.CellPadding = UDim2.fromOffset(4, 4)
gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
gridLayout.Parent = grid
local gridCells: { TextLabel } = {}
for i = 1, 30 do
	local c = Instance.new("TextLabel")
	c.LayoutOrder = i
	c.Font = FONT
	c.TextScaled = true
	c.TextColor3 = Color3.fromRGB(40, 40, 40)
	c.BackgroundColor3 = WHITE
	c.Parent = grid
	corner(c, 6)
	gridCells[i] = c
end

local hintL = label(quiz, "", UDim2.new(1, -40, 0, 44), UDim2.fromOffset(20, 290), Color3.fromRGB(255, 240, 180))
hintL.TextXAlignment = Enum.TextXAlignment.Center
hintL.TextWrapped = true

local choiceBtns: { TextButton } = {}
local answered = false
local chosen = 0
local quizToken = 0
for i = 1, 4 do
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(225, 60)
	b.Position = UDim2.fromOffset(if i % 2 == 1 then 25 else 270, if i <= 2 then 135 else 205)
	b.BackgroundColor3 = Color3.fromRGB(245, 245, 235)
	b.Font = FONT
	b.TextScaled = true
	b.TextColor3 = Color3.fromRGB(40, 40, 40)
	b.Parent = quiz
	corner(b, 10)
	b.Activated:Connect(function()
		if answered then return end
		answered = true
		chosen = i
		QuizAnswer:FireServer(i)
	end)
	choiceBtns[i] = b
end

closeBtn.Activated:Connect(function() quiz.Visible = false end)

-- 격자가 있으면 보기를 아래로 내리고 창을 키움
local function layout(hasGrid: boolean)
	local y = if hasGrid then 286 else 132
	for i, b in choiceBtns do
		b.Size = UDim2.fromOffset(260, 56)
		b.Position = UDim2.fromOffset(if i % 2 == 1 then 20 else 300, y + (if i <= 2 then 0 else 64))
	end
	resultL.Position = UDim2.fromOffset(20, y + 128)
	hintL.Position = UDim2.fromOffset(20, y + 160)
	local h = y + 214
	quiz.Size = UDim2.fromOffset(580, h)
	quiz.Position = UDim2.new(0.5, -290, 0.5, -h / 2)
	grid.Visible = hasGrid
end

QuizOpen.OnClientEvent:Connect(function(data)
	answered = false
	chosen = 0
	quizToken += 1
	quizTitle.Text = if data.source == "desk"
		then string.format("📖 책상 문제 (%d학년) · 맞히면 부스트!", data.grade)
		else string.format("%d학년 칠판 문제", data.grade)
	typeL.Text = (if data.review then "🔁 복습 · " else "") .. (data.typeName or "")
	quizText.Text = data.text
	resultL.Text = ""
	hintL.Text = ""
	for i, b in choiceBtns do
		b.Text = data.choices[i] or ""
		b.BackgroundColor3 = WHITE
	end
	local g = data.grid
	if g then
		for i, c in gridCells do
			local v = g.cells[i] or ""
			c.Text = v
			if table.find(g.question, i) then
				c.BackgroundColor3 = Color3.fromRGB(255, 170, 190)
			elseif table.find(g.highlight, i) then
				c.BackgroundColor3 = Color3.fromRGB(255, 220, 80)
			elseif v == "" then
				c.BackgroundColor3 = Color3.fromRGB(170, 175, 170)
			else
				c.BackgroundColor3 = WHITE
			end
		end
	end
	layout(g ~= nil)
	quiz.Visible = true
end)

QuizResult.OnClientEvent:Connect(function(r)
	resultL.Text = r.message
	resultL.TextColor3 = if r.ok then Color3.fromRGB(140, 255, 160) else Color3.fromRGB(255, 150, 150)
	local right = choiceBtns[r.answer]
	if right then right.BackgroundColor3 = Color3.fromRGB(130, 230, 140) end
	if not r.ok and choiceBtns[chosen] then
		choiceBtns[chosen].BackgroundColor3 = Color3.fromRGB(240, 120, 120)
	end
	hintL.Text = if r.hint then "💡 " .. r.hint else ""
	-- 틀리면 힌트를 읽을 수 있게 더 오래 보여줌
	local token = quizToken
	task.delay(if r.ok then 1.4 else 7, function()
		if token == quizToken then quiz.Visible = false end
	end)
end)

Notify.OnClientEvent:Connect(function(msg: string)
	showToast(msg, Color3.fromRGB(255, 230, 120))
end)

rebirthBtn.Activated:Connect(function()
	local ok, msg = RebirthRF:InvokeServer()
	showToast(msg, if ok then Color3.fromRGB(200, 160, 255) else Color3.fromRGB(255, 150, 150))
end)

local function fmt(n: number): string
	local s = tostring(math.floor(n))
	return (s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

RunService.RenderStepped:Connect(function()
	local k = player:GetAttribute("Knowledge") or 0
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	knowledgeL.Text = string.format("📘 지식 %s", fmt(k))
	stickerL.Text = string.format("⭐ 칭찬 스티커 %s", fmt(player:GetAttribute("Stickers") or 0))
	gradeL.Text = string.format("🏫 %d학년 (최고 %d) · 속도 %d", player:GetAttribute("Checkpoint") or 0, player:GetAttribute("Best") or 0, hum and math.floor(hum.WalkSpeed) or 16)
	correctL.Text = string.format("✏️ 칠판 정답 %d개", player:GetAttribute("Correct") or 0)
	multL.Text = string.format("🔁 환생 %d회 · 배수 x%.1f", player:GetAttribute("Rebirths") or 0, player:GetAttribute("Multiplier") or 1)
	local left = (player:GetAttribute("BoostUntil") or 0) - workspace:GetServerTimeNow()
	local combo = player:GetAttribute("Combo") or 0
	boostL.Text = if left > 0
		then string.format("⚡ 부스트 x%s · %d초%s", tostring(player:GetAttribute("BoostMult") or 2), math.ceil(left), if combo >= 2 then string.format(" · 🔥%d", combo) else "")
		else ""
	if player:GetAttribute("ChaseActive") then
		local cs = player:GetAttribute("ChaserSpeed") or 0
		local my = hum and math.floor(hum.WalkSpeed) or 16
		chaseL.Visible = true
		chaseL.Text = string.format("📚 숙제 괴물! 괴물 %d vs 나 %d · 필요 지식 %s", cs, my, fmt(player:GetAttribute("ChaseRequired") or 0))
		chaseL.BackgroundColor3 = if my > cs then Color3.fromRGB(30, 120, 60) else Color3.fromRGB(150, 25, 35)
	else
		chaseL.Visible = false
	end
	local cost = player:GetAttribute("RebirthCost") or 1000
	rebirthBtn.Text = string.format("환생 (지식 %s 필요)", fmt(cost))
	rebirthBtn.BackgroundColor3 = if k >= cost then Color3.fromRGB(150, 90, 220) else Color3.fromRGB(90, 80, 110)
end)
