-- 초1 수학 문제 은행
-- 게임 학년 → 단원: 1~2 10 가르기·모으기, 3~4 받아올림 덧셈, 5~6 받아내림 뺄셈, 7~8 수 배열표, 9~ 섞기
-- 틀린 유형(weak)은 복습으로 더 자주 출제한다.
local QuizBank = {}
local rng = Random.new()

QuizBank.TYPES = { "make10", "addCarry", "subBorrow", "chartBlank", "chartPattern" }
QuizBank.TYPE_NAMES = {
	make10 = "10 가르기·모으기",
	addCarry = "받아올림 있는 덧셈",
	subBorrow = "받아내림 있는 뺄셈",
	chartBlank = "수 배열표 빈칸",
	chartPattern = "수 배열표 규칙 찾기",
}

-- 숫자 뒤 조사 (받침: 0 영, 1 일, 3 삼, 6 육, 7 칠, 8 팔, 10 십)
local BATCHIM = { [0] = true, [1] = true, [3] = true, [6] = true, [7] = true, [8] = true }
local function wa(n: number): string
	return tostring(n) .. (if BATCHIM[n % 10] then "과" else "와")
end
local function eul(n: number): string
	return tostring(n) .. (if BATCHIM[n % 10] then "을" else "를")
end
local function ro(n: number): string
	local d = n % 10
	-- ㄹ 받침(1 일, 7 칠, 8 팔)과 받침 없는 수는 '로', 나머지 받침은 '으로'
	if d == 0 or d == 3 or d == 6 then return tostring(n) .. "으로" end
	return tostring(n) .. "로"
end

-- 보기 4개: 정답 + 자주 하는 실수 + 근처 수
local function makeChoices(correct: number, traps: { number }, lo: number, hi: number)
	local set = { [correct] = true }
	local values = { correct }
	for _, t in traps do
		if #values >= 4 then break end
		if t >= lo and t <= hi and not set[t] then
			set[t] = true
			table.insert(values, t)
		end
	end
	local guard = 0
	while #values < 4 and guard < 200 do
		guard += 1
		local v = correct + rng:NextInteger(-3, 3)
		if v >= lo and v <= hi and not set[v] then
			set[v] = true
			table.insert(values, v)
		end
	end
	for i = #values, 2, -1 do
		local j = rng:NextInteger(1, i)
		values[i], values[j] = values[j], values[i]
	end
	local choices = {}
	for i, v in values do choices[i] = tostring(v) end
	return choices, table.find(values, correct) :: number
end

local gen = {}

-- 10 가르기·모으기
function gen.make10(hard: boolean)
	local a = rng:NextInteger(1, 9)
	local b = 10 - a
	local forms = if hard then 4 else 2
	local f = rng:NextInteger(1, forms)
	local text
	if f == 1 then
		text = string.format("%s □를 모으면 10이에요.\n□에 알맞은 수는?", wa(a))
	elseif f == 2 then
		text = string.format("10은 %s □로 가를 수 있어요.\n□에 알맞은 수는?", wa(a))
	elseif f == 3 then
		text = string.format("□ + %d = 10", a)
	else
		text = string.format("10 - %d = □", a)
	end
	local choices, answer = makeChoices(b, { b + 1, b - 1, a, 10 - b + 1 }, 0, 10)
	return {
		text = text, choices = choices, answer = answer,
		hint = string.format("%s %s 모으면 10이 돼요. (%d + %d = 10)", wa(a), eul(b), a, b),
	}
end

-- 받아올림 있는 (한 자리 수) + (한 자리 수) = (두 자리 수)
function gen.addCarry(hard: boolean)
	local a, b
	repeat
		a, b = rng:NextInteger(2, 9), rng:NextInteger(2, 9)
	until a + b > 10
	local sum = a + b
	local need = 10 - a       -- a를 10으로 만드는 데 필요한 수
	local rest = b - need
	local hint = string.format("%d + %d: %s %s %s 가르기 → %d + %d = 10, 10 + %d = %d",
		a, b, eul(b), wa(need), ro(rest), a, need, rest, sum)
	if hard and rng:NextNumber() < 0.5 then
		local choices, answer = makeChoices(b, { b + 1, b - 1, sum - 10, need }, 1, 9)
		return { text = string.format("%d + □ = %d", a, sum), choices = choices, answer = answer, hint = hint }
	end
	-- 대표 실수: 10을 빼먹음(sum-10), 한 자리 더 크게/작게
	local choices, answer = makeChoices(sum, { sum - 10, sum + 1, sum - 1, sum + 10 }, 1, 30)
	return { text = string.format("%d + %d = □", a, b), choices = choices, answer = answer, hint = hint }
end

-- 받아내림 있는 (십몇) - (한 자리 수) = (한 자리 수)
function gen.subBorrow(hard: boolean)
	local m, s
	repeat
		m, s = rng:NextInteger(11, 18), rng:NextInteger(2, 9)
	until s > m - 10 and m - s <= 9
	local d = m - s
	local ones = m - 10      -- 일의 자리
	local rest = s - ones
	local hint = string.format("%d - %d: %s %s %s 가르기 → %d - %d = 10, 10 - %d = %d",
		m, s, eul(s), wa(ones), ro(rest), m, ones, rest, d)
	if hard and rng:NextNumber() < 0.5 then
		local choices, answer = makeChoices(s, { s + 1, s - 1, d, 10 + d - s }, 1, 9)
		return { text = string.format("%d - □ = %d", m, d), choices = choices, answer = answer, hint = hint }
	end
	-- 대표 실수: 일의 자리끼리 큰 수에서 작은 수를 뺀 것(10 + (s - ones))
	local choices, answer = makeChoices(d, { 10 + rest, d + 1, d - 1, d + 10 }, 0, 20)
	return { text = string.format("%d - %d = □", m, s), choices = choices, answer = answer, hint = hint }
end

-- 수 배열표(1~100, 한 줄에 10개) 중 3줄을 보여준다
local function chartWindow(): (number, { string })
	local r0 = rng:NextInteger(0, 7)
	local cells = {}
	for i = 1, 30 do cells[i] = tostring(r0 * 10 + i) end
	return r0, cells
end

function gen.chartBlank(hard: boolean)
	local r0, cells = chartWindow()
	local idx
	repeat idx = rng:NextInteger(2, 30) until idx ~= 11 and idx ~= 21
	local value = r0 * 10 + idx
	local blanks = { idx }
	cells[idx] = "?"
	-- 어려운 단계: 주변 칸도 가려서 옆이 아니라 위아래로 생각하게
	if hard then
		for _, j in { idx - 1, idx + 1 } do
			if j >= 1 and j <= 30 and math.floor((j - 1) / 10) == math.floor((idx - 1) / 10) then
				cells[j] = ""
				table.insert(blanks, j)
			end
		end
	end
	local choices, answer = makeChoices(value, { value + 10, value - 10, value + 1, value - 1 }, 1, 100)
	return {
		text = "수 배열표에서 ?에 알맞은 수는?",
		choices = choices, answer = answer,
		grid = { cols = 10, cells = cells, highlight = {}, question = { idx } },
		hint = "오른쪽으로 한 칸 가면 1씩, 아래로 한 칸 가면 10씩 커져요.",
	}
end

function gen.chartPattern(hard: boolean)
	local steps = if hard then { 3, 4, 9, 11 } else { 2, 5, 10 }
	local k = steps[rng:NextInteger(1, #steps)]
	local r0, cells, start, seq
	repeat
		r0, cells = chartWindow()
		start = r0 * 10 + rng:NextInteger(1, 10)
		seq = {}
		local v = start
		while v <= r0 * 10 + 30 do
			table.insert(seq, v)
			v += k
		end
	until #seq >= 3 and seq[#seq] + k <= 100
	-- 마지막은 색칠하지 않고 물어봄: 보여주는 색칠은 최대 4개
	local shown = math.min(#seq - 1, 4)
	local highlight = {}
	for i = 1, shown do table.insert(highlight, seq[i] - r0 * 10) end
	local last = seq[shown]
	local ans = last + k
	local choices, answer = makeChoices(ans, { ans + 1, ans - 1, last + 10, last + 1, ans + 10 }, 1, 100)
	return {
		text = "색칠한 수의 규칙을 찾아보세요.\n다음에 색칠할 수는?",
		choices = choices, answer = answer,
		grid = { cols = 10, cells = cells, highlight = highlight, question = {} },
		hint = string.format("색칠한 수는 %d씩 커져요. %d + %d = %d", k, last, k, ans),
	}
end

-- 학년 → (유형 목록, 어려운 형태 여부)
local function pool(grade: number): ({ string }, boolean)
	if grade <= 1 then return { "make10" }, false end
	if grade == 2 then return { "make10" }, true end
	if grade == 3 then return { "addCarry" }, false end
	if grade == 4 then return { "addCarry" }, true end
	if grade == 5 then return { "subBorrow" }, false end
	if grade == 6 then return { "subBorrow" }, true end
	if grade == 7 then return { "chartBlank", "chartPattern" }, false end
	if grade == 8 then return { "chartBlank", "chartPattern" }, true end
	return QuizBank.TYPES, true
end

-- weak: { [type]: 틀린 횟수 } (맞히면 줄어듦)
function QuizBank.Generate(grade: number, weak: { [string]: number }?)
	local types, hard = pool(grade)
	local qtype = types[rng:NextInteger(1, #types)]
	local review = false
	if weak then
		local total = 0
		for _, t in QuizBank.TYPES do total += weak[t] or 0 end
		if total > 0 and rng:NextNumber() < math.min(0.6, 0.2 + 0.1 * total) then
			local pick = rng:NextNumber() * total
			for _, t in QuizBank.TYPES do
				pick -= weak[t] or 0
				if pick <= 0 and (weak[t] or 0) > 0 then
					qtype = t
					review = true
					break
				end
			end
		end
	end
	local q = gen[qtype](hard)
	q.type = qtype
	q.typeName = QuizBank.TYPE_NAMES[qtype]
	q.review = review
	q.correctText = q.choices[q.answer]
	return q
end

return QuizBank
