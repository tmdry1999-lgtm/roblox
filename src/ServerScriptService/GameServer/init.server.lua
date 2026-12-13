-- 교실 시뮬레이터 서버: 지식 성장, 책상, 칠판 퀴즈, 체크포인트, 환생, 저장
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local HttpService = game:GetService("HttpService")

local QuizBank = require(script.QuizBank)
local Daily = require(script.Daily)
local GradeBuilder = require(ServerStorage.GradeBuilder)
local GameData = require(ReplicatedStorage:WaitForChild("GameData"))
local rng = Random.new()

local CONFIG = {
	TICK = 0.25,            -- 성장 계산 주기(초)
	STEP_GAIN = 1,          -- 이동 중 틱당 지식
	DESK_GAIN_PER_SEC = 2,  -- 책상 1배당 초당 지식
	BOOST_MULT = 2,
	BOOST_TIME = 60,
	WRONG_COOLDOWN = 5,
	REBIRTH_BONUS = 0.5,    -- 환생 1회당 영구 배수 +50%
	KILL_Y = 0,
	DESK_QUIZ_FIRST = 8,     -- 책상에 앉고 첫 문제까지(초)
	DESK_QUIZ_INTERVAL = 20, -- 답한 뒤 다음 책상 문제까지(초)
	DESK_BAN = 3,            -- 책상 문제 오답 시 책상 이용 금지(초)
	GOAL_BASE = 30,          -- 반 전체 목표 1단계 정답 수
	GOAL_STEP = 20,          -- 단계마다 늘어나는 정답 수
	GOAL_REWARD = 30,        -- 달성 시 모두에게 칭찬 스티커
	GOAL_BOOST_TIME = 120,
	CHASE_LAG = 0.05,        -- 괴물 출발 위치 보정(초): 서버가 받는 위치가 끊겨 들어오는 만큼의 여유
	CHASE_EASE = 0.92,       -- 필요 지식을 채운 플레이어를 쫓을 때 괴물의 실제 속도 비율 (허들에서 늦어져도 버틸 여유)
}

-- 연속 정답 콤보: 1번 x2, 2번 x2.5, 3번 이상 x3
local function comboMult(combo: number): number
	return math.min(3, 2 + 0.5 * (combo - 1))
end

local walkSpeedFor = GradeBuilder.WalkSpeedFor
local function rebirthCost(rebirths: number): number
	return 1000 * 2 ^ rebirths
end
-- 교실 도착 보상: 10학년까지는 1.25배씩, 그 뒤로는 완만하게 (11학년부터 맵 재사용)
local function arrivalReward(grade: number): number
	if grade <= 10 then return math.floor(5 * 1.25 ^ (grade - 1)) end
	return 37 + 4 * (grade - 10)
end

local MAP_GRADES = GameData.MAP_GRADES
local physicalOf = GameData.PhysicalOf
local lapOf = GameData.LapOf
local function quizReward(grade: number): number
	return 1 + math.floor(grade / 2)
end

-- 리모트
local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
local function remote(class: string, name: string)
	local r = Instance.new(class)
	r.Name = name
	r.Parent = remotes
	return r
end
local QuizOpen = remote("RemoteEvent", "QuizOpen")
local QuizAnswer = remote("RemoteEvent", "QuizAnswer")
local QuizResult = remote("RemoteEvent", "QuizResult")
local Notify = remote("RemoteEvent", "Notify")
local RebirthRF = remote("RemoteFunction", "Rebirth")
local Effect = remote("RemoteEvent", "Effect")
local DrawPetRF = remote("RemoteFunction", "DrawPet")
local TeleportRF = remote("RemoteFunction", "Teleport")
remotes.Parent = ReplicatedStorage

-- 게시 전(또는 API 접근 꺼짐)에는 저장 없이 동작
local storeOk, store = pcall(function()
	return DataStoreService:GetDataStore("SchoolSim_v1")
end)
if not storeOk then
	warn("[GameServer] DataStore 사용 불가, 저장 없이 진행:", store)
	store = nil
end
local school = workspace:WaitForChild("School")

type State = {
	knowledge: number, stickers: number, checkpoint: number, best: number,
	rebirths: number, correct: number, boostUntil: number, cooldownUntil: number,
	pending: { answer: number, grade: number, qtype: string, hint: string, correctText: string }?, loaded: boolean,
	weak: { [string]: number }, -- 유형별 누적 오답(맞히면 감소) → 복습 출제에 사용
	chase: any?,
	lastZ: number?,
	[string]: any, -- combo, boostMult, owned, equipped, petBonus, attendDay, attendDays, questDay, quests ...
}
local states: { [Player]: State } = {}

local function now() return workspace:GetServerTimeNow() end

-- 최종 배수 = 환생 × 학용품 친구 × 부스트(콤보)
local function multiplier(s: State): number
	local m = (1 + CONFIG.REBIRTH_BONUS * s.rebirths) * (1 + s.petBonus)
	if now() < s.boostUntil then m *= s.boostMult end
	return m
end

local function sync(player: Player, s: State)
	local ls = player:FindFirstChild("leaderstats")
	if ls then
		ls["지식"].Value = math.floor(s.knowledge)
		ls["칭찬 스티커"].Value = s.stickers
		ls["학년"].Value = s.best
	end
	player:SetAttribute("Knowledge", math.floor(s.knowledge))
	player:SetAttribute("Stickers", s.stickers)
	player:SetAttribute("Checkpoint", s.checkpoint)
	player:SetAttribute("Best", s.best)
	player:SetAttribute("Rebirths", s.rebirths)
	player:SetAttribute("Correct", s.correct)
	player:SetAttribute("BoostUntil", s.boostUntil)
	player:SetAttribute("RebirthCost", rebirthCost(s.rebirths))
	player:SetAttribute("Multiplier", multiplier(s))
	player:SetAttribute("Combo", s.combo)
	player:SetAttribute("BoostMult", s.boostMult)
	player:SetAttribute("PetBonus", s.petBonus)
end

local function syncPets(player: Player, s: State)
	s.equipped = GameData.BestEquipped(s.owned)
	s.petBonus = GameData.PetBonus(s.equipped)
	player:SetAttribute("Owned", HttpService:JSONEncode(s.owned))
	player:SetAttribute("Equipped", HttpService:JSONEncode(s.equipped))
	player:SetAttribute("PetBonus", s.petBonus)
end

local function syncQuests(player: Player, s: State)
	local list = {}
	for _, q in s.quests do
		table.insert(list, { text = q.text, p = math.floor(q.progress), t = q.target, d = q.done })
	end
	player:SetAttribute("Quests", HttpService:JSONEncode(list))
	player:SetAttribute("AttendDays", s.attendDays)
end

local function spawnCFrame(grade: number): CFrame
	local g = school:FindFirstChild("Grade_" .. physicalOf(grade)) or school:FindFirstChild("Grade_0")
	local sp = g.Classroom.SpawnPoint
	return sp.CFrame + Vector3.new(0, 2, 0)
end

local function sendToCheckpoint(player: Player)
	local s = states[player]
	local char = player.Character
	if s and char then
		-- 의자에 붙어 있으면 순간이동이 막히므로 먼저 일으켜 세움
		local hum = char:FindFirstChildOfClass("Humanoid")
		local seat = hum and hum.SeatPart
		local weld = seat and seat:FindFirstChild("SeatWeld")
		if weld then
			-- 클라이언트가 일어서기를 반영한 뒤에 이동해야 위치가 되돌아가지 않음
			weld:Destroy()
			hum.Sit = false
			task.delay(0.25, function()
				if player.Character == char then
					char:PivotTo(spawnCFrame(s.checkpoint))
				end
			end)
			return
		end
		char:PivotTo(spawnCFrame(s.checkpoint))
	end
end

-- 오늘의 숙제 진행 (asMax: 콤보처럼 최댓값으로 기록)
local function questAdd(player: Player, s: State, id: string, amount: number, asMax: boolean?)
	if not s.dailyReady then return end
	for _, q in s.quests do
		if q.id == id and not q.done then
			local before = math.floor(q.progress)
			q.progress = if asMax then math.max(q.progress, amount) else q.progress + amount
			if q.progress >= q.target then
				q.progress = q.target
				q.done = true
				s.stickers += Daily.QUEST_REWARD
				Notify:FireClient(player, string.format("📒 오늘의 숙제 완료! %s → 칭찬 스티커 +%d", q.text, Daily.QUEST_REWARD))
				Effect:FireClient(player, "quest")
				syncQuests(player, s)
			elseif math.floor(q.progress) ~= before then
				syncQuests(player, s)
			end
		end
	end
end

-- 날짜가 바뀌면 새 숙제 + 출석 도장
local function ensureDaily(player: Player, s: State)
	local today = Daily.Today()
	if s.questDay ~= today then
		s.questDay = today
		s.quests = Daily.Pick(today)
		syncQuests(player, s)
	end
	if s.attendDay ~= today then
		s.attendDay = today
		s.attendDays += 1
		local reward = Daily.AttendanceReward(s.attendDays)
		s.stickers += reward
		syncQuests(player, s)
		Notify:FireClient(player, string.format("📅 출석 도장 %d일째! 칭찬 스티커 +%d", s.attendDays, reward))
		Effect:FireClient(player, "attend")
	end
end

-- 로드/저장
local function load(player: Player)
	local s: State = {
		knowledge = 0, stickers = 0, checkpoint = 0, best = 0, rebirths = 0, correct = 0,
		boostUntil = 0, cooldownUntil = 0, pending = nil, loaded = false, chase = nil, weak = {},
		deskBanUntil = 0, deskQuizAt = nil,
		combo = 0, boostMult = CONFIG.BOOST_MULT, owned = {}, equipped = {}, petBonus = 0,
		attendDay = 0, attendDays = 0, questDay = 0, quests = {}, dailyReady = false,
	}
	if not store then return s end
	local ok, data = pcall(function()
		return store:GetAsync("u_" .. player.UserId)
	end)
	if ok and type(data) == "table" then
		s.knowledge = data.knowledge or 0
		s.stickers = data.stickers or 0
		s.checkpoint = data.checkpoint or 0
		s.best = data.best or 0
		s.rebirths = data.rebirths or 0
		s.correct = data.correct or 0
		s.weak = if type(data.weak) == "table" then data.weak else {}
		s.owned = if type(data.owned) == "table" then data.owned else {}
		s.attendDay = data.attendDay or 0
		s.attendDays = data.attendDays or 0
		s.questDay = data.questDay or 0
		s.quests = if type(data.quests) == "table" then data.quests else {}
	end
	s.loaded = ok
	if not ok then warn("[GameServer] 데이터 로드 실패(스튜디오 API 접근 꺼짐일 수 있음):", data) end
	return s
end

local function save(player: Player)
	local s = states[player]
	if not store or not s or not s.loaded then return end
	pcall(function()
		store:SetAsync("u_" .. player.UserId, {
			knowledge = s.knowledge, stickers = s.stickers, checkpoint = s.checkpoint,
			best = s.best, rebirths = s.rebirths, correct = s.correct, weak = s.weak,
			owned = s.owned, attendDay = s.attendDay, attendDays = s.attendDays,
			questDay = s.questDay, quests = s.quests,
		})
	end)
end

local function onPlayerAdded(player: Player)
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	for _, name in { "학년", "지식", "칭찬 스티커" } do
		local v = Instance.new("IntValue")
		v.Name = name
		v.Parent = ls
	end
	ls.Parent = player

	local s = load(player)
	states[player] = s
	syncPets(player, s)
	syncQuests(player, s)
	sync(player, s)
	-- 클라이언트 UI가 준비된 뒤 출석 도장·숙제 처리
	task.delay(4, function()
		if states[player] ~= s then return end
		s.dailyReady = true
		ensureDaily(player, s)
		sync(player, s)
	end)

	player.CharacterAdded:Connect(function(char)
		local hum = char:WaitForChild("Humanoid") :: Humanoid
		hum.WalkSpeed = walkSpeedFor(s.knowledge)
		task.defer(function()
			char:WaitForChild("HumanoidRootPart")
			sendToCheckpoint(player)
		end)
	end)
	if player.Character then sendToCheckpoint(player) end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, p in Players:GetPlayers() do task.spawn(onPlayerAdded, p) end
Players.PlayerRemoving:Connect(function(p)
	save(p)
	local s = states[p]
	if s and s.chase then s.chase.model:Destroy() end
	states[p] = nil
end)
game:BindToClose(function()
	for _, p in Players:GetPlayers() do save(p) end
end)
task.spawn(function()
	while true do
		task.wait(60)
		for _, p in Players:GetPlayers() do task.spawn(save, p) end
	end
end)

-- 문제 출제 (칠판 "board" / 책상 "desk")
local function sendQuiz(player: Player, s: State, grade: number, source: string)
	local q = QuizBank.Generate(grade, s.weak)
	s.pending = {
		answer = q.answer, grade = grade, qtype = q.type, hint = q.hint,
		correctText = q.correctText, source = source,
	}
	QuizOpen:FireClient(player, {
		grade = grade, text = q.text, choices = q.choices, grid = q.grid, visual = q.visual,
		typeName = q.typeName, review = q.review, source = source,
	})
end

local function ejectFromSeat(hum: Humanoid, seat: Instance)
	local weld = seat:FindFirstChild("SeatWeld")
	if weld then weld:Destroy() end
	hum.Sit = false
	hum.Jump = true
end

-- 실제로 책상에 앉아 있는지: Roblox가 일어난 뒤에도 SeatPart를 비우지 않는 경우가 있어
-- 의자의 Occupant가 나인지까지 확인한다
local function deskSeatOf(hum: Humanoid): Seat?
	local seat = hum.SeatPart
	if seat and seat:IsA("Seat") and seat.Occupant == hum and seat:GetAttribute("DeskTier") then
		return seat
	end
	return nil
end

-- 칠판·책상이 있는 실제 교실 번호 (Grade_N 폴더, 0 = 입학 교실)
local function physicalAt(inst: Instance): number
	local p = inst.Parent
	while p and p ~= workspace do
		if p.Name:match("^Grade_") then
			return (p:GetAttribute("Grade") :: number?) or 0
		end
		p = p.Parent
	end
	return 0
end

-- 이 플레이어에게 그 교실의 문제 학년 (입학 교실 1회차는 1학년 문제)
local function quizGradeAt(inst: Instance, s: State): number
	return math.max(1, GameData.LogicalRoom(physicalAt(inst), s.checkpoint))
end

-- 책상의 실제 배수와 필요 정답 수 (11학년부터 회차만큼 올라감, 입학 교실 책상은 그대로)
local function deskStats(seat: Instance, s: State): (number, number)
	local p = physicalAt(seat)
	local tier = seat:GetAttribute("DeskTier") :: number
	if p > 0 then
		tier += GameData.LogicalRoom(p, s.checkpoint) - p
	end
	return tier, (tier - 1) * 2
end

-- 책상 문제: 앉고 있으면 주기적으로 출제. 답하지 않고 창을 닫아도 간격이 지나면 새 문제
local function deskQuizTick(player: Player, s: State, seat: Instance)
	local t = now()
	if s.deskQuizAt == nil then
		s.deskQuizAt = t + CONFIG.DESK_QUIZ_FIRST
	elseif t >= s.deskQuizAt then
		s.deskQuizAt = t + CONFIG.DESK_QUIZ_INTERVAL
		sendQuiz(player, s, quizGradeAt(seat, s), "desk")
	end
end

-- 성장 루프: 이동 = +1, 책상 = 초당 등급 × 2
task.spawn(function()
	while true do
		task.wait(CONFIG.TICK)
		for player, s in states do
			local char = player.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not (hum and root) or hum.Health <= 0 then continue end

			local mult = multiplier(s)
			local seat = deskSeatOf(hum)
			local gained = 0
			if seat then
				gained = (deskStats(seat, s)) * CONFIG.DESK_GAIN_PER_SEC * CONFIG.TICK * mult
				deskQuizTick(player, s, seat)
				questAdd(player, s, "sit", CONFIG.TICK)
			else
				s.deskQuizAt = nil
				if hum.MoveDirection.Magnitude > 0.1 and hum.FloorMaterial ~= Enum.Material.Air then
					gained = CONFIG.STEP_GAIN * mult
				end
			end
			if gained > 0 then
				s.knowledge += gained
				questAdd(player, s, "knowledge", gained)
			end
			if s.dailyReady then ensureDaily(player, s) end
			hum.WalkSpeed = walkSpeedFor(s.knowledge)

			if root.Position.Y < CONFIG.KILL_Y then
				sendToCheckpoint(player)
			end
			sync(player, s)
		end
	end
end)

-- 교실 도착 = 체크포인트 + 칭찬 스티커
local function playerFromHit(hit: BasePart): Player?
	local model = hit:FindFirstAncestorOfClass("Model")
	return model and Players:GetPlayerFromCharacter(model)
end

for _, floor in CollectionService:GetTagged("ClassroomFloor") do
	local grade = floor:GetAttribute("Grade") :: number
	floor.Touched:Connect(function(hit)
		local player = playerFromHit(hit)
		local s = player and states[player]
		if not s or grade == 0 then return end
		-- 진급 조건: 다음 학년 괴물을 따돌리고 그 교실에 도착 (11학년부터는 필수: 복도를 거꾸로 걸어 오는 꼼수 방지)
		-- 1회차(10학년까지)는 예전처럼 더 높은 학년 교실에 닿으면 진급
		local nextG = s.checkpoint + 1
		local escaped = s.escaped == nextG or (s.chase ~= nil and s.chase.grade == nextG)
		local g
		if escaped and physicalOf(nextG) == grade then
			g = nextG
		elseif s.checkpoint < MAP_GRADES and grade > s.checkpoint then
			g = grade
		else
			return
		end
		s.checkpoint = g
		local reward = arrivalReward(g)
		s.stickers += reward
		if g > s.best then s.best = g end
		sync(player :: Player, s)
		Notify:FireClient(player, string.format("%d학년 교실 도착! 칭찬 스티커 +%d", g, reward))
		Effect:FireClient(player, "arrive", g)
	end)
end

-- 책상: 정답 수가 부족하면 앉을 수 없음
for _, seat in CollectionService:GetTagged("Desk") do
	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		local hum = (seat :: Seat).Occupant
		if not hum then return end
		local player = Players:GetPlayerFromCharacter(hum.Parent)
		local s = player and states[player]
		if not s then return end
		local banLeft = s.deskBanUntil - now()
		if banLeft > 0 then
			task.defer(ejectFromSeat, hum, seat)
			Notify:FireClient(player, string.format("책상 이용 금지! %d초 뒤에 다시 앉을 수 있어요", math.ceil(banLeft)))
			return
		end
		local _, required = deskStats(seat, s)
		if s.correct < required then
			task.defer(ejectFromSeat, hum, seat)
			Notify:FireClient(player, string.format("이 책상은 칠판 정답 %d개가 필요해요 (현재 %d개)", required, s.correct))
		end
	end)
end

-- 반 전체 목표: 서버 모든 학생의 정답으로 입학 교실의 트로피 탑을 쌓는다
local goal = { level = 1, count = 0, target = CONFIG.GOAL_BASE }
local TOWER_FLOORS = 10
local towerFolder = Instance.new("Folder")
towerFolder.Name = "ClassGoalTower"
local towerLabel: TextLabel
do
	local lobbyFloor = school.Grade_0.Classroom.Floor
	local base = Vector3.new(0, GradeBuilder.FLOOR_Y, lobbyFloor.Position.Z - 17)
	for i = 1, TOWER_FLOORS do
		local s = 7 - i * 0.4
		local p = Instance.new("Part")
		p.Name = "Floor" .. i
		p.Anchored = true
		p.Size = Vector3.new(s, 1.8, s)
		p.CFrame = CFrame.new(base + Vector3.new(0, 0.9 + (i - 1) * 1.9, 0))
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = towerFolder
	end
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(240, 70)
	bb.StudsOffset = Vector3.new(0, 4, 0)
	bb.MaxDistance = 80
	towerLabel = Instance.new("TextLabel")
	towerLabel.Size = UDim2.fromScale(1, 1)
	towerLabel.BackgroundTransparency = 1
	towerLabel.TextScaled = true
	towerLabel.Font = Enum.Font.FredokaOne
	towerLabel.TextColor3 = Color3.fromRGB(255, 220, 80)
	towerLabel.TextStrokeTransparency = 0.2
	towerLabel.Parent = bb
	bb.Parent = towerFolder["Floor" .. TOWER_FLOORS]
	towerFolder.Parent = workspace
end

local function updateTower()
	local filled = math.floor(goal.count / goal.target * TOWER_FLOORS)
	for i = 1, TOWER_FLOORS do
		local p = towerFolder["Floor" .. i]
		if i <= filled then
			p.Color = Color3.fromRGB(255, 200, 40)
			p.Material = Enum.Material.SmoothPlastic
			p.Transparency = 0
		else
			p.Color = Color3.fromRGB(200, 230, 255)
			p.Material = Enum.Material.Glass
			p.Transparency = 0.6
		end
	end
	towerLabel.Text = string.format("🏆 우리 반 목표 %d단계\n모두의 정답 %d / %d", goal.level, goal.count, goal.target)
	remotes:SetAttribute("GoalLevel", goal.level)
	remotes:SetAttribute("GoalCount", goal.count)
	remotes:SetAttribute("GoalTarget", goal.target)
end
updateTower()

local function addGoal(amount: number)
	goal.count += amount
	if goal.count >= goal.target then
		for p, s in states do
			s.stickers += CONFIG.GOAL_REWARD
			s.boostUntil = now() + CONFIG.GOAL_BOOST_TIME
			s.boostMult = math.max(s.boostMult, CONFIG.BOOST_MULT)
			sync(p, s)
			Notify:FireClient(p, string.format("🏆 우리 반 목표 %d단계 달성! 모두 칭찬 스티커 +%d, 2분간 성장 x2", goal.level, CONFIG.GOAL_REWARD))
			Effect:FireClient(p, "goal")
		end
		goal.level += 1
		goal.count = 0
		goal.target = CONFIG.GOAL_BASE + CONFIG.GOAL_STEP * (goal.level - 1)
	end
	updateTower()
end

-- 필통 뽑기: 칭찬 스티커로 학용품 친구 얻기 (가장 좋은 3개 자동 장착)
DrawPetRF.OnServerInvoke = function(player)
	local s = states[player]
	if not s then return false, "오류" end
	if s.stickers < GameData.PET_COST then
		return false, string.format("칭찬 스티커 %d장이 필요해요", GameData.PET_COST)
	end
	s.stickers -= GameData.PET_COST
	local total = 0
	for _, r in GameData.Rarities do total += r.weight end
	local roll = rng:NextNumber() * total
	local rarity = "common"
	for _, r in GameData.Rarities do
		roll -= r.weight
		if roll <= 0 then
			rarity = r.id
			break
		end
	end
	local pool = {}
	for _, p in GameData.Pets do
		if p.rarity == rarity then table.insert(pool, p.id) end
	end
	local id = pool[rng:NextInteger(1, #pool)]
	s.owned[id] = (s.owned[id] or 0) + 1
	syncPets(player, s)
	sync(player, s)
	return true, id
end

-- 칠판 퀴즈
for _, board in CollectionService:GetTagged("Blackboard") do
	local prompt = board:FindFirstChildOfClass("ProximityPrompt")
	if not prompt then continue end
	prompt.Triggered:Connect(function(player)
		local s = states[player]
		if not s then return end
		local wait = s.cooldownUntil - now()
		if wait > 0 then
			Notify:FireClient(player, string.format("%d초 뒤에 다시 도전할 수 있어요", math.ceil(wait)))
			return
		end
		sendQuiz(player, s, quizGradeAt(board, s), "board")
	end)
end

QuizAnswer.OnServerEvent:Connect(function(player, choiceIndex)
	local s = states[player]
	if not s or not s.pending or type(choiceIndex) ~= "number" then return end
	local pending = s.pending
	s.pending = nil
	local qtype = pending.qtype
	local fromDesk = pending.source == "desk"
	if choiceIndex == pending.answer then
		s.combo += 1
		s.boostUntil = now() + CONFIG.BOOST_TIME
		s.boostMult = comboMult(s.combo)
		if (s.weak[qtype] or 0) > 0 then
			s.weak[qtype] -= 1
		end
		local comboText = if s.combo >= 2 then string.format(" 🔥%d콤보!", s.combo) else ""
		local msg
		if fromDesk then
			-- 책상 문제는 부스트만 (스티커·정답 수는 칠판 전용)
			msg = string.format("정답! %d초간 성장 x%s%s", CONFIG.BOOST_TIME, tostring(s.boostMult), comboText)
			questAdd(player, s, "desk", 1)
		else
			local reward = quizReward(pending.grade)
			s.stickers += reward
			s.correct += 1
			msg = string.format("정답! 칭찬 스티커 +%d, %d초간 성장 x%s%s", reward, CONFIG.BOOST_TIME, tostring(s.boostMult), comboText)
			questAdd(player, s, "board", 1)
		end
		questAdd(player, s, "combo", s.combo, true)
		sync(player, s)
		QuizResult:FireClient(player, { ok = true, answer = pending.answer, message = msg, combo = s.combo })
		addGoal(1)
	else
		s.combo = 0
		s.weak[qtype] = math.min((s.weak[qtype] or 0) + 1, 5)
		local msg
		if fromDesk then
			s.deskBanUntil = now() + CONFIG.DESK_BAN
			local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			local seat = hum and deskSeatOf(hum)
			if seat then
				ejectFromSeat(hum, seat)
			end
			msg = string.format("아쉽다! 정답은 [%s] (%d초간 책상 이용 금지)", pending.correctText, CONFIG.DESK_BAN)
		else
			s.cooldownUntil = now() + CONFIG.WRONG_COOLDOWN
			msg = string.format("아쉽다! 정답은 [%s] (%d초 뒤 다시 도전)", pending.correctText, CONFIG.WRONG_COOLDOWN)
		end
		QuizResult:FireClient(player, { ok = false, answer = pending.answer, message = msg, hint = pending.hint })
	end
	if fromDesk then
		s.deskQuizAt = now() + CONFIG.DESK_QUIZ_INTERVAL
	end
end)

-- 환생: 지식을 0으로, 영구 배수 +50%, 입학 교실로
RebirthRF.OnServerInvoke = function(player)
	local s = states[player]
	if not s then return false, "오류" end
	local cost = rebirthCost(s.rebirths)
	if s.knowledge < cost then
		return false, string.format("지식 %d이 필요해요", cost)
	end
	s.knowledge = 0
	s.rebirths += 1
	s.checkpoint = 0
	s.escaped = nil
	sync(player, s)
	sendToCheckpoint(player)
	return true, string.format("환생 완료! 영구 배수 x%.1f", 1 + CONFIG.REBIRTH_BONUS * s.rebirths)
end

-- Studio 전용 테스트 도구: ServerStorage.Dev:Invoke(player, "knowledge", 500)
if RunService:IsStudio() then
	local dev = Instance.new("BindableFunction")
	dev.Name = "Dev"
	dev.OnInvoke = function(player: Player, key: string, value: number)
		local s = states[player]
		if not s then return nil end
		if key == "knowledge" then s.knowledge = value
		elseif key == "correct" then s.correct = value
		elseif key == "checkpoint" then s.checkpoint = value; s.escaped = nil; sendToCheckpoint(player)
		elseif key == "stickers" then s.stickers = value
		elseif key == "best" then s.best = value
		elseif key == "goal" then addGoal(value)
		end
		sync(player, s)
		return s.knowledge, s.correct, s.checkpoint
	end
	dev.Parent = ServerStorage
end

-- 숙제 괴물 추격: 교실을 나서 복도에 들어서면 뒤에서 학년별 속도로 쫓아옴
-- 다음 교실 도착 또는 뒤로 물러나 교실로 돌아가면 사라짐. 잡히면 체크포인트 교실로
type Course = { grade: number, startZ: number, endZ: number, speed: number, headStart: number, required: number }
local courses: { Course } = {}
for _, c in CollectionService:GetTagged("Course") do
	table.insert(courses, {
		grade = c:GetAttribute("Grade"), startZ = c:GetAttribute("StartZ"), endZ = c:GetAttribute("EndZ"),
		speed = c:GetAttribute("ChaserSpeed"), headStart = c:GetAttribute("HeadStart"),
		required = c:GetAttribute("RequiredKnowledge"),
	})
end

local chasersFolder = Instance.new("Folder")
chasersFolder.Name = "Chasers"
chasersFolder.Parent = workspace

local function endChase(player: Player, s: State)
	if s.chase then
		s.chase.model:Destroy()
		s.chase = nil
	end
	player:SetAttribute("ChaseActive", false)
end

local function startChase(player: Player, s: State, c: Course, root: BasePart)
	-- 이 복도(실제 맵 c.grade)가 이 플레이어에게 몇 학년인지: 보통은 다음 학년
	local nextG = s.checkpoint + 1
	local g = if physicalOf(nextG) == c.grade then nextG else c.grade + MAP_GRADES * lapOf(nextG)
	local required = GradeBuilder.RequiredKnowledge(g)
	local speed = math.floor(GradeBuilder.WalkSpeedFor(required))
	local model = GradeBuilder.BuildChaser(g)
	model.Name = "HomeworkMonster_" .. player.Name
	local reach = (model:GetAttribute("HalfDepth") :: number) + 1.5 -- 이 거리보다 가까워지면 잡힘
	-- 출발 거리 = 잡히는 거리 + 여유(headStart) + 위치 끊김 보정
	-- (통신 지연 자체는 괴물과 플레이어에 똑같이 적용되므로 더하지 않는다)
	local gap = c.headStart + speed * CONFIG.CHASE_LAG
	local z = root.Position.Z - (reach + gap)
	model:PivotTo(CFrame.new(0, GradeBuilder.FLOOR_Y, z))
	model.Parent = chasersFolder
	-- 내가 더 느리면 복도 끝에 닿기 전에 반드시 따라잡는 속도 배율 (짧은 복도에서도 "느리면 잡힘"이 지켜지게)
	local runLength = math.max(10, c.endZ - root.Position.Z)
	s.chase = {
		course = c, grade = g, speed = speed, required = required,
		z = z, x = 0, model = model, reach = reach,
		catchUp = (runLength + gap) / runLength * 1.15,
	}
	player:SetAttribute("ChaseActive", true)
	player:SetAttribute("ChaserSpeed", speed)
	player:SetAttribute("ChaseRequired", required)
	Notify:FireClient(player, string.format("%d학년 숙제 괴물이 쫓아온다! (괴물 속도 %d)", g, speed))
end

-- 10학년 교실 출구 포털 → 입학 교실 출구 앞 (11학년은 1학년 맵 복도부터)
do
	local lastFloor = school:FindFirstChild("Grade_" .. MAP_GRADES).Classroom.Floor
	local exitZ = lastFloor.Position.Z + GradeBuilder.ROOM / 2
	local portal = Instance.new("Part")
	portal.Name = "NextLapPortal"
	portal.Anchored = true
	portal.CanCollide = false
	portal.CanQuery = false
	portal.Size = Vector3.new(16, 10, 1.5)
	portal.CFrame = CFrame.new(0, GradeBuilder.FLOOR_Y + 5, exitZ + 0.6)
	portal.Material = Enum.Material.Neon
	portal.Color = Color3.fromRGB(170, 90, 255)
	portal.Transparency = 0.35
	portal.Parent = workspace
	local lobbyFloor = school.Grade_0.Classroom.Floor
	local arrivePos = Vector3.new(0, GradeBuilder.FLOOR_Y + 3, lobbyFloor.Position.Z + GradeBuilder.ROOM / 2 - 6)
	local busy: { [Player]: boolean } = {}
	portal.Touched:Connect(function(hit)
		local player = playerFromHit(hit)
		local s = player and states[player]
		if not s or busy[player] then return end
		busy[player] = true
		task.delay(1, function() busy[player] = nil end)
		endChase(player, s)
		s.lastZ = nil
		if s.checkpoint >= MAP_GRADES and physicalOf(s.checkpoint) == MAP_GRADES then
			player.Character:PivotTo(CFrame.lookAt(arrivePos, arrivePos + Vector3.new(0, 0, 1)))
			Notify:FireClient(player, string.format("🌀 %d학년 시작! 숙제 괴물이 더 빨라졌어요", s.checkpoint + 1))
		else
			sendToCheckpoint(player)
		end
	end)
end

RunService.Heartbeat:Connect(function(dt)
	for player, s in states do
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			if s.chase then endChase(player, s) end
			continue
		end
		local pos = root.Position
		local prevZ = s.lastZ
		local jumped = prevZ ~= nil and math.abs(pos.Z - prevZ) > 15 -- 순간이동 감지
		s.lastZ = pos.Z
		local ch = s.chase
		if ch then
			local c: Course = ch.course
			if pos.Z >= c.endZ or pos.Z < c.startZ - 2 or pos.Y < CONFIG.KILL_Y then
				if pos.Z >= c.endZ then
					s.escaped = ch.grade -- 따돌리기 성공: 이 학년 교실로 진급 가능
					questAdd(player, s, "escape", 1)
				end
				endChase(player, s) -- 도착, 후퇴, 낙하
			else
				-- 규칙: 내 속도 ≥ 괴물 속도면 탈출, 느리면 잡힘 (화면의 초록/빨강 표시와 같은 기준)
				local hum = char:FindFirstChildOfClass("Humanoid")
				local runSpeed = if hum and math.floor(hum.WalkSpeed) < ch.speed then ch.speed * ch.catchUp else ch.speed * CONFIG.CHASE_EASE
				ch.z += runSpeed * dt
				ch.x += (pos.X - ch.x) * math.min(1, dt * 3)
				ch.model:PivotTo(CFrame.new(ch.x, GradeBuilder.FLOOR_Y, ch.z))
				if pos.Z - ch.z < ch.reach then
					endChase(player, s)
					Notify:FireClient(player, string.format("숙제 괴물에게 잡혔다! 지식 %d까지 모아서 다시 도전하자", ch.required))
					sendToCheckpoint(player)
				end
			end
		elseif not jumped then
			-- 교실 문을 나서 복도 입구에 들어섰을 때만 시작
			for _, c in courses do
				-- 직전 위치가 교실 문 근처였을 때만 (순간이동·보간으로 지나친 경우 제외)
				if pos.Z > c.startZ + 3 and pos.Z < c.startZ + 15 and pos.Y > CONFIG.KILL_Y
					and prevZ ~= nil and prevZ > c.startZ - 15 and prevZ <= c.startZ + 4 then
					startChase(player, s, c, root)
					break
				end
			end
		end
	end
end)

-- 학년 순간이동: 이미 도달한 학년 교실로만
TeleportRF.OnServerInvoke = function(player, grade)
	local s = states[player]
	if not s or type(grade) ~= "number" then return false, "오류" end
	grade = math.floor(grade)
	if grade < 0 or grade > s.best then
		return false, "아직 가 본 적 없는 학년이에요"
	end
	endChase(player, s)
	s.checkpoint = grade
	s.escaped = nil
	s.lastZ = nil
	sync(player, s)
	sendToCheckpoint(player)
	return true, if grade == 0 then "입학 교실로 이동!" else string.format("%d학년 교실로 이동!", grade)
end
