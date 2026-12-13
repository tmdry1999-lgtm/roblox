-- 서버·클라이언트 공용 데이터: 학용품 친구(펫), 효과음
local GameData = {}

local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end

-- 효과음 (Creator Store 무료 에셋. 바꾸려면 ID만 교체)
GameData.Sounds = {
	correct = "rbxassetid://134464238316794", -- 1 Up
	wrong = "rbxassetid://72577143736585",    -- Buzzer WRONG
	arrive = "rbxassetid://9067124098",      -- victory fanfare sfx+ (zapsplat)
	warn = "rbxassetid://9119879867",        -- Synth Whomps 9 (Pro Sound Effects)
	draw = "rbxassetid://3406813517",        -- Power_Up
}

GameData.PET_COST = 25 -- 필통 뽑기 1회 (칭찬 스티커)
GameData.MAX_EQUIP = 3 -- 따라다니는 친구 수 (가장 좋은 친구 자동 장착)

-- ===== 학년 공식 (서버·클라이언트·맵 생성기 공용) =====
-- 학년은 끝없이 오르지만 맵은 1~10학년만 있다. 11학년은 1학년 맵, 12학년은 2학년 맵을 다시 쓴다.
GameData.MAP_GRADES = 10
GameData.SOFT_SPEED = 80     -- 이 속도를 넘는 부분은 완만하게(35%) 오름 (10학년까지는 영향 없음)
GameData.SOFT_RATE = 0.35
GameData.MAX_WALKSPEED = 250

-- 지식 → 이동 속도 (괴물 속도도 이 공식으로 역산)
function GameData.WalkSpeedFor(knowledge: number): number
	local s = 16 + 2.5 * math.sqrt(math.max(knowledge, 0) / 10)
	if s > GameData.SOFT_SPEED then
		s = GameData.SOFT_SPEED + (s - GameData.SOFT_SPEED) * GameData.SOFT_RATE
	end
	return math.min(GameData.MAX_WALKSPEED, s)
end

-- 학년 N을 통과하는 데 필요한 지식
function GameData.RequiredKnowledge(n: number): number
	return math.floor(150 * n ^ 1.6 / 10 + 0.5) * 10
end

-- 학년 → 실제 맵 번호(1~10, 0 = 입학 교실)
function GameData.PhysicalOf(g: number): number
	if g <= 0 then return 0 end
	return ((g - 1) % GameData.MAP_GRADES) + 1
end

-- 학년 → 회차(0 = 1~10학년, 1 = 11~20학년 ...)
function GameData.LapOf(g: number): number
	if g <= 0 then return 0 end
	return math.floor((g - 1) / GameData.MAP_GRADES)
end

-- 실제 교실 p(0 = 입학 교실)가 이 플레이어에게 몇 학년인지 (체크포인트 기준)
-- 예) 체크포인트 10: 10학년 교실 = 10, 입학 교실 = 10, 1학년 교실 = 11
function GameData.LogicalRoom(p: number, checkpoint: number): number
	local lap = GameData.LapOf(checkpoint + 1)
	if p <= 0 then return GameData.MAP_GRADES * lap end
	if checkpoint > 0 and p == GameData.PhysicalOf(checkpoint) then return checkpoint end
	return p + GameData.MAP_GRADES * lap
end

GameData.Rarities = {
	{ id = "common", name = "일반", weight = 55, color = rgb(210, 210, 210) },
	{ id = "uncommon", name = "고급", weight = 30, color = rgb(110, 215, 120) },
	{ id = "rare", name = "희귀", weight = 11, color = rgb(90, 160, 255) },
	{ id = "epic", name = "영웅", weight = 3, color = rgb(190, 110, 255) },
	{ id = "legend", name = "전설", weight = 1, color = rgb(255, 200, 40) },
}

-- bonus: 성장 배수에 더해짐 (0.1 = +10%)
GameData.Pets = {
	{ id = "pencil", name = "연필", rarity = "common", bonus = 0.1 },
	{ id = "eraser", name = "지우개", rarity = "common", bonus = 0.1 },
	{ id = "ruler", name = "자", rarity = "uncommon", bonus = 0.25 },
	{ id = "crayon", name = "색연필", rarity = "uncommon", bonus = 0.25 },
	{ id = "protractor", name = "각도기", rarity = "rare", bonus = 0.5 },
	{ id = "globe", name = "지구본", rarity = "epic", bonus = 1.0 },
	{ id = "goldpencil", name = "황금 연필", rarity = "legend", bonus = 2.0 },
}

GameData.PetById = {}
for _, p in GameData.Pets do GameData.PetById[p.id] = p end
GameData.RarityById = {}
for _, r in GameData.Rarities do GameData.RarityById[r.id] = r end

-- 가진 친구(개수) → 보너스가 큰 순서로 MAX_EQUIP개 (같은 친구 여러 개 가능)
function GameData.BestEquipped(owned: { [string]: number }): { string }
	local list = {}
	for id, count in owned do
		if GameData.PetById[id] then
			for _ = 1, math.min(count, GameData.MAX_EQUIP) do table.insert(list, id) end
		end
	end
	table.sort(list, function(a, b) return GameData.PetById[a].bonus > GameData.PetById[b].bonus end)
	local out = {}
	for i = 1, math.min(#list, GameData.MAX_EQUIP) do out[i] = list[i] end
	return out
end

function GameData.PetBonus(equipped: { string }): number
	local b = 0
	for _, id in equipped do b += GameData.PetById[id].bonus end
	return b
end

-- 친구 모델 (클라이언트에서 따라다니기용). 앞쪽 = -Z
local VERT = CFrame.Angles(0, 0, math.rad(90))
function GameData.BuildPetModel(id: string): Model
	local m = Instance.new("Model")
	m.Name = "Pet_" .. id
	local function part(size, cf, color, mat, shape)
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = mat or Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		if shape then p.Shape = shape end
		p.Parent = m
		return p
	end
	local body
	if id == "pencil" or id == "goldpencil" or id == "crayon" then
		local c = if id == "goldpencil" then rgb(255, 205, 50) elseif id == "crayon" then rgb(230, 70, 70) else rgb(250, 200, 40)
		local mat = if id == "goldpencil" then Enum.Material.Neon else nil
		body = part(Vector3.new(2.2, 0.8, 0.8), CFrame.new() * VERT, c, mat, Enum.PartType.Cylinder)
		part(Vector3.new(0.5, 0.8, 0.8), CFrame.new(0, 1.3, 0) * VERT, if id == "crayon" then rgb(255, 150, 150) else rgb(255, 150, 170), nil, Enum.PartType.Cylinder)
		part(Vector3.new(0.5, 0.5, 0.5), CFrame.new(0, -1.25, 0), rgb(60, 50, 40), nil, Enum.PartType.Ball)
		if id == "goldpencil" then
			local sp = Instance.new("Sparkles")
			sp.SparkleColor = rgb(255, 230, 120)
			sp.Parent = body
		end
	elseif id == "eraser" then
		body = part(Vector3.new(1.6, 1, 1), CFrame.new(), rgb(255, 170, 190), Enum.Material.Fabric)
		part(Vector3.new(0.9, 1.05, 1.05), CFrame.new(0.4, 0, 0), rgb(70, 120, 220))
	elseif id == "ruler" then
		body = part(Vector3.new(0.7, 2.6, 0.2), CFrame.new(), rgb(245, 205, 80), Enum.Material.Wood)
	elseif id == "protractor" then
		body = part(Vector3.new(0.2, 2, 2), CFrame.new() * CFrame.Angles(0, math.rad(90), 0), rgb(120, 230, 200), Enum.Material.Glass, Enum.PartType.Cylinder)
		body.Transparency = 0.3
	else -- globe
		body = part(Vector3.new(1.6, 1.6, 1.6), CFrame.new(0, 0.3, 0), rgb(60, 130, 230), nil, Enum.PartType.Ball)
		part(Vector3.new(1, 0.3, 0.3), CFrame.new(0, 0.3, 0) * CFrame.Angles(0, 0, math.rad(20)), rgb(90, 200, 90))
		part(Vector3.new(0.3, 1, 1), CFrame.new(0, -0.7, 0) * VERT, rgb(140, 100, 60), Enum.Material.Wood, Enum.PartType.Cylinder)
	end
	-- 눈
	for _, sx in { -1, 1 } do
		part(Vector3.new(0.32, 0.32, 0.32), CFrame.new(sx * 0.2, 0.35, -0.55), rgb(255, 255, 255), nil, Enum.PartType.Ball)
		part(Vector3.new(0.16, 0.16, 0.16), CFrame.new(sx * 0.2, 0.35, -0.7), rgb(20, 20, 20), nil, Enum.PartType.Ball)
	end
	-- 보이지 않는 기준 파트: 방향을 돌려도 세워 둔 모양이 유지됨
	local root = part(Vector3.new(0.2, 0.2, 0.2), CFrame.new(), rgb(0, 0, 0))
	root.Name = "Root"
	root.Transparency = 1
	m.PrimaryPart = root
	return m
end

return GameData
