-- 오른쪽 메뉴: 학용품 친구(필통 뽑기), 오늘의 숙제(+출석), 학년 이동 / 상단: 우리 반 목표
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")

local GameData = require(ReplicatedStorage:WaitForChild("GameData"))
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local DrawPetRF = remotes:WaitForChild("DrawPet")
local TeleportRF = remotes:WaitForChild("Teleport")
local localEffect = script.Parent:WaitForChild("LocalEffect", 10)
local player = Players.LocalPlayer
local FONT = Enum.Font.FredokaOne

local function fx(kind: string, data: any)
	if localEffect then localEffect:Fire(kind, data) end
end
local function decode(attr: string, default)
	local raw = player:GetAttribute(attr)
	if type(raw) ~= "string" then return default end
	local ok, v = pcall(function() return HttpService:JSONDecode(raw) end)
	return if ok then v else default
end

local function corner(p: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = p
end
local function text(parent: Instance, t: string, size: UDim2, pos: UDim2, color: Color3?, align: Enum.TextXAlignment?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = size
	l.Position = pos
	l.Font = FONT
	l.TextScaled = true
	l.TextColor3 = color or Color3.new(1, 1, 1)
	l.TextXAlignment = align or Enum.TextXAlignment.Left
	l.Text = t
	l.Parent = parent
	return l
end
local function button(parent: Instance, t: string, size: UDim2, pos: UDim2, color: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Size = size
	b.Position = pos
	b.BackgroundColor3 = color
	b.Font = FONT
	b.TextScaled = true
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Text = t
	b.Parent = parent
	corner(b, 10)
	return b
end

local gui = Instance.new("ScreenGui")
gui.Name = "MenusGui"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

-- 패널 공통 (한 번에 하나만 열림)
local panels: { Frame } = {}
local function panel(title: string, height: number): (Frame, Frame)
	local f = Instance.new("Frame")
	f.Size = UDim2.fromOffset(420, height)
	f.AnchorPoint = Vector2.new(1, 0.5)
	f.Position = UDim2.new(1, -200, 0.5, 0)
	f.BackgroundColor3 = Color3.fromRGB(40, 50, 75)
	f.BackgroundTransparency = 0.05
	f.Visible = false
	f.Parent = gui
	corner(f, 14)
	local st = Instance.new("UIStroke")
	st.Thickness = 4
	st.Color = Color3.fromRGB(255, 210, 90)
	st.Parent = f
	text(f, title, UDim2.new(1, -70, 0, 34), UDim2.fromOffset(16, 10), Color3.fromRGB(255, 220, 120))
	local close = button(f, "X", UDim2.fromOffset(34, 34), UDim2.new(1, -46, 0, 10), Color3.fromRGB(200, 70, 70))
	close.Activated:Connect(function() f.Visible = false end)
	local body = Instance.new("Frame")
	body.BackgroundTransparency = 1
	body.Size = UDim2.new(1, -32, 1, -60)
	body.Position = UDim2.fromOffset(16, 52)
	body.Parent = f
	table.insert(panels, f)
	return f, body
end
local function toggle(f: Frame)
	local open = not f.Visible
	for _, p in panels do p.Visible = false end
	f.Visible = open
end

-- ===== 학용품 친구 =====
local petPanel, petBody = panel("✏️ 학용품 친구", 470)
local drawBtn = button(petBody, string.format("🎁 필통 뽑기 (⭐ %d)", GameData.PET_COST), UDim2.new(1, 0, 0, 50), UDim2.fromOffset(0, 0), Color3.fromRGB(230, 110, 160))
local resultL = text(petBody, "칭찬 스티커로 필통을 열면 친구가 나와요!", UDim2.new(1, 0, 0, 34), UDim2.fromOffset(0, 58), Color3.new(1, 1, 1), Enum.TextXAlignment.Center)
local equipL = text(petBody, "", UDim2.new(1, 0, 0, 24), UDim2.fromOffset(0, 98), Color3.fromRGB(180, 230, 255), Enum.TextXAlignment.Center)
local listFrame = Instance.new("Frame")
listFrame.BackgroundTransparency = 1
listFrame.Size = UDim2.new(1, 0, 0, 270)
listFrame.Position = UDim2.fromOffset(0, 130)
listFrame.Parent = petBody
local grid = Instance.new("UIGridLayout")
grid.CellSize = UDim2.fromOffset(186, 58)
grid.CellPadding = UDim2.fromOffset(8, 8)
grid.SortOrder = Enum.SortOrder.LayoutOrder
grid.Parent = listFrame
local petCells = {}
for i, p in GameData.Pets do
	local r = GameData.RarityById[p.rarity]
	local cell = Instance.new("Frame")
	cell.LayoutOrder = i
	cell.BackgroundColor3 = Color3.fromRGB(25, 30, 45)
	cell.Parent = listFrame
	corner(cell, 8)
	local st = Instance.new("UIStroke")
	st.Color = r.color
	st.Thickness = 2
	st.Parent = cell
	local nameL = text(cell, "", UDim2.new(1, -12, 0, 28), UDim2.fromOffset(8, 4), r.color)
	local infoL = text(cell, "", UDim2.new(1, -12, 0, 20), UDim2.fromOffset(8, 32), Color3.fromRGB(210, 210, 220))
	petCells[p.id] = { name = nameL, info = infoL, pet = p, rarity = r }
end

local function refreshPets()
	local owned = decode("Owned", {})
	for id, c in petCells do
		local n = owned[id] or 0
		if n > 0 then
			c.name.Text = string.format("%s ×%d", c.pet.name, n)
		else
			c.name.Text = "???"
		end
		c.info.Text = string.format("%s · 성장 +%d%%", c.rarity.name, math.floor(c.pet.bonus * 100 + 0.5))
	end
	local eq = decode("Equipped", {})
	local names = {}
	for _, id in eq do table.insert(names, GameData.PetById[id].name) end
	equipL.Text = if #names > 0
		then string.format("따라다니는 친구: %s (성장 +%d%%)", table.concat(names, ", "), math.floor((player:GetAttribute("PetBonus") or 0) * 100 + 0.5))
		else "아직 친구가 없어요"
end
player:GetAttributeChangedSignal("Owned"):Connect(refreshPets)
player:GetAttributeChangedSignal("Equipped"):Connect(refreshPets)
refreshPets()

local drawing = false
drawBtn.Activated:Connect(function()
	if drawing then return end
	drawing = true
	local ok, res = DrawPetRF:InvokeServer()
	if not ok then
		resultL.TextColor3 = Color3.fromRGB(255, 150, 150)
		resultL.Text = res
		drawing = false
		return
	end
	-- 룰렛 연출 후 공개
	for i = 1, 12 do
		local p = GameData.Pets[math.random(1, #GameData.Pets)]
		resultL.TextColor3 = GameData.RarityById[p.rarity].color
		resultL.Text = "🎁 " .. p.name .. "?"
		task.wait(0.05 + i * 0.012)
	end
	local pet = GameData.PetById[res]
	local r = GameData.RarityById[pet.rarity]
	resultL.TextColor3 = r.color
	resultL.Text = string.format("✨ [%s] %s 등장! (성장 +%d%%)", r.name, pet.name, math.floor(pet.bonus * 100 + 0.5))
	fx("pet", r.color)
	refreshPets()
	drawing = false
end)

-- ===== 오늘의 숙제 =====
local questPanel, questBody = panel("📒 오늘의 숙제", 330)
local attendL = text(questBody, "", UDim2.new(1, 0, 0, 28), UDim2.fromOffset(0, 0), Color3.fromRGB(255, 170, 190))
local questRows = {}
for i = 1, 3 do
	local row = Instance.new("Frame")
	row.BackgroundColor3 = Color3.fromRGB(25, 30, 45)
	row.Size = UDim2.new(1, 0, 0, 66)
	row.Position = UDim2.fromOffset(0, 38 + (i - 1) * 74)
	row.Parent = questBody
	corner(row, 8)
	local t = text(row, "", UDim2.new(1, -16, 0, 26), UDim2.fromOffset(8, 6))
	local barBg = Instance.new("Frame")
	barBg.BackgroundColor3 = Color3.fromRGB(60, 65, 85)
	barBg.Size = UDim2.new(1, -16, 0, 18)
	barBg.Position = UDim2.fromOffset(8, 38)
	barBg.Parent = row
	corner(barBg, 6)
	local bar = Instance.new("Frame")
	bar.BackgroundColor3 = Color3.fromRGB(120, 220, 140)
	bar.Size = UDim2.fromScale(0, 1)
	bar.Parent = barBg
	corner(bar, 6)
	local num = text(barBg, "", UDim2.fromScale(1, 1), UDim2.fromOffset(0, 0), Color3.new(1, 1, 1), Enum.TextXAlignment.Center)
	questRows[i] = { frame = row, text = t, bar = bar, num = num }
end
text(questBody, "숙제 1개를 끝낼 때마다 ⭐ 15! 매일 새 숙제가 나와요", UDim2.new(1, 0, 0, 22), UDim2.fromOffset(0, 262), Color3.fromRGB(200, 200, 220), Enum.TextXAlignment.Center)

local function refreshQuests()
	attendL.Text = string.format("📅 출석 도장 %d일", player:GetAttribute("AttendDays") or 0)
	local qs = decode("Quests", {})
	for i, row in questRows do
		local q = qs[i]
		row.frame.Visible = q ~= nil
		if q then
			row.text.Text = (if q.d then "✅ " else "⬜ ") .. q.text
			row.bar.Size = UDim2.fromScale(math.clamp(q.p / q.t, 0, 1), 1)
			row.bar.BackgroundColor3 = if q.d then Color3.fromRGB(255, 210, 80) else Color3.fromRGB(120, 220, 140)
			row.num.Text = string.format("%d / %d", q.p, q.t)
		end
	end
end
player:GetAttributeChangedSignal("Quests"):Connect(refreshQuests)
player:GetAttributeChangedSignal("AttendDays"):Connect(refreshQuests)
refreshQuests()

-- ===== 학년 이동 =====
local tpPanel, tpBody = panel("🚪 학년 이동", 360)
local tpInfo = text(tpBody, "가 본 학년 교실로 바로 갈 수 있어요", UDim2.new(1, 0, 0, 24), UDim2.fromOffset(0, 0), Color3.fromRGB(200, 220, 255), Enum.TextXAlignment.Center)
local tpScroll = Instance.new("ScrollingFrame")
tpScroll.BackgroundTransparency = 1
tpScroll.Size = UDim2.new(1, 0, 1, -34)
tpScroll.Position = UDim2.fromOffset(0, 32)
tpScroll.ScrollBarThickness = 6
tpScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
tpScroll.CanvasSize = UDim2.new()
tpScroll.Parent = tpBody
local tpGrid = Instance.new("UIGridLayout")
tpGrid.CellSize = UDim2.fromOffset(88, 52)
tpGrid.CellPadding = UDim2.fromOffset(8, 8)
tpGrid.SortOrder = Enum.SortOrder.LayoutOrder
tpGrid.Parent = tpScroll

local function refreshTeleport()
	for _, c in tpScroll:GetChildren() do
		if c:IsA("TextButton") then c:Destroy() end
	end
	for g = 0, player:GetAttribute("Best") or 0 do
		local b = button(tpScroll, if g == 0 then "입학" else g .. "학년", UDim2.new(), UDim2.new(), if g == (player:GetAttribute("Checkpoint") or 0) then Color3.fromRGB(90, 170, 110) else Color3.fromRGB(80, 110, 180))
		b.LayoutOrder = g
		b.Activated:Connect(function()
			local ok, msg = TeleportRF:InvokeServer(g)
			tpInfo.Text = msg
			tpInfo.TextColor3 = if ok then Color3.fromRGB(150, 255, 170) else Color3.fromRGB(255, 150, 150)
			if ok then task.delay(0.4, function() tpPanel.Visible = false end) end
		end)
	end
end
player:GetAttributeChangedSignal("Best"):Connect(refreshTeleport)
player:GetAttributeChangedSignal("Checkpoint"):Connect(refreshTeleport)
refreshTeleport()

-- ===== 오른쪽 메뉴 버튼 =====
local menu = Instance.new("Frame")
menu.BackgroundTransparency = 1
menu.AnchorPoint = Vector2.new(1, 0.5)
menu.Size = UDim2.fromOffset(176, 200)
menu.Position = UDim2.new(1, -12, 0.5, 0)
menu.Parent = gui
local list = Instance.new("UIListLayout")
list.Padding = UDim.new(0, 10)
list.SortOrder = Enum.SortOrder.LayoutOrder
list.Parent = menu
local function menuButton(order: number, label: string, color: Color3, target: Frame): TextButton
	local b = button(menu, label, UDim2.fromOffset(176, 56), UDim2.new(), color)
	b.LayoutOrder = order
	b.Activated:Connect(function() toggle(target) end)
	return b
end
menuButton(1, "✏️ 학용품 친구", Color3.fromRGB(220, 100, 150), petPanel)
local questBtn = menuButton(2, "📒 오늘의 숙제", Color3.fromRGB(70, 150, 210), questPanel)
menuButton(3, "🚪 학년 이동", Color3.fromRGB(90, 160, 100), tpPanel)

-- 남은 숙제 개수 표시
local function questBadge()
	local left = 0
	for _, q in decode("Quests", {}) do
		if not q.d then left += 1 end
	end
	questBtn.Text = if left > 0 then string.format("📒 오늘의 숙제 (%d)", left) else "📒 숙제 다 했어요!"
end
player:GetAttributeChangedSignal("Quests"):Connect(questBadge)
questBadge()

-- ===== 우리 반 목표 (오른쪽 위) =====
local goalFrame = Instance.new("Frame")
goalFrame.AnchorPoint = Vector2.new(1, 0)
goalFrame.Size = UDim2.fromOffset(260, 58)
goalFrame.Position = UDim2.new(1, -12, 0, 12)
goalFrame.BackgroundColor3 = Color3.fromRGB(60, 45, 20)
goalFrame.BackgroundTransparency = 0.15
goalFrame.Parent = gui
corner(goalFrame, 10)
local goalL = text(goalFrame, "", UDim2.new(1, -16, 0, 24), UDim2.fromOffset(8, 4), Color3.fromRGB(255, 220, 100))
local gBg = Instance.new("Frame")
gBg.BackgroundColor3 = Color3.fromRGB(40, 30, 15)
gBg.Size = UDim2.new(1, -16, 0, 18)
gBg.Position = UDim2.fromOffset(8, 32)
gBg.Parent = goalFrame
corner(gBg, 6)
local gBar = Instance.new("Frame")
gBar.BackgroundColor3 = Color3.fromRGB(255, 200, 40)
gBar.Size = UDim2.fromScale(0, 1)
gBar.Parent = gBg
corner(gBar, 6)
local gNum = text(gBg, "", UDim2.fromScale(1, 1), UDim2.new(), Color3.new(1, 1, 1), Enum.TextXAlignment.Center)

local function refreshGoal()
	local c = remotes:GetAttribute("GoalCount") or 0
	local t = remotes:GetAttribute("GoalTarget") or 1
	goalL.Text = string.format("🏆 우리 반 목표 %d단계", remotes:GetAttribute("GoalLevel") or 1)
	gBar.Size = UDim2.fromScale(math.clamp(c / t, 0, 1), 1)
	gNum.Text = string.format("모두의 정답 %d / %d", c, t)
end
remotes:GetAttributeChangedSignal("GoalCount"):Connect(refreshGoal)
remotes:GetAttributeChangedSignal("GoalTarget"):Connect(refreshGoal)
refreshGoal()
