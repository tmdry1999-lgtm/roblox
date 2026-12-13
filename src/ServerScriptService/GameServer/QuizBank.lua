-- 초1 수학 문제 은행
-- 게임 학년 → 단원: 1~2 10 가르기·모으기, 3~4 받아올림 덧셈, 5~6 받아내림 뺄셈, 7~8 수 배열표,
-- 9~10 모든 유형 섞기(10학년은 어려운 형태), 11~ 모든 유형 + 이야기·세 수·O/X 비중 2배
-- 틀린 유형(weak)은 복습으로 더 자주 출제한다.
local QuizBank = {}
local rng = Random.new()

QuizBank.CORE = { "make10", "addCarry", "subBorrow", "chartBlank", "chartPattern" } -- 아이들이 특히 어려워한 핵심 단원
QuizBank.EXTRA = { "threeNum", "tensOnes", "compare", "ordinal", "story", "clock", "evenOdd", "trueFalse", "opChoice" }
QuizBank.TYPES = table.clone(QuizBank.CORE)
for _, t in QuizBank.EXTRA do table.insert(QuizBank.TYPES, t) end
QuizBank.TYPE_NAMES = {
	make10 = "10 가르기·모으기",
	addCarry = "받아올림 있는 덧셈",
	subBorrow = "받아내림 있는 뺄셈",
	chartBlank = "수 배열표 빈칸",
	chartPattern = "수 배열표 규칙 찾기",
	threeNum = "세 수의 계산",
	tensOnes = "10개씩 묶음과 낱개",
	compare = "수의 크기 비교",
	ordinal = "몇째",
	story = "이야기 문제",
	clock = "시각 읽기",
	evenOdd = "짝수와 홀수",
	trueFalse = "O/X 문제",
	opChoice = "+와 - 고르기",
}

-- 숫자 뒤 조사 (받침: 0 영, 1 일, 3 삼, 6 육, 7 칠, 8 팔, 10 십)
local BATCHIM = { [0] = true, [1] = true, [3] = true, [6] = true, [7] = true, [8] = true }
local function wa(n: number): string
	return tostring(n) .. (if BATCHIM[n % 10] then "과" else "와")
end
local function eul(n: number): string
	return tostring(n) .. (if BATCHIM[n % 10] then "을" else "를")
end
local function eun(n: number): string
	return tostring(n) .. (if BATCHIM[n % 10] then "은" else "는")
end
local function yeyo(n: number): string
	return tostring(n) .. (if BATCHIM[n % 10] then "이에요" else "예요")
end
local function iga(n: number): string
	return tostring(n) .. (if BATCHIM[n % 10] then "이" else "가")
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

local function shuffle(t: { any })
	for i = #t, 2, -1 do
		local j = rng:NextInteger(1, i)
		t[i], t[j] = t[j], t[i]
	end
end

-- 글자 보기 (시각·몇째 등): 정답 + 함정 순서대로 최대 4개
local function stringChoices(correct: string, traps: { string }): ({ string }, number)
	local set = { [correct] = true }
	local values = { correct }
	for _, t in traps do
		if #values >= 4 then break end
		if not set[t] then
			set[t] = true
			table.insert(values, t)
		end
	end
	shuffle(values)
	return values, table.find(values, correct) :: number
end

-- 2지선다 (순서 무작위)
local function twoChoices(correct: string, other: string): ({ string }, number)
	if rng:NextNumber() < 0.5 then return { correct, other }, 1 end
	return { other, correct }, 2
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

-- ===== 추가 유형 (2026-12-13) =====

-- 세 수의 계산: 앞에서부터 차례로
function gen.threeNum(hard: boolean)
	local a, b, c, op1, op2, r1, ans
	repeat
		a, b, c = rng:NextInteger(1, 9), rng:NextInteger(1, 9), rng:NextInteger(1, 9)
		op1 = if hard and rng:NextNumber() < 0.5 then "-" else "+"
		op2 = if rng:NextNumber() < 0.5 then "-" else "+"
		if op1 == "-" then a += 10 end -- 십몇에서 빼기
		r1 = if op1 == "+" then a + b else a - b
		ans = if op2 == "+" then r1 + c else r1 - c
	until r1 >= 0 and r1 <= 20 and ans >= 0 and ans <= 20
	-- 대표 실수: 세 번째 수를 빠뜨림(r1)
	local choices, answer = makeChoices(ans, { r1, ans + 1, ans - 1, ans + 2 }, 0, 30)
	return {
		text = string.format("%d %s %d %s %d = □", a, op1, b, op2, c), choices = choices, answer = answer,
		hint = string.format("앞에서부터 차례로: %d %s %d = %d, 그다음 %d %s %d = %d", a, op1, b, r1, r1, op2, c, ans),
	}
end

-- 10개씩 묶음과 낱개 (그림: 10개 막대 + 낱개)
function gen.tensOnes(hard: boolean)
	local tens, ones = rng:NextInteger(1, if hard then 9 else 5), rng:NextInteger(0, 9)
	local n = tens * 10 + ones
	local hint = string.format("10개씩 %d묶음은 %d, 낱개 %d개를 더하면 %s", tens, tens * 10, ones, yeyo(n))
	if hard and rng:NextNumber() < 0.5 then
		local choices, answer = makeChoices(tens, { ones, tens + 1, tens - 1 }, 0, 9)
		return {
			text = string.format("%s 10개씩 □묶음과 낱개 %d개예요.\n□에 알맞은 수는?", eun(n), ones),
			choices = choices, answer = answer, hint = hint,
		}
	end
	-- 대표 실수: 십의 자리와 일의 자리를 바꿔 씀
	local choices, answer = makeChoices(n, { ones * 10 + tens, n + 10, n - 10, n + 1 }, 1, 99)
	return {
		text = string.format("10개씩 %d묶음과 낱개 %d개는 얼마인가요?", tens, ones),
		choices = choices, answer = answer, hint = hint,
		visual = { kind = "bundles", tens = tens, ones = ones },
	}
end

-- 수의 크기 비교 (2지선다)
function gen.compare(hard: boolean)
	local hi = if hard then 99 else 50
	local a = rng:NextInteger(10, hi)
	local b
	repeat
		if hard and rng:NextNumber() < 0.5 then
			b = math.floor(a / 10) * 10 + rng:NextInteger(0, 9) -- 십의 자리가 같은 수끼리
		else
			b = rng:NextInteger(10, hi)
		end
	until b ~= a
	local big, small = math.max(a, b), math.min(a, b)
	local hint = if math.floor(a / 10) ~= math.floor(b / 10)
		then string.format("십의 자리를 먼저 비교해요: %s %d보다 커요", iga(big), small)
		else string.format("십의 자리가 같으면 일의 자리를 비교해요: %s %d보다 커요", iga(big), small)
	if rng:NextNumber() < 0.5 then
		local choices, answer = twoChoices(tostring(big), tostring(small))
		return { text = string.format("%s %d 중에서 더 큰 수는?", wa(a), b), choices = choices, answer = answer, hint = hint }
	end
	return {
		text = string.format("%d  ○  %d\n○에 알맞은 것은?", a, b),
		choices = { ">", "<" }, answer = if a > b then 1 else 2,
		hint = hint .. string.format(" → %d %s %d", a, if a > b then ">" else "<", b),
	}
end

-- 몇째 (그림: 과일 줄)
local FRUITS = {
	{ e = "🍎", name = "사과", topic = "사과는", cop = "예요" },
	{ e = "🍌", name = "바나나", topic = "바나나는", cop = "예요" },
	{ e = "🍇", name = "포도", topic = "포도는", cop = "예요" },
	{ e = "🍓", name = "딸기", topic = "딸기는", cop = "예요" },
	{ e = "🍊", name = "귤", topic = "귤은", cop = "이에요" },
	{ e = "🍉", name = "수박", topic = "수박은", cop = "이에요" },
	{ e = "🍒", name = "체리", topic = "체리는", cop = "예요" },
	{ e = "🍑", name = "복숭아", topic = "복숭아는", cop = "예요" },
}
local ORD = { "첫째", "둘째", "셋째", "넷째", "다섯째", "여섯째", "일곱째" }

function gen.ordinal(hard: boolean)
	local n = if hard then 7 else 5
	local pool = table.clone(FRUITS)
	shuffle(pool)
	local row = table.move(pool, 1, n, 1, {})
	local fromRight = hard and rng:NextNumber() < 0.5
	local side = if fromRight then "오른쪽" else "왼쪽"
	local pos = rng:NextInteger(1, n) -- 왼쪽에서의 위치
	local k = if fromRight then n - pos + 1 else pos -- 기준 쪽에서 센 순서
	local target = row[pos]
	local emojis = {}
	for i, it in row do emojis[i] = it.e end
	local visual = { kind = "row", items = emojis }
	if rng:NextNumber() < 0.5 then
		-- "왼쪽에서 셋째에 있는 과일은?" (함정: 옆 칸, 반대쪽에서 센 칸)
		local function label(it) return it.e .. " " .. it.name end
		local traps = {}
		for _, j in { pos - 1, pos + 1, n - pos + 1 } do
			if row[j] then table.insert(traps, label(row[j])) end
		end
		for _, it in row do table.insert(traps, label(it)) end
		local choices, answer = stringChoices(label(target), traps)
		return {
			text = string.format("%s에서 %s에 있는 과일은?", side, ORD[k]),
			choices = choices, answer = answer, visual = visual,
			hint = string.format("%s부터 하나씩 세어 보세요. %s는 %s %s%s", side, ORD[k], target.e, target.name, target.cop),
		}
	end
	-- "🍇 포도는 왼쪽에서 몇째에 있나요?"
	local traps = {}
	for _, j in { k - 1, k + 1, n - k + 1 } do
		if j >= 1 and j <= n then table.insert(traps, ORD[j]) end
	end
	for i = 1, n do table.insert(traps, ORD[i]) end
	local choices, answer = stringChoices(ORD[k], traps)
	return {
		text = string.format("%s %s %s에서 몇째에 있나요?", target.e, target.topic, side),
		choices = choices, answer = answer, visual = visual,
		hint = string.format("%s부터 세면 %s %s %s예요", side, target.e, target.topic, ORD[k]),
	}
end

-- 이야기 문제: 문장을 읽고 더할지 뺄지 정하기 (함정: 반대 계산)
local STORIES = {
	function()
		local a, b = rng:NextInteger(3, 9), rng:NextInteger(2, 9)
		return string.format("바구니에 사과가 %d개, 배가 %d개 있어요.\n과일은 모두 몇 개인가요?", a, b), a + b,
			string.format("'모두'는 합쳐요: %d + %d = %d", a, b, a + b), { math.abs(a - b) }
	end,
	function()
		local a, b = rng:NextInteger(5, 12), rng:NextInteger(2, 8)
		return string.format("놀이터에 친구가 %d명 있었는데 %d명이 더 왔어요.\n친구는 모두 몇 명인가요?", a, b), a + b,
			string.format("'더 왔어요'는 더해요: %d + %d = %d", a, b, a + b), { a - b }
	end,
	function()
		local a, b = rng:NextInteger(11, 18), rng:NextInteger(2, 9)
		return string.format("사탕이 %d개 있었는데 %d개를 먹었어요.\n남은 사탕은 몇 개인가요?", a, b), a - b,
			string.format("'남은'은 빼요: %d - %d = %d", a, b, a - b), { a + b }
	end,
	function()
		local a, b = rng:NextInteger(8, 15), rng:NextInteger(2, 7)
		return string.format("나무에 새가 %d마리 있었는데 %d마리가 날아갔어요.\n남은 새는 몇 마리인가요?", a, b), a - b,
			string.format("'날아갔어요'는 빼요: %d - %d = %d", a, b, a - b), { a + b }
	end,
	function()
		local a, b
		repeat a, b = rng:NextInteger(5, 18), rng:NextInteger(2, 12) until a > b
		return string.format("빨간 풍선이 %d개, 파란 풍선이 %d개 있어요.\n빨간 풍선은 파란 풍선보다 몇 개 더 많나요?", a, b), a - b,
			string.format("'몇 개 더 많나요?'는 큰 수에서 작은 수를 빼요: %d - %d = %d", a, b, a - b), { a + b }
	end,
}

function gen.story(hard: boolean)
	local text, ans, hint, traps = STORIES[rng:NextInteger(1, #STORIES)]()
	table.insert(traps, ans + 1)
	table.insert(traps, ans - 1)
	local choices, answer = makeChoices(ans, traps, 0, 40)
	return { text = text, choices = choices, answer = answer, hint = hint }
end

-- 시각 읽기 (그림: 시계). 몇 시 / 몇 시 30분
local function clockText(h: number, m: number): string
	h = ((h - 1) % 12) + 1
	return if m == 30 then string.format("%d시 30분", h) else string.format("%d시", h)
end

function gen.clock(hard: boolean)
	local h = rng:NextInteger(1, 12)
	local m = if rng:NextNumber() < (if hard then 0.6 else 0.3) then 30 else 0
	-- 함정: 30분일 때 짧은바늘의 다음 숫자로 읽기, 긴바늘을 시로 읽기(12시) 등
	local traps = if m == 0
		then { clockText(h + 1, 0), clockText(h - 1, 0), clockText(12, 0), clockText(h, 30), clockText(h + 6, 0) }
		else { clockText(h + 1, 30), clockText(h, 0), clockText(h + 1, 0), clockText(h - 1, 30) }
	local choices, answer = stringChoices(clockText(h, m), traps)
	local hint = if m == 0
		then string.format("긴바늘이 12를 가리키면 '몇 시'예요. 짧은바늘이 %s 가리키니까 %d시예요", eul(h), h)
		else string.format("긴바늘이 6을 가리키면 '30분'이에요. 짧은바늘이 %s %d 사이에 있으니까 %d시 30분이에요", wa(h), (h % 12) + 1, h)
	return {
		text = "시계가 가리키는 시각은?", choices = choices, answer = answer, hint = hint,
		visual = { kind = "clock", h = h, m = m },
	}
end

-- 짝수와 홀수 (보기 중 하나만 정답 성질)
function gen.evenOdd(hard: boolean)
	local maxN = if hard then 50 else 20
	local wantEven = rng:NextNumber() < 0.5
	local used = {}
	local function pick(even: boolean): number
		local v
		repeat v = rng:NextInteger(1, maxN) until ((v % 2 == 0) == even) and not used[v]
		used[v] = true
		return v
	end
	local correct = pick(wantEven)
	local values = { correct, pick(not wantEven), pick(not wantEven), pick(not wantEven) }
	shuffle(values)
	local choices = {}
	for i, v in values do choices[i] = tostring(v) end
	return {
		text = if wantEven then "다음 중 짝수는?" else "다음 중 홀수는?",
		choices = choices, answer = table.find(values, correct) :: number,
		hint = string.format("일의 자리가 0, 2, 4, 6, 8이면 짝수, 1, 3, 5, 7, 9이면 홀수예요. 정답은 %d", correct),
	}
end

-- O/X: 계산이 맞는 식인지 (틀린 식에는 아이들의 대표 실수를 넣음)
function gen.trueFalse(hard: boolean)
	local a, b, op, real, wrong
	if rng:NextNumber() < 0.5 then
		repeat a, b = rng:NextInteger(2, 9), rng:NextInteger(2, 9) until a + b > 10
		op, real = "+", a + b
		wrong = if rng:NextNumber() < 0.5 then real + 1 else real - 1
	else
		repeat a, b = rng:NextInteger(11, 18), rng:NextInteger(2, 9) until b > a - 10 and a - b <= 9
		op, real = "-", a - b
		wrong = if rng:NextNumber() < 0.5 then 10 + (b - (a - 10)) else real + 1 -- 일의 자리끼리 거꾸로 뺀 실수
	end
	local isTrue = rng:NextNumber() < 0.5
	return {
		text = string.format("%d %s %d = %d\n이 식은 맞을까요, 틀릴까요?", a, op, b, if isTrue then real else wrong),
		choices = { "O 맞아요", "X 틀려요" }, answer = if isTrue then 1 else 2,
		hint = string.format("%d %s %d = %d 이므로 %s", a, op, b, real, if isTrue then "맞는 식이에요 (O)" else "틀린 식이에요 (X)"),
	}
end

-- +와 - 고르기
function gen.opChoice(hard: boolean)
	local a, b = rng:NextInteger(5, 18), rng:NextInteger(2, 9)
	local plus = rng:NextNumber() < 0.5
	if plus and a + b > 20 then plus = false end
	if not plus and a < b then plus = true end
	local r = if plus then a + b else a - b
	return {
		text = string.format("%d  ○  %d = %d\n○에 알맞은 기호는?", a, b, r),
		choices = { "+", "-" }, answer = if plus then 1 else 2,
		hint = if plus
			then string.format("%d보다 커졌으니 더하기예요: %d + %d = %d", a, a, b, r)
			else string.format("%d보다 작아졌으니 빼기예요: %d - %d = %d", a, a, b, r),
	}
end

-- 학년 → (유형 목록, 어려운 형태 여부). 목록에 같은 유형을 여러 번 넣으면 더 자주 나옴
local function pool(grade: number): ({ string }, boolean)
	if grade <= 1 then return { "make10" }, false end
	if grade == 2 then return { "make10" }, true end
	if grade == 3 then return { "addCarry" }, false end
	if grade == 4 then return { "addCarry" }, true end
	if grade == 5 then return { "subBorrow" }, false end
	if grade == 6 then return { "subBorrow" }, true end
	if grade == 7 then return { "chartBlank", "chartPattern" }, false end
	if grade == 8 then return { "chartBlank", "chartPattern" }, true end
	local all = table.clone(QuizBank.TYPES)
	if grade <= 10 then return all, grade == 10 end
	-- 11학년부터: 생각을 한 번 더 해야 하는 유형 비중 2배
	for _, t in { "story", "threeNum", "trueFalse" } do table.insert(all, t) end
	return all, true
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
