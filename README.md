# 학년 올리기 (Roblox 교육용 게임)

초등 1학년 수학을 풀면서 강해지는 교실 시뮬레이터. 숙제 괴물에게 쫓기며 학년을 하나씩 올라간다.

- 게임: https://www.roblox.com/games/101267827501323
- 기획 위키: [wiki/index.md](wiki/index.md) (결정 사항은 [wiki/decisions.md](wiki/decisions.md))

## 폴더 구조
```
src/                          Roblox Studio 스크립트 (Rojo 규칙: *.server.lua / *.client.lua / init.*)
  ServerScriptService/GameServer/   서버 (성장·퀴즈·추격·저장) + QuizBank(문제 은행), Daily(출석·숙제)
  ServerStorage/GradeBuilder.lua    학년 맵 절차적 생성기 (테마·난이도·꾸미기·숙제 괴물)
  ReplicatedStorage/GameData.lua    공용 데이터 (학용품 친구, 효과음 ID)
  StarterPlayer/StarterPlayerScripts/  HUD·퀴즈 창, 연출, 학용품 친구 표시, 메뉴
wiki/                         LLM 위키 (레퍼런스 조사, 설계, 테스트 기록)
```

## 브랜치
- `main`: 확정본
- `pre`: 협동 수정용 — 여기서 작업하고 확인 후 `main`에 합친다

## Studio와의 관계
- 원본은 Roblox Studio의 플레이스다. `src/`는 Studio 스크립트를 그대로 내보낸 사본이다.
- 맵(`Workspace.School`)은 Studio에서 `GradeBuilder`로 생성된 결과물이라 이 저장소에는 없다.
- 스크립트를 수정했다면 Studio에 반영(복사 또는 Rojo 동기화)해야 게임에 적용된다.
