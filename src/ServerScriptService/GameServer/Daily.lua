-- 출석 도장 + 오늘의 숙제 (한국 날짜 기준)
local Daily = {}

Daily.QUEST_REWARD = 15 -- 숙제 1개 완료 시 칭찬 스티커
Daily.QUEST_COUNT = 3

Daily.POOL = {
	{ id = "board", text = "칠판 문제 %d개 맞히기", target = 5 },
	{ id = "desk", text = "책상 문제 %d개 맞히기", target = 5 },
	{ id = "combo", text = "연속 정답 %d번 만들기", target = 3 },
	{ id = "escape", text = "숙제 괴물 %d번 따돌리기", target = 2 },
	{ id = "knowledge", text = "지식 %d 모으기", target = 300 },
	{ id = "sit", text = "책상에 %d초 앉아 있기", target = 60 },
}

function Daily.Today(): number
	return math.floor((os.time() + 9 * 3600) / 86400)
end

-- 같은 날에는 모든 학생이 같은 숙제
function Daily.Pick(day: number)
	local rng = Random.new(day)
	local idx = {}
	for i = 1, #Daily.POOL do idx[i] = i end
	for i = #idx, 2, -1 do
		local j = rng:NextInteger(1, i)
		idx[i], idx[j] = idx[j], idx[i]
	end
	local quests = {}
	for i = 1, Daily.QUEST_COUNT do
		local q = Daily.POOL[idx[i]]
		table.insert(quests, { id = q.id, text = string.format(q.text, q.target), target = q.target, progress = 0, done = false })
	end
	return quests
end

-- 누적 출석일수가 늘수록 조금 더 (빠져도 줄어들지 않음)
function Daily.AttendanceReward(days: number): number
	return 10 + 2 * math.min(days, 10)
end

return Daily
