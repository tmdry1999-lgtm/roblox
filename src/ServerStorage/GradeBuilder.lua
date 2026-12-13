--!strict
-- 학년(코스 + 교실) 절차적 생성기. 학년 번호만 넣으면 테마·난이도가 공식으로 정해진다.
local CollectionService = game:GetService("CollectionService")

local GradeBuilder = {}

GradeBuilder.FLOOR_Y = 20
GradeBuilder.ROOM = 48

local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end
local M = Enum.Material

-- 1~10 테마. 11학년부터는 다시 1번부터 순환 (추후 확장)
GradeBuilder.Themes = {
	[0] = { name = "입학 교실", shape = "Block", colors = { rgb(240, 240, 240) }, material = M.SmoothPlastic,
		wall = rgb(255, 236, 200), floor = rgb(190, 140, 95), floorMat = M.WoodPlanks },
	{ name = "크레용 교실", shape = "Block", material = M.SmoothPlastic,
		colors = { rgb(255, 105, 97), rgb(255, 180, 80), rgb(255, 230, 90), rgb(120, 210, 120), rgb(100, 170, 255), rgb(190, 130, 255) },
		wall = rgb(255, 225, 170), floor = rgb(210, 160, 110), floorMat = M.WoodPlanks },
	{ name = "색연필 교실", shape = "Log", material = M.SmoothPlastic,
		colors = { rgb(230, 60, 60), rgb(40, 120, 230), rgb(40, 170, 80), rgb(250, 200, 40), rgb(150, 80, 200) },
		wall = rgb(180, 220, 255), floor = rgb(200, 170, 130), floorMat = M.WoodPlanks },
	{ name = "공책 교실", shape = "Block", material = M.SmoothPlastic,
		colors = { rgb(250, 250, 250), rgb(170, 200, 255) },
		wall = rgb(235, 240, 255), floor = rgb(160, 180, 210), floorMat = M.SmoothPlastic },
	{ name = "지우개 교실", shape = "Block", material = M.Fabric,
		colors = { rgb(255, 160, 180), rgb(110, 160, 230), rgb(255, 255, 255) },
		wall = rgb(255, 205, 215), floor = rgb(220, 200, 210), floorMat = M.Fabric },
	{ name = "자와 각도기 교실", shape = "Block", material = M.Wood,
		colors = { rgb(245, 205, 80), rgb(230, 180, 60) },
		wall = rgb(255, 238, 160), floor = rgb(180, 140, 80), floorMat = M.Wood },
	{ name = "도서관", shape = "Book", material = M.SmoothPlastic,
		colors = { rgb(150, 40, 40), rgb(30, 80, 50), rgb(40, 50, 110), rgb(120, 80, 40) },
		wall = rgb(110, 75, 45), floor = rgb(90, 55, 30), floorMat = M.WoodPlanks },
	{ name = "음악실", shape = "Key", material = M.SmoothPlastic,
		colors = { rgb(245, 245, 245) },
		wall = rgb(45, 45, 70), floor = rgb(120, 30, 40), floorMat = M.Carpet },
	{ name = "미술실", shape = "Disk", material = M.SmoothPlastic,
		colors = { rgb(255, 80, 80), rgb(255, 200, 0), rgb(60, 200, 255), rgb(120, 230, 90), rgb(255, 120, 220) },
		wall = rgb(250, 250, 245), floor = rgb(200, 200, 200), floorMat = M.Concrete },
	{ name = "과학실", shape = "Disk", material = M.Glass,
		colors = { rgb(90, 255, 140), rgb(80, 220, 255) },
		wall = rgb(205, 245, 225), floor = rgb(150, 160, 165), floorMat = M.DiamondPlate },
	{ name = "컴퓨터실", shape = "Block", material = M.Neon,
		colors = { rgb(0, 150, 255), rgb(0, 230, 200) },
		wall = rgb(25, 30, 45), floor = rgb(40, 45, 60), floorMat = M.Metal },
}

function GradeBuilder.ThemeFor(n: number)
	if n <= 0 then return GradeBuilder.Themes[0] end
	return GradeBuilder.Themes[((n - 1) % 10) + 1]
end

GradeBuilder.HALL_W = 16 -- 복도 폭 (교실 문 폭과 동일)
GradeBuilder.SEG = 6     -- 복도 바닥 타일 길이

-- 지식→속도, 필요 지식, 학년→맵 공식은 클라이언트도 쓰므로 ReplicatedStorage.GameData에 있다
local GameData = require(game:GetService("ReplicatedStorage"):WaitForChild("GameData"))
GradeBuilder.WalkSpeedFor = GameData.WalkSpeedFor
GradeBuilder.RequiredKnowledge = GameData.RequiredKnowledge
GradeBuilder.MAX_GRADE_MAP = GameData.MAP_GRADES -- 실제로 만드는 학년 맵 수 (11학년부터는 1학년 맵 재사용)

-- 난이도 공식: 필요 지식을 먼저 정하고, 그 지식의 속도 = 괴물 속도. 점프 요소는 조금만
function GradeBuilder.Difficulty(n: number)
	local required = GradeBuilder.RequiredKnowledge(n)
	return {
		length = 120 + 20 * n,              -- 복도 길이
		requiredKnowledge = required,
		chaserSpeed = math.floor(GradeBuilder.WalkSpeedFor(required)), -- 1학년 25 → 10학년 77
		headStart = 8,                      -- 추격 시작 시 거리 (짧게: 속도가 모자라면 못 버티게)
		hurdles = math.floor(n / 2),        -- 낮은 허들 수
		hurdleHeight = 1.5 + 0.15 * n,
		pits = if n >= 4 then math.floor((n - 2) / 2) else 0, -- 바닥 구멍(타일 1칸) 수
	}
end

local function newPart(size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	return p
end

local function addSurfaceText(part: BasePart, face: Enum.NormalId, text: string, textColor: Color3, bg: Color3?)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = if bg then 0 else 1
	label.BackgroundColor3 = bg or Color3.new()
	label.TextColor3 = textColor
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.Text = text
	label.Parent = gui
	gui.Parent = part
end

local DARK = Color3.fromRGB(25, 25, 30)

local function tileColor(theme, i: number): Color3
	if theme.shape == "Key" then
		return if i % 2 == 0 then DARK else Color3.fromRGB(245, 245, 245)
	end
	return theme.colors[((i - 1) % #theme.colors) + 1]
end

-- 낮은 허들 (테마 모양: 색연필=눕힌 원기둥, 도서관=책, 음악실=검은 건반 등)
local function makeHurdle(parent: Instance, theme, i: number, zc: number, h: number)
	local W, Y = GradeBuilder.HALL_W, GradeBuilder.FLOOR_Y
	local color = if theme.shape == "Key" then DARK else theme.colors[(i % #theme.colors) + 1]
	local p: Part
	if theme.shape == "Log" then
		p = newPart(Vector3.new(W, h, h), CFrame.new(0, Y + h / 2, zc), color, theme.material)
		p.Shape = Enum.PartType.Cylinder
	else
		p = newPart(Vector3.new(W, h, 1.6), CFrame.new(0, Y + h / 2, zc), color, theme.material)
		if theme.shape == "Book" then
			local pages = newPart(Vector3.new(W + 0.1, h * 0.6, 1.0), p.CFrame, Color3.fromRGB(245, 240, 225), Enum.Material.SmoothPlastic)
			pages.CanCollide = false
			pages.Name = "Pages"
			pages.Parent = p
		end
	end
	p.Name = "Hurdle" .. i
	p.Parent = parent
end

local function deskColor(tier: number): Color3
	local t = math.clamp((tier - 1) / 11, 0, 1)
	return Color3.fromRGB(150, 100, 60):Lerp(Color3.fromRGB(255, 205, 50), t)
end

local function makeDesk(parent: Instance, x: number, z: number, tier: number, required: number)
	local Y = GradeBuilder.FLOOR_Y
	local desk = Instance.new("Model")
	desk.Name = "Desk_x" .. tier
	local tableTop = newPart(Vector3.new(2.6, 0.4, 5), CFrame.new(x, Y + 2.8, z), deskColor(tier), Enum.Material.Wood)
	tableTop.Name = "Top"
	tableTop.Parent = desk
	local body = newPart(Vector3.new(2.2, 2.6, 4.6), CFrame.new(x, Y + 1.3, z), Color3.fromRGB(90, 90, 100), Enum.Material.Metal)
	body.Name = "Body"
	body.Parent = desk
	local seatPos = Vector3.new(x + 2.8, Y + 1, z)
	local seat = Instance.new("Seat")
	seat.Anchored = true
	seat.Size = Vector3.new(2.4, 1, 2.4)
	seat.CFrame = CFrame.lookAt(seatPos, seatPos + Vector3.new(-1, 0, 0))
	seat.Color = deskColor(tier)
	seat.Material = Enum.Material.Wood
	seat.TopSurface = Enum.SurfaceType.Smooth
	seat.Name = "Seat"
	seat:SetAttribute("DeskTier", tier)
	seat:SetAttribute("RequiredCorrect", required)
	CollectionService:AddTag(seat, "Desk")
	seat.Parent = desk

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(140, 40)
	bb.StudsOffset = Vector3.new(0, 3, 0)
	bb.MaxDistance = 40
	bb.AlwaysOnTop = false
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextColor3 = deskColor(tier)
	label.TextStrokeTransparency = 0.3
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.Text = if required > 0 then string.format("책상 x%d\n정답 %d개 필요", tier, required) else string.format("책상 x%d", tier)
	label.Parent = bb
	bb.Parent = tableTop

	desk.Parent = parent
end

-- 교실(안전지대) 생성. z0 = 교실 시작 z
function GradeBuilder.BuildClassroom(parent: Instance, n: number, z0: number)
	local theme = GradeBuilder.ThemeFor(n)
	local R, Y = GradeBuilder.ROOM, GradeBuilder.FLOOR_Y
	local cz = z0 + R / 2
	local room = Instance.new("Folder")
	room.Name = "Classroom"

	local floor = newPart(Vector3.new(R, 2, R), CFrame.new(0, Y - 1, cz), theme.floor, theme.floorMat)
	floor.Name = "Floor"
	floor:SetAttribute("Grade", n)
	CollectionService:AddTag(floor, "ClassroomFloor")
	floor.Parent = room

	for _, sx in { -1, 1 } do
		local wall = newPart(Vector3.new(1, 14, R), CFrame.new(sx * (R / 2 + 0.5), Y + 7, cz), theme.wall, Enum.Material.SmoothPlastic)
		wall.Name = "SideWall"
		wall.Parent = room
	end

	-- 앞/뒤 벽 (문 너비 16). 입학 교실은 뒤가 막혀 있음
	local function doorWall(zEdge: number, withDoor: boolean, signText: string?)
		if not withDoor then
			local w = newPart(Vector3.new(R + 2, 14, 1), CFrame.new(0, Y + 7, zEdge), theme.wall, Enum.Material.SmoothPlastic)
			w.Name = "EndWall"
			w.Parent = room
			return
		end
		for _, sx in { -1, 1 } do
			local w = newPart(Vector3.new(17, 14, 1), CFrame.new(sx * 16.5, Y + 7, zEdge), theme.wall, Enum.Material.SmoothPlastic)
			w.Name = "DoorWall"
			w.Parent = room
		end
		local lintel = newPart(Vector3.new(16, 4, 1), CFrame.new(0, Y + 12, zEdge), theme.wall, Enum.Material.SmoothPlastic)
		lintel.Name = "Sign"
		lintel.Parent = room
		if signText then
			addSurfaceText(lintel, Enum.NormalId.Front, signText, Color3.new(1, 1, 1), Color3.fromRGB(40, 60, 90))
		end
	end
	doorWall(z0, n > 0, if n > 0 then string.format("%d학년 · %s", n, theme.name) else nil)
	doorWall(z0 + R, true, string.format("%d학년으로 →\n필요 지식 %d", n + 1, GradeBuilder.RequiredKnowledge(n + 1)))

	-- 칠판 (왼쪽 벽)
	local frame = newPart(Vector3.new(0.4, 9.2, 21.2), CFrame.new(-R / 2 + 0.2, Y + 6.5, cz), Color3.fromRGB(120, 80, 45), Enum.Material.Wood)
	frame.Name = "BoardFrame"
	frame.Parent = room
	local board = newPart(Vector3.new(0.3, 8, 20), CFrame.new(-R / 2 + 0.45, Y + 6.5, cz), Color3.fromRGB(30, 70, 45), Enum.Material.Slate)
	board.Name = "Blackboard"
	local grade = math.max(n, 1)
	board:SetAttribute("Grade", grade)
	CollectionService:AddTag(board, "Blackboard")
	addSurfaceText(board, Enum.NormalId.Right, string.format("%d학년 칠판\n문제를 풀고 강해지자!", grade), Color3.fromRGB(240, 240, 230))
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "문제 풀기"
	prompt.ObjectText = string.format("%d학년 칠판", grade)
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = board
	board.Parent = room

	-- 책상 6개 (오른쪽, 칠판을 바라봄)
	local tiers = if n == 0 then { 1, 1, 1, 1, 2, 2 } else { n, n, n + 1, n + 1, n + 2, n + 2 }
	local idx = 0
	for _, x in { 8, 16 } do
		for _, dz in { -12, 0, 12 } do
			idx += 1
			local tier = tiers[idx]
			makeDesk(room, x, cz + dz, tier, (tier - 1) * 2)
		end
	end

	local spawnPoint = newPart(Vector3.new(4, 1, 4), CFrame.new(-8, Y + 3, cz), Color3.new(), Enum.Material.SmoothPlastic)
	spawnPoint.Name = "SpawnPoint"
	spawnPoint.Transparency = 1
	spawnPoint.CanCollide = false
	spawnPoint.CanQuery = false
	spawnPoint.CanTouch = false
	spawnPoint.Parent = room

	GradeBuilder.Decorate(room, n, z0)
	room.Parent = parent
	return z0 + R
end

-- 코스(숙제 괴물 추격 복도) 생성. 반환: 코스 끝 z (다음 교실 시작)
function GradeBuilder.BuildCourse(parent: Instance, n: number, zStart: number)
	local theme = GradeBuilder.ThemeFor(n)
	local diff = GradeBuilder.Difficulty(n)
	local rng = Random.new(n * 7919)
	local Y, W, SEG = GradeBuilder.FLOOR_Y, GradeBuilder.HALL_W, GradeBuilder.SEG
	local course = Instance.new("Folder")
	course.Name = "Course"

	local segCount = math.floor(diff.length / SEG)
	local length = segCount * SEG

	-- 허들/구멍 배치: 앞 3칸·뒤 2칸은 안전, 서로 붙지 않게
	local feature: { [number]: string } = {}
	local function place(kind: string, count: number)
		local tries = 0
		while count > 0 and tries < 300 do
			tries += 1
			local i = rng:NextInteger(4, segCount - 2)
			if not feature[i] and not feature[i - 1] and not feature[i + 1] then
				feature[i] = kind
				count -= 1
			end
		end
	end
	place("pit", diff.pits)
	place("hurdle", diff.hurdles)

	local tileMat = if theme.material == Enum.Material.Neon then Enum.Material.SmoothPlastic else theme.material
	for i = 1, segCount do
		local zc = zStart + (i - 0.5) * SEG
		if feature[i] ~= "pit" then
			local tile = newPart(Vector3.new(W, 2, SEG), CFrame.new(0, Y - 1, zc), tileColor(theme, i), tileMat)
			tile.Name = "Floor" .. i
			tile.Parent = course
			if feature[i] == "hurdle" then
				makeHurdle(course, theme, i, zc, diff.hurdleHeight)
			end
		end
	end

	for _, sx in { -1, 1 } do
		local wall = newPart(Vector3.new(1, 10, length), CFrame.new(sx * (W / 2 + 0.5), Y + 5, zStart + length / 2), theme.wall, Enum.Material.SmoothPlastic)
		wall.Name = "HallWall"
		wall.Parent = course
	end

	-- 복도 벽 포스터 (양쪽 번갈아)
	local side = 1
	for pz = zStart + 12, zStart + length - 12, 24 do
		local frame = newPart(Vector3.new(0.15, 3.9, 3.4), CFrame.new(side * (W / 2 - 0.08), Y + 5, pz), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
		frame.CanCollide = false
		frame.Name = "PosterFrame"
		frame.Parent = course
		local poster = newPart(Vector3.new(0.15, 3.5, 3), CFrame.new(side * (W / 2 - 0.16), Y + 5, pz), theme.colors[(math.floor(pz) % #theme.colors) + 1], Enum.Material.SmoothPlastic)
		poster.CanCollide = false
		poster.Name = "Poster"
		poster.Parent = course
		side = -side
	end

	course:SetAttribute("Grade", n)
	course:SetAttribute("StartZ", zStart)
	course:SetAttribute("EndZ", zStart + length)
	course:SetAttribute("ChaserSpeed", diff.chaserSpeed)
	course:SetAttribute("HeadStart", diff.headStart)
	course:SetAttribute("RequiredKnowledge", diff.requiredKnowledge)
	CollectionService:AddTag(course, "Course")
	course.Parent = parent
	return zStart + length
end

-- 숙제 괴물: 종이 더미 + 화난 눈. 학년이 오를수록 커지고 붉어짐. +Z 방향을 바라봄
function GradeBuilder.BuildChaser(n: number): Model
	local model = Instance.new("Model")
	model.Name = "HomeworkMonster"
	local s = 1 + 0.08 * (math.min(n, 13) - 1) -- 복도 폭을 넘지 않게 13학년 크기에서 멈춤
	local w, d = 9 * s, 6 * s
	local sheetH = 1.4 * s
	local sheets = 6
	local tint = Color3.fromRGB(250, 248, 235):Lerp(Color3.fromRGB(255, 120, 110), math.clamp((n - 1) / 12, 0, 1))
	local rng = Random.new(n)

	local root = newPart(Vector3.new(1, 1, 1), CFrame.new(0, 0, 0), Color3.new(), Enum.Material.SmoothPlastic)
	root.Name = "Root"
	root.Transparency = 1
	root.Parent = model
	model.PrimaryPart = root

	local function deco(size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?, shape: Enum.PartType?): Part
		local p = newPart(size, cf, color, mat or Enum.Material.SmoothPlastic)
		if shape then p.Shape = shape end
		p.Parent = model
		return p
	end

	for i = 1, sheets do
		local y = (i - 0.5) * sheetH
		local yaw = math.rad(rng:NextNumber(-8, 8))
		local c = if i % 2 == 0 then tint else tint:Lerp(Color3.new(1, 1, 1), 0.4)
		deco(Vector3.new(w, sheetH * 0.95, d), CFrame.new(0, y, 0) * CFrame.Angles(0, yaw, 0), c).Name = "Sheet"
	end
	local top = sheets * sheetH

	-- 앞면(+Z) 글씨
	local front = deco(Vector3.new(w * 0.55, sheetH * 1.6, 0.2), CFrame.new(0, sheetH * 1.3, d / 2 + 0.9), Color3.fromRGB(255, 250, 200))
	front.Name = "Label"
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
	local tl = Instance.new("TextLabel")
	tl.Size = UDim2.fromScale(1, 1)
	tl.BackgroundTransparency = 1
	tl.TextScaled = true
	tl.Font = Enum.Font.FredokaOne
	tl.TextColor3 = Color3.fromRGB(220, 40, 40)
	tl.Text = "숙제!!"
	tl.Parent = gui
	gui.Parent = front

	-- 눈·눈썹·입
	for _, sx in { -1, 1 } do
		local ex = sx * w * 0.22
		local eyeY = top - sheetH * 1.6
		deco(Vector3.new(2.2 * s, 2.2 * s, 2.2 * s), CFrame.new(ex, eyeY, d / 2), Color3.new(1, 1, 1), nil, Enum.PartType.Ball).Name = "Eye"
		deco(Vector3.new(1 * s, 1 * s, 1 * s), CFrame.new(ex, eyeY, d / 2 + 0.8 * s), DARK, nil, Enum.PartType.Ball).Name = "Pupil"
		deco(Vector3.new(2.6 * s, 0.5 * s, 0.5 * s), CFrame.new(ex, eyeY + 1.6 * s, d / 2 + 0.3) * CFrame.Angles(0, 0, sx * math.rad(25)), DARK).Name = "Brow"
	end
	deco(Vector3.new(w * 0.4, 0.8 * s, 0.4), CFrame.new(0, top - sheetH * 3, d / 2 + 0.2), Color3.fromRGB(150, 30, 40)).Name = "Mouth"

	-- 머리 위 연필 두 자루
	for _, sx in { -1, 1 } do
		local pencil = deco(Vector3.new(6 * s, 0.8 * s, 0.8 * s), CFrame.new(sx * w * 0.25, top + 2 * s, 0) * CFrame.Angles(0, 0, math.rad(90 + sx * 20)), Color3.fromRGB(250, 200, 40), nil, Enum.PartType.Cylinder)
		pencil.Name = "Pencil"
	end

	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
		end
	end
	model:SetAttribute("HalfDepth", d / 2)
	return model
end

-- 학년 1개 = 코스 + 교실. 반환: 교실 끝 z
function GradeBuilder.BuildGrade(root: Instance, n: number, zStart: number)
	local model = Instance.new("Folder")
	model.Name = "Grade_" .. n
	model:SetAttribute("Grade", n)
	local z = zStart
	if n > 0 then
		z = GradeBuilder.BuildCourse(model, n, z)
	end
	local zEnd = GradeBuilder.BuildClassroom(model, n, z)
	model.Parent = root
	return zEnd
end

-- ===== 교실 꾸미기 =====
local VERT = CFrame.Angles(0, 0, math.rad(90)) -- 원기둥 축(X)을 세로(Y)로
local PROPS = { "crayons", "pencils", "notebooks", "eraser", "ruler", "bookshelf", "piano", "easel", "flask", "computer" }

local function deco(parent: Instance, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?, shape: Enum.PartType?, noCollide: boolean?): Part
	local p = newPart(size, cf, color, mat or Enum.Material.SmoothPlastic)
	if shape then p.Shape = shape end
	if noCollide then
		p.CanCollide = false
		p.CanQuery = false
	end
	p.Parent = parent
	return p
end

-- 학년 테마 소품 (교실 왼쪽 안쪽 구석)
local propBuilders = {}
function propBuilders.crayons(f, x, z, Y)
	for i, c in { rgb(255, 80, 80), rgb(255, 180, 60), rgb(255, 230, 80), rgb(100, 200, 100), rgb(90, 150, 255) } do
		local px, h = x + (i - 3) * 1.6, 5 + (i % 3)
		deco(f, Vector3.new(h, 1.4, 1.4), CFrame.new(px, Y + h / 2, z) * VERT, c, nil, Enum.PartType.Cylinder)
		deco(f, Vector3.new(1.1, 1.1, 1.1), CFrame.new(px, Y + h + 0.3, z), c, nil, Enum.PartType.Ball, true)
	end
end
function propBuilders.pencils(f, x, z, Y)
	for i = -1, 1 do
		local h = 8 + i
		deco(f, Vector3.new(h, 1.3, 1.3), CFrame.new(x + i * 2, Y + h / 2, z) * VERT, rgb(250, 200, 40), nil, Enum.PartType.Cylinder)
		deco(f, Vector3.new(1, 1.3, 1.3), CFrame.new(x + i * 2, Y + h + 0.5, z) * VERT, rgb(255, 150, 170), nil, Enum.PartType.Cylinder, true)
	end
end
function propBuilders.notebooks(f, x, z, Y)
	for i, c in { rgb(90, 140, 230), rgb(240, 110, 110), rgb(110, 200, 130), rgb(250, 210, 80) } do
		deco(f, Vector3.new(5, 0.8, 4), CFrame.new(x, Y + 0.4 + (i - 1) * 0.8, z) * CFrame.Angles(0, math.rad(i * 9), 0), c)
	end
end
function propBuilders.eraser(f, x, z, Y)
	deco(f, Vector3.new(5, 3, 3), CFrame.new(x, Y + 1.5, z), rgb(255, 170, 190), Enum.Material.Fabric)
	deco(f, Vector3.new(3, 3.1, 3.1), CFrame.new(x + 1.1, Y + 1.5, z), rgb(70, 120, 220), nil, nil, true)
end
function propBuilders.ruler(f, x, z, Y)
	deco(f, Vector3.new(1.4, 10, 0.4), CFrame.new(x, Y + 5, z) * CFrame.Angles(0, 0, math.rad(12)), rgb(245, 205, 80), Enum.Material.Wood)
	deco(f, Vector3.new(0.4, 6, 6), CFrame.new(x + 3, Y + 3, z) * CFrame.Angles(0, math.rad(90), 0) * VERT, rgb(150, 220, 200), Enum.Material.Glass, Enum.PartType.Cylinder).Transparency = 0.3
end
function propBuilders.bookshelf(f, x, z, Y)
	deco(f, Vector3.new(6.4, 8, 1.2), CFrame.new(x, Y + 4, z + 1), rgb(110, 70, 40), Enum.Material.Wood)
	local cols = { rgb(150, 40, 40), rgb(30, 80, 50), rgb(40, 50, 110), rgb(200, 150, 50) }
	for row = 0, 2 do
		for i = 0, 5 do
			deco(f, Vector3.new(0.8, 1.8, 1.2), CFrame.new(x - 2.5 + i, Y + 1.2 + row * 2.6, z), cols[(i + row) % 4 + 1], nil, nil, true)
		end
	end
end
function propBuilders.piano(f, x, z, Y)
	deco(f, Vector3.new(6, 3, 3), CFrame.new(x, Y + 1.5, z), rgb(25, 25, 30))
	deco(f, Vector3.new(5.6, 0.3, 1), CFrame.new(x, Y + 3.15, z - 1), rgb(245, 245, 245), nil, nil, true)
	deco(f, Vector3.new(6, 3, 0.6), CFrame.new(x, Y + 4.5, z + 1.2), rgb(25, 25, 30))
end
function propBuilders.easel(f, x, z, Y)
	for _, dx in { -1.2, 1.2 } do
		deco(f, Vector3.new(0.3, 7, 0.3), CFrame.new(x + dx, Y + 3.5, z), rgb(140, 95, 55), Enum.Material.Wood, nil, true)
	end
	deco(f, Vector3.new(4, 4.5, 0.3), CFrame.new(x, Y + 5, z - 0.3), rgb(250, 250, 245))
	for i, c in { rgb(255, 80, 80), rgb(255, 200, 0), rgb(60, 200, 255), rgb(120, 230, 90) } do
		deco(f, Vector3.new(0.9, 0.9, 0.9), CFrame.new(x - 1.4 + (i - 1) * 0.95, Y + 5 + (i % 2) * 0.8, z - 0.5), c, nil, Enum.PartType.Ball, true)
	end
end
function propBuilders.flask(f, x, z, Y)
	deco(f, Vector3.new(4.5, 3.4, 3.4), CFrame.new(x, Y + 2.25, z) * VERT, rgb(200, 240, 255), Enum.Material.Glass, Enum.PartType.Cylinder).Transparency = 0.5
	deco(f, Vector3.new(2.4, 3, 3), CFrame.new(x, Y + 1.3, z) * VERT, rgb(90, 255, 140), Enum.Material.Neon, Enum.PartType.Cylinder, true)
	for i = 1, 3 do
		deco(f, Vector3.new(0.6, 0.6, 0.6), CFrame.new(x + (i - 2) * 0.8, Y + 4.8 + i * 0.6, z), rgb(170, 255, 200), Enum.Material.Neon, Enum.PartType.Ball, true)
	end
end
function propBuilders.computer(f, x, z, Y)
	deco(f, Vector3.new(5, 3, 3), CFrame.new(x, Y + 1.5, z), rgb(70, 75, 90), Enum.Material.Metal)
	deco(f, Vector3.new(4, 3, 0.4), CFrame.new(x, Y + 4.6, z + 0.6), rgb(20, 20, 25))
	deco(f, Vector3.new(3.6, 2.6, 0.1), CFrame.new(x, Y + 4.6, z + 0.35), rgb(0, 170, 255), Enum.Material.Neon, nil, true)
end

function GradeBuilder.Decorate(room: Instance, n: number, z0: number)
	local theme = GradeBuilder.ThemeFor(n)
	local R, Y = GradeBuilder.ROOM, GradeBuilder.FLOOR_Y
	local cz = z0 + R / 2
	local f = Instance.new("Folder")
	f.Name = "Decor"
	local white = rgb(250, 250, 250)

	-- 창문 3개 (오른쪽 벽)
	for _, dz in { -14, 0, 14 } do
		deco(f, Vector3.new(0.3, 6.6, 8.6), CFrame.new(R / 2 - 0.1, Y + 7, cz + dz), white, nil, nil, true)
		deco(f, Vector3.new(0.3, 6, 8), CFrame.new(R / 2 - 0.25, Y + 7, cz + dz), rgb(170, 220, 255), Enum.Material.Glass, nil, true).Transparency = 0.3
		deco(f, Vector3.new(0.35, 6, 0.3), CFrame.new(R / 2 - 0.4, Y + 7, cz + dz), white, nil, nil, true)
		deco(f, Vector3.new(0.35, 0.3, 8), CFrame.new(R / 2 - 0.4, Y + 7, cz + dz), white, nil, nil, true)
	end

	-- 벽시계 (출구 벽 안쪽, 10시 10분)
	local clockZ = z0 + R - 0.6
	local clockC = Vector3.new(-16, Y + 10, clockZ)
	deco(f, Vector3.new(0.2, 3.6, 3.6), CFrame.new(clockC + Vector3.new(0, 0, 0.05)) * CFrame.Angles(0, math.rad(90), 0), rgb(40, 40, 50), nil, Enum.PartType.Cylinder, true)
	deco(f, Vector3.new(0.2, 3.1, 3.1), CFrame.new(clockC - Vector3.new(0, 0, 0.1)) * CFrame.Angles(0, math.rad(90), 0), white, nil, Enum.PartType.Cylinder, true)
	deco(f, Vector3.new(0.18, 0.9, 0.1), CFrame.new(clockC - Vector3.new(0, 0, 0.25)) * CFrame.Angles(0, 0, math.rad(60)) * CFrame.new(0, 0.45, 0), rgb(30, 30, 30), nil, nil, true)
	deco(f, Vector3.new(0.14, 1.3, 0.1), CFrame.new(clockC - Vector3.new(0, 0, 0.28)) * CFrame.Angles(0, 0, math.rad(-60)) * CFrame.new(0, 0.65, 0), rgb(30, 30, 30), nil, nil, true)

	-- 게시판 2개 (칠판 양옆) + 알림종이
	local rng = Random.new(n + 100)
	for _, dz in { -17, 17 } do
		deco(f, Vector3.new(0.3, 5, 7), CFrame.new(-R / 2 + 0.15, Y + 6.5, cz + dz), rgb(200, 160, 110), Enum.Material.Fabric, nil, true)
		for i = 1, 4 do
			local c = theme.colors[rng:NextInteger(1, #theme.colors)]:Lerp(white, 0.3)
			deco(f, Vector3.new(0.1, 1.4, 1.4), CFrame.new(-R / 2 + 0.35, Y + 5.5 + (i % 2) * 2, cz + dz - 2.4 + (i - 1) * 1.6) * CFrame.Angles(math.rad(rng:NextNumber(-10, 10)), 0, 0), c, nil, nil, true)
		end
	end

	-- 교탁
	deco(f, Vector3.new(3, 3.5, 6), CFrame.new(-18, Y + 1.75, cz), rgb(150, 100, 60), Enum.Material.Wood)
	deco(f, Vector3.new(3.4, 0.3, 6.4), CFrame.new(-18, Y + 3.65, cz), rgb(180, 130, 80), Enum.Material.Wood)

	-- 사물함 (입구 쪽 벽)
	for i = 0, 4 do
		local c = theme.colors[(i % #theme.colors) + 1]
		deco(f, Vector3.new(2.8, 6, 1.6), CFrame.new(10 + i * 3, Y + 3, z0 + 1.3), c, Enum.Material.Metal)
		deco(f, Vector3.new(1.6, 0.25, 0.1), CFrame.new(10 + i * 3, Y + 5, z0 + 2.15), rgb(40, 40, 40), nil, nil, true)
	end

	-- 학년 테마 소품
	if n > 0 then
		local prop = PROPS[((n - 1) % #PROPS) + 1]
		propBuilders[prop](f, -18, cz + 17, Y)
	end

	f.Parent = room
end

-- 땅(운동장 잔디) + 나무. 땅 윗면은 Y=-8 (낙하 판정 Y<0보다 아래)
function GradeBuilder.BuildScenery(root: Instance, zEnd: number)
	local f = Instance.new("Folder")
	f.Name = "Scenery"
	local seg = 1600
	local total = zEnd + 400
	for i = 0, math.ceil(total / seg) - 1 do
		local g = newPart(Vector3.new(800, 2, seg), CFrame.new(0, -9, -200 + seg * (i + 0.5)), rgb(110, 180, 90), Enum.Material.Grass)
		g.Name = "Ground"
		g.Parent = f
	end
	local rng = Random.new(42)
	for z = -100, zEnd + 100, 50 do
		for _, sx in { -1, 1 } do
			local x = sx * rng:NextNumber(40, 90)
			local tz = z + rng:NextNumber(-10, 10)
			local h = rng:NextNumber(18, 30)
			local trunk = newPart(Vector3.new(3, h, 3), CFrame.new(x, -8 + h / 2, tz), rgb(120, 85, 55), Enum.Material.Wood)
			trunk.Name = "Trunk"
			trunk.Parent = f
			local s = h * 0.7
			local leaves = newPart(Vector3.new(s, s, s), CFrame.new(x, -8 + h + s * 0.3, tz), rgb(70, 160, 70):Lerp(rgb(130, 200, 80), rng:NextNumber()), Enum.Material.Grass)
			leaves.Shape = Enum.PartType.Ball
			leaves.Name = "Leaves"
			leaves.Parent = f
		end
	end
	f.Parent = root
end

return GradeBuilder
