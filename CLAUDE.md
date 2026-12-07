# 프로젝트: 로블록스 교육용 게임 맵

사용자와 Claude가 함께 기획하는 Roblox 교육용 게임. 기획 지식은 `wiki/`에 LLM 위키 형태로 쌓는다.

## 위키 규칙
- 모든 문서는 `wiki/` 아래 한국어 마크다운. 진입점은 [wiki/index.md](wiki/index.md).
- 새 페이지를 만들면 `index.md`에 한 줄 추가, 작업 기록은 `log.md`에 날짜와 함께 추가.
- 레퍼런스 조사 결과는 `wiki/references/`, 우리 게임 설계는 `wiki/design/`, 확정된 결정은 `wiki/decisions.md`.
- 출처는 각 페이지 하단 `## 출처`에 링크로 남긴다. 추측과 확인된 사실을 구분해서 쓴다.
- 결정되지 않은 항목은 `미정`/`토론 필요`로 표시하고 지어내지 않는다.
- 페이지끼리는 상대 링크로 연결한다.

## Roblox Studio
- `Roblox_Studio` MCP로 Studio에 연결됨. 게임을 수정하기 전에 어떤 플레이스에서 작업할지 사용자에게 확인한다.
- 플레이스: "학년 올리기" (placeId 101267827501323).

## Git
- GitHub: https://github.com/tmdry1999-lgtm/roblox — `main`(확정본), `pre`(협동 수정용)
- `src/`는 Studio 스크립트의 사본(Rojo 규칙 파일명). Studio에서 스크립트를 고치면 `src/`의 같은 파일도 Studio 원본과 똑같이 갱신한다.
- 커밋·푸시는 사용자가 요청할 때만.
