# +1 Speed Keyboard Escape (키보드 달리기)

사용자가 지정한 키보드 달리기 레퍼런스. Roblox 정식 제목 "[UPD] +1 Speed Keyboard Escape", 제작 그룹 XSpeed Games(가이드에 따라 SecretVerse Studio로도 표기). 사탕·초콜릿 키보드로 된 세계를 달리는 오비 + 시뮬레이터.

> 코드는 볼 수 없음: 남의 게임 스크립트는 서버에 있거나 다운로드가 막혀 있고, 클라이언트 코드를 뽑아내는 것은 Roblox 약관 위반. 아래는 공개 가이드와 게임 설명으로 **시스템을 역설계**한 것.

## 핵심 루프
1. 걷기/트레드밀로 **Speed** 상승 ("Every step = +1 Speed")
2. Speed로 스테이지 클리어 (더 긴 점프, 적 추격 회피)
3. 스테이지 끝 안전지대의 노란 패드 → **Wins** 획득 + 스폰으로 텔레포트
4. Wins로 Trail·Aura·텔레포트 구매
5. 레벨 조건 달성 시 **Rebirth** → Speed 0으로 초기화, 영구 배수 획득
6. 반복

## 시스템 상세
### Speed와 레벨
- 걸음마다 Speed 증가, 일정 Speed를 넘으면 레벨 상승 → 레벨이 Rebirth 조건
- 트레드밀(방치형 성장): 초콜릿 1x 무료, 다이아 9x·관리자 100x는 Robux. 스폰과 각 스테이지 안전지대에 있음
- 시작 보너스: 좋아요·그룹 가입·소셜 코드 각 15,000 Speed

### 스테이지 (13개)
- 뒤로 갈수록 점프 거리 증가, 밟고 몇 초 뒤 사라지는 다리, 더 빠른 적
- 실패하면 처음으로 ("one wrong step and you're back at the start")
- 각 스테이지 뒤 안전지대: 트레드밀 + 노란 패드(체크포인트 겸 보상)

### Wins와 텔레포트 비용
| 스테이지 | Wins | Robux |
|---|---|---|
| 2 | 2 | 3 |
| 3 | 6 | 5 |
| 4 | 20 | 10 |
| 5 | 40 | 15 |
| 6 | 100 | 20 |
| 7 | 200 | 25 |
| 8 | 300 | 30 |
| 9 | 600 | 40 |
| 10 | 1,000 | 50 |
| 11 | 2,000 | 65 |
| 12 | 5,000 | 79 |
| 13 | 20,000 | 99 |

→ 비용이 대략 2~3배씩 늘어나는 지수 곡선. 공략은 "버틸 수 있는 최고 스테이지 바로 아래"를 반복 파밍하라고 권장.

### Trail (하나만 장착, 걸음당 배수)
| Trail | 배수 | Wins | Robux |
|---|---|---|---|
| Green | 1.5x | 500 | 19 |
| Blue | 2x | 1,500 | 29 |
| Purple | 3x | 5,000 | 59 |
| Red | 4x | 25,000 | 139 |
| Rainbow | 5x | 100,000 | 249 |
| Galaxy | 10x | - | 399 |
| Choco | 20x | - | 499 |

- Aura: Trail과 같은 방식, 배수가 Trail 위에 곱해짐 (수치 미확인)

### Rebirth
- 레벨 조건 충족 시 버튼 등장, Speed를 0으로 초기화하고 영구 배수 획득 (배수·조건 수치 미확인)

## 역설계한 시스템 구성 (우리가 만든다면)
| 시스템 | 데이터 | 비고 |
|---|---|---|
| 스탯 | `Speed`, `Level`, `Wins`, `Rebirths` | DataStore 저장, leaderstats 표시 |
| 이동 → 스탯 | 걸음/이동거리 감지 → `Speed += 1 × 배수` | 서버에서 계산 (클라이언트 신뢰 금지) |
| 스탯 → 이동 | `Humanoid.WalkSpeed`, `JumpPower`를 Speed로부터 계산 | 상한(cap) 필요 |
| 배수 | 최종 배수 = Trail × Aura × Rebirth × 트레드밀 | 곱연산 구조 |
| 스테이지 | 체크포인트 패드, 낙하 시 리스폰, 사라지는 발판 | |
| 상점 | Trail/텔레포트, Wins와 Robux 이중 가격 | |

## 교육 게임 관점
- "움직이면 +1"을 그대로 두고, **퀴즈 정답이 배수(Trail/Aura 역할)를 주는 구조**가 가장 자연스럽게 붙음
- 사라지는 다리·자판 발판은 "정답 키를 밟아야 건널 수 있는 다리"로 바꾸기 좋음
- 실패 시 처음으로 돌아가는 처벌은 교육용으로는 너무 강할 수 있음 → 안전지대 체크포인트 유지

## 출처
- [allthings.how — speed, wins, rebirth 가이드](https://allthings.how/1-speed-keyboard-escape-how-to-build-speed-farm-wins-and-rebirth/) (2026-06-18 업데이트, 수치 출처)
- [Roblox 게임 페이지](https://www.roblox.com/games/81245647985532)
- [PC Gamer 코드 기사](https://www.pcgamer.com/roblox/1-speed-keyboard-escape-codes/), [Beebom 코드 기사](https://beebom.com/1-speed-keyboard-escape-codes/)
- 참고: builtbybit에 이 게임을 본뜬 유료 템플릿 키트가 판매 중이나 페이지 접근 불가(403)로 내용 미확인
