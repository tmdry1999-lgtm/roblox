-- 11학년부터 1학년 맵을 다시 쓰므로, 교실 표지판·칠판·책상 글씨를 "내 학년" 기준으로 바꿔 보여준다.
-- (같은 교실이라도 다른 친구 화면에는 그 친구의 학년으로 보임)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameData = require(ReplicatedStorage:WaitForChild("GameData"))
local player = Players.LocalPlayer

local themeNames: { [TextLabel]: string } = {} -- 입구 표지판의 테마 이름 ("크레용 교실" 등)

local function setText(label: TextLabel, text: string)
	if label.Text ~= text then label.Text = text end
end

local function labelOf(part: Instance, className: string): TextLabel?
	local gui = part:FindFirstChildOfClass(className)
	return gui and gui:FindFirstChildOfClass("TextLabel")
end

local function refresh()
	local school = workspace:FindFirstChild("School")
	if not school then return end
	local checkpoint = player:GetAttribute("Checkpoint") or 0
	for _, gradeFolder in school:GetChildren() do
		local p = gradeFolder:GetAttribute("Grade")
		local room = gradeFolder:FindFirstChild("Classroom")
		if type(p) ~= "number" or not room then continue end
		local here = GameData.LogicalRoom(p, checkpoint) -- 이 교실이 나에게 몇 학년인지 (입학 교실 1회차 = 0)
		for _, child in room:GetChildren() do
			if child.Name == "Sign" then
				local label = labelOf(child, "SurfaceGui")
				if label then
					if label.Text:find("으로") then -- 출구: 다음 학년과 필요 지식
						setText(label, string.format("%d학년으로 →\n필요 지식 %d", here + 1, GameData.RequiredKnowledge(here + 1)))
					else -- 입구: "N학년 · 테마"
						themeNames[label] = themeNames[label] or label.Text:match("· (.+)$") or ""
						setText(label, string.format("%d학년 · %s", here, themeNames[label]))
					end
				end
			elseif child.Name == "Blackboard" then
				local grade = math.max(1, here)
				local label = labelOf(child, "SurfaceGui")
				if label then setText(label, string.format("%d학년 칠판\n문제를 풀고 강해지자!", grade)) end
				local prompt = child:FindFirstChildOfClass("ProximityPrompt")
				if prompt then prompt.ObjectText = string.format("%d학년 칠판", grade) end
			elseif child:IsA("Model") and child.Name:match("^Desk") then
				local seat = child:FindFirstChild("Seat")
				local top = child:FindFirstChild("Top")
				local label = top and labelOf(top, "BillboardGui")
				if seat and label then
					-- 서버 deskStats와 같은 규칙: 입학 교실 책상은 그대로, 나머지는 회차만큼 올라감
					local tier = (seat:GetAttribute("DeskTier") or 1) + (if p > 0 then here - p else 0)
					local required = (tier - 1) * 2
					setText(label, if required > 0 then string.format("책상 x%d\n정답 %d개 필요", tier, required) else string.format("책상 x%d", tier))
				end
			end
		end
	end
end

-- 교실은 가까이 가야 불러와지므로(스트리밍) 1초마다 다시 맞춘다
task.spawn(function()
	while true do
		refresh()
		task.wait(1)
	end
end)
