# Sisyphusball

> There is no summit. Push anyway.

<p align="center">
  <img src="docs/media/demo.gif" width="280" alt="플레이 하이라이트: 유령과 함께 오르기, 스토리, 상점, 결과">
</p>

**▶ [플레이 영상 (2분 40초, 영어·한국어 자막)](design/store/sisyphusball-demo.mp4)**: 오프닝 → 스토리 → 상점과 Pi 결제 → 유령과 경주하는 등반(벽 · 낙석 · 의지 게이지) → 결과 · 업적 · Hall of Fame → 한국어

| 제목 | 스토리 | 상점 | 등반 (유령 경주) |
| :---: | :---: | :---: | :---: |
| <img src="docs/media/title.jpg" width="190"> | <img src="docs/media/story.jpg" width="190"> | <img src="docs/media/shop.jpg" width="190"> | <img src="docs/media/climb.jpg" width="190"> |
| **절벽 구간** | **결과** | **칭호 · 업적** | **Hall of Fame** |
| <img src="docs/media/cliffs.jpg" width="190"> | <img src="docs/media/result.jpg" width="190"> | <img src="docs/media/feats.jpg" width="190"> | <img src="docs/media/hall-of-fame.jpg" width="190"> |

<details>
<summary>Pi Browser 실기기 화면 (2026-11-28)</summary>

<img width="240" alt="Screenshot_20261128_011554_Pi Browser" src="https://github.com/user-attachments/assets/9a016ae9-380a-4a8a-beaa-2d572b5941b9" />
<img width="240" alt="Screenshot_20261128_210355_Pi Browser" src="https://github.com/user-attachments/assets/d958de39-d917-4125-9990-edc6e8da8822" />

</details>

Pi Network에 올리는 Flutter 웹 게임입니다. 게임 문구는 **영어와 한국어**를 지원합니다(제목 화면에서 전환, 처음엔 기기 언어).
누르고 있으면 돌을 산 위로 밀어 올리고, 손을 떼면 경사를 따라 굴러 내려옵니다. 누른 채로 **좌우로 밀면 조종**해서
길을 가로지르는 벽의 틈으로 지나가거나 낙석을 피합니다. 장애물에 부딪히면 돌은 **바닥까지 굴러 떨어지고** 그 판은 끝납니다.

군대에 있는 동안 바로 앞에 닥친 일들을 해 나가면서 인생에 대해 생각하면서 시지프 신화를 읽었고 그에 영감을 받아 만든 게임입니다.

- 점수는 **1m = 1점**이고, 선형적으로 1점씩만 오릅니다 (콤보, 배율, 보너스 없음).
- 모든 플레이어가 **같은 시드로 만들어진 같은 산**을 오릅니다. 산은 **매주 월요일**(UTC 0시) 새로 만들어지고 주간 랭킹도 새로 시작합니다.
- **Hall of Fame**(스코어보드)은 여러 사용자가 동시에 접속해도 비동기로 동작하고, WebSocket으로 실시간 갱신됩니다.
- 모드: **Push Alone**(랭킹 반영), **Push Together**(한 기기 2인 대전). Pi Browser 밖에서는 **Play as Guest**로 플레이합니다.

## 시지프 신화를 담은 장치

"무의미하지만 의미 있어 보이는" 시스템을 의도적으로 설계했습니다.

| 장치 | 의미 |
| --- | --- |
| 1m = 1점, 오직 선형 | 보상은 커지지 않습니다. 매 순간이 같은 무게의 1점입니다. |
| 판이 끝나면 돌은 항상 바닥으로 | 어떤 기록을 세워도 돌은 다시 바닥에서 시작합니다. |
| 미는 사람은 돌을 놓친 자리에 남음 | 돌만 굴러 떨어지고, 사람은 그 자리에 서 있습니다. |
| 의지 게이지 | 멈춰 서 있으면 의지가 닳습니다. 기다린다고 손해가 없지는 않습니다. |
| 칭호 8단계 (`Pebble at the Bottom` → `Happy Sisyphus`) | 그럴듯한 위계지만 마지막 칭호 뒤에도 정상은 없습니다. |
| "At the summit: 0" | 전 세계 누적 거리는 계속 늘지만 이 숫자는 영원히 0입니다. |
| "Every one of those stones is at the bottom." | 개인이 밀어 올린 총 거리를 보여 주고, 곧바로 그 허무를 함께 보여 줍니다. |
| 다른 플레이어가 반투명 돌로 보임 | 같은 산에서 같은 형벌을 받는 다른 사람들이 동시에 존재합니다. |
| 점선 목표선 (My best, #1) | 목표는 보이지만 그 선은 아무것도 움직이지 않습니다. |
| 판이 끝날 때 나오는 문장 | "The rankings rise. The stone falls." / "One must imagine Sisyphus happy. — Albert Camus" |
| 신화로 여는 오프닝과 스토리 | 시지프 신화는 처음 실행할 때의 오프닝이자, 스토리 속에서 되돌아오는 실마리입니다. |

## 게임 요소

1. **산**: 구간마다 풍경이 바뀝니다(산기슭 → 절벽 → 구름 위 → 별밭 → 정상은 없다). 벽(60m부터, 틈으로 통과),
   낙석(먼지가 경고), 자갈 비탈(미는 힘이 약해짐)이 나옵니다. 낙석과 자갈 비탈은 `NEW_OBSTACLES_FROM_WEEK` 주부터의 산에만 나와서,
   이전 주의 산과 랭킹은 그대로입니다.
2. **의지 게이지**: 서 있으면 줄고, 미끄러지면 조금 줄고, 올라가면 다시 찹니다. 다 닳으면 손을 놓은 것으로 끝납니다.
3. **유령 경주**: 이번 주 1등의 등반을 입력 기록 그대로 재생해서 같은 산에서 함께 오릅니다.
4. **스토리**: 서린(은발, Herald)과 세아(빨간 머리, Analyst)의 이야기. 프롤로그와 1장(5화)이 있고, 누적 거리로 해금됩니다.
   판이 끝나면 두 사람 중 한 명이 한마디 합니다. 스크립트는 `app/assets/story/*.{en,ko}.txt` (작성법: [`design/story-guide.md`](design/story-guide.md)).
5. **칭호·업적**: 업적 10개(첫 등반, 벽 통과, 100m, 누적 1,000m, 7일 연속 등). 얻은 업적을 이름 옆 칭호로 달 수 있습니다.
6. **상점(모습)**: 서린과 세아 중 누가 밀지 고르고 스킨을 입습니다. 일부는 Pi로 사고(1π), 일부는 업적으로 얻습니다. 모습은 등반에 영향이 없습니다.
7. **산에 새기기**: Pi로 결제하고(기본 1π) 자기 최고 높이 아래 지점에 짧은 글을 새깁니다. 모두의 산에 보입니다.
8. **Hall of Fame**: 주간 랭킹과 실시간 "지금 밀고 있는 사람들".
9. **소리**: 효과음과 구간마다 바뀌는 음악을 브라우저(Web Audio)에서 실시간으로 합성합니다.

## 구조와 디자인 패턴

모두 Dart로 작성되어 있습니다. JavaScript는 Pi SDK를 불러오는 `<script>` 한 줄뿐이고, 호출은 `dart:js_interop`으로 합니다.

```
packages/sisyphus_core/      순수 Dart, 앱·서버 공용
  src/observer.dart          Subject / Observer (n:m)
  src/game.dart              물리 · 산(장애물) 생성 · Climber · 의지 게이지
  src/replay.dart            입력 기록과 재생 (서버 검증 · 유령)
  src/week.dart              주간 산 달력 · 산 버전
  src/ranks.dart             칭호 · 문장
  src/feats.dart             업적
  src/looks.dart             캐릭터(서린 · 세아)와 스킨
app/lib/
  main.dart                  GameShell: 현재 화면을 고르는 얇은 UI
  app_services.dart          Composition root: 모든 객체 생성 + observer 연결
  events.dart                sealed AppEvent (앱 전체 이벤트)
  copy.dart                  모든 문구 (영어 · 한국어)
  auth/                      AuthService + AuthStrategy (Pi / Guest)
  data/                      ApiClient · LiveFeed · RunReporter · models
  game/                      GameController · GamePainter · 풍경 · 캐릭터 스프라이트
  models/                    Player · Leaderboard · Presence · Screen · Look · Tutorial · Language ...
  story/                     스토리 스크립트 파서 · 라이브러리
  audio/                     효과음 · 생성 음악 (Web Audio)
  payments/ shop/            Pi 결제 흐름 (산에 새기기 · 스킨)
  ui/                        theme · widgets · screens
  pi/                        Pi SDK 브리지 (웹: js_interop, 그 외: stub)
app/assets/                  초상화 · 스프라이트 · 스토리 · 폰트
server/legal/                Privacy Policy · Terms of Service 템플릿
deploy/azure/                Azure VM 배포 (docker compose + Caddy 자동 HTTPS) · 가이드
design/                      앱 아이콘 원본, 스토리 작성 가이드
.github/workflows/ci.yml     테스트 + Docker 이미지 빌드/배포
server/lib/
  sisyphus_server.dart       Composition root (SisyphusServer)
  src/events.dart            sealed ServerEvent
  src/auth/                  AuthService + AuthStrategy (PiAuthStrategy / GuestAuthStrategy)
  src/scores/                ScoreRepository (InMemory / JsonFile) · ScoreService · models
  src/runs/                  RunRegistry · Presence · MountainCalendar · GhostStore
  src/payments/              PaymentDesk (Pi 결제 승인 · 완료 · 취소) · PiPayments
  src/looks/ carvings/       스킨 지급 · 산에 새긴 글
  src/nicknames/             닉네임
  src/live/                  LiveClient · ActivityLog (observers)
  src/http/                  ApiRoutes (얇은 컨트롤러) · middleware · legal
```

| 패턴 | 어디에 | 왜 |
| --- | --- | --- |
| **Observer (n:m)** | `sisyphus_core/src/observer.dart`, 아래 표 | 게임·서버·실시간 피드가 서로를 모른 채 이벤트만 주고받습니다 |
| **Strategy** | `AuthStrategy` (클라이언트·서버 각각) | Pi 로그인과 Guest 로그인을 같은 인터페이스로 교체 가능 |
| **Repository** | `ScoreRepository` → `InMemory` / `JsonFile` | 저장 방식(파일, 나중에 DB)을 서비스 코드와 분리 |
| **Composition root** | `AppServices`, `SisyphusServer` | 객체 생성과 연결을 한 곳에 모아 흐름을 한눈에 봅니다 |
| **Adapter** | `SceneOverlayModel implements SceneOverlay` | 앱 모델을 painter가 필요한 형태(ghost, marker)로 변환 |

### Observer: n:m 연결

모든 subject와 observer가 한 가지 sealed 이벤트 계열(`AppEvent` / `ServerEvent`)을 공유합니다.
그래서 observer 하나가 여러 subject에 붙을 수 있고, observer는 `switch`로 관심 있는 이벤트만 처리합니다.

**클라이언트** (`app/lib/app_services.dart`): subject 4개, observer 5개

| subject ↓ / observer → | RunReporter | ScreenModel | PlayerModel | LeaderboardModel | PresenceModel |
| --- | :---: | :---: | :---: | :---: | :---: |
| GameController (`RunStarted`, `StoneCrashed`, `RunEnded`) | ● | ● | | | |
| RunReporter (`RunRegistered`, `RunRecorded`) | | ● | ● | ● | ● |
| AuthService (`SignedIn`, `SignInFailed`) | | | ● | | |
| LiveFeed (`BoardUpdated`, `PresenceUpdated`) | | | | ● | ● |

`RunReporter`는 observer이면서 subject입니다. 게임 이벤트를 듣고 서버에 기록한 뒤, 그 결과를 다시 알립니다.

**서버** (`server/lib/sisyphus_server.dart`): subject 2개, observer N+1개

| subject ↓ / observer → | LiveClient × N (WebSocket마다 하나) | ActivityLog |
| --- | :---: | :---: |
| ScoreService (`LeaderboardChanged`, `PersonalBest`) | ● | ● |
| RunRegistry (`PresenceChanged`) | ● | |

### 동시 접속 / async 처리

- 서버는 Dart 단일 isolate 이벤트 루프에서 동작하고, `ScoreService.record`는 `await` 없이 한 번에 끝나는 동기 연산이라
  여러 요청이 동시에 들어와도 중간 상태가 섞이지 않습니다.
- `JsonFileScoreRepository`는 저장을 디바운스한 뒤 순서대로 이어서 쓰고, 임시 파일에 쓴 다음 `rename`으로 교체합니다.
- 판이 끝날 때마다 `board`, 1초마다(바뀌었을 때만) `live` 메시지가 모든 `LiveClient`에 전달됩니다.

### 점수 검증 (치트 방지)

- Pi 로그인은 클라이언트에서 `Pi.authenticate(['username'])`으로 받은 accessToken을 서버가
  `GET https://api.minepi.com/v2/me`로 검증합니다. 클라이언트가 보낸 uid나 이름은 믿지 않습니다.
- 판마다 서버가 `runId`를 발급하고, 한 판은 한 번만, 그 판의 주인만 끝낼 수 있습니다.
- 물리상 가장 빠른 상승 속도(`Phys.maxUp` = 4.5m/s)로 계산한 최대값(`maxReachableScore`)을 넘는 점수는 거부합니다(422).
- 판이 끝나면 클라이언트가 입력 기록(누름 · 조종)을 함께 보내고, 서버가 같은 산에서 고정 스텝(1/60초)으로 다시 재생해
  그 입력으로 정말 그 점수가 나오는지 확인합니다(`REPLAY_CHECK`). 물리가 결정론적이라 앱과 서버의 결과가 같습니다.

### 결제

- Pi 결제(산에 새기기, 스킨)는 `PaymentDesk` 한 곳을 거칩니다. 승인 전과 완료 전에 Pi API에서 결제를 다시 읽어
  결제자 · 방향 · 금액 · 상품을 확인합니다. 클라이언트가 보낸 값은 믿지 않습니다.
- 완료는 여러 번 와도 한 번만 지급합니다. 같은 결제의 완료 요청이 동시에 와도 두 번째는 첫 번째를 기다립니다.
- 로그인할 때 Pi가 알려 주는 미완료 결제는, 블록체인 거래가 있으면 완료하고 없으면 취소합니다
  (Pi는 열린 결제가 있으면 새 결제를 막기 때문입니다).

## 로컬 실행

필요: Flutter 3.27 이상 (Dart 3.6 이상). Flutter 3.47.7 / Dart 3.13.5에서 테스트했습니다.

```bash
# 1) 웹 클라이언트 빌드
cd app
flutter pub get
flutter build web --release --wasm --no-web-resources-cdn

# 2) 서버 실행 (app/build/web을 함께 서빙)
cd ../server
dart pub get
dart run bin/server.dart          # http://localhost:8080
```

Pi Browser 밖(일반 브라우저)에서는 Pi 로그인이 안 되므로, `ALLOW_GUEST`가 켜져 있으면 **Play as Guest** 창에서 이름을 입력하고 플레이합니다.

Flutter 개발 서버로 핫 리로드하며 개발하려면 서버를 따로 띄운 뒤:

```bash
cd app
flutter run -d chrome --dart-define=API_BASE=http://localhost:8080
```

### 조작

| | Push Alone | Push Together |
| --- | --- | --- |
| 터치/마우스 | 아무 곳이나 누르고 있기, 누른 채로 좌우로 밀어 조종 | 왼쪽 절반 = P1, 오른쪽 절반 = P2 (멀티터치) |
| 키보드 | Space / ↑ / W로 밀기, ← → / A D로 조종 | P1 = W (A D), P2 = ↑ (← →) |

처음 몇 판은 필요한 순간에 힌트가 나옵니다(누르기, 조종, 벽, 의지, 낙석, 자갈 비탈). 한 번 익힌 힌트는 다시 나오지 않습니다.

## 테스트

```bash
(cd packages/sisyphus_core && dart test)   # observer · 물리 · 산 생성 결정성 · 재생 · 칭호 · 업적 · 스킨
(cd server && dart test)                   # 인증 · 점수 · 재생 검증 · 주간 산 · 결제(중복 · 취소) · WebSocket · 저장
(cd app && flutter test)                   # 위젯 · 입력 · observer 연결 · 상점 · 스토리 파일(영어 · 한국어 짝) · 언어
```

## Pi Network에 올리기

### 1. 개발 중: Sandbox (Development URL)

1. PC에서 웹 빌드 후 서버를 띄웁니다 (`로컬 실행` 참고). 기본값이 sandbox 모드입니다.
2. 포털 **Domain → Your App's development URL**에 `http://localhost:8080`을 넣습니다.
3. **Run in Sandbox**로 열고, 처음 한 번은 폰 Pi Browser로 sandbox 인증을 합니다.

### 2. 배포 (Production App URL)

`main`에 머지되면 GitHub Actions(`.github/workflows/ci.yml`)가 테스트를 돌리고, Docker 이미지를
`ghcr.io/khankhanlee/sisyphusball:latest`로 올립니다. 서버는 이 이미지를 받아서 실행만 합니다.

| 방법 | 비용 | 가이드 |
| --- | --- | --- |
| **Azure for Students** (기본) | 학생 무료: $100 크레딧 + B1s/B2ats v2 VM 12개월 무료 | [`deploy/azure/README.md`](deploy/azure/README.md) |
| Fly.io (대안) | 월 약 $3 | 아래 |

#### Fly.io (대안)

저장소 루트의 `fly.toml`과 `Dockerfile`로 배포합니다.

```bash
fly auth login
fly apps create sisyphusball-testnet          # 이름이 겹치면 fly.toml의 app도 변경
fly volumes create sisyphus_data --region nrt --size 1
fly secrets set CONTACT_EMAIL=<공개할 연락처 이메일>   # 생략 가능
fly deploy && fly scale count 1                # 세션·실시간 피드가 메모리에 있으므로 1대
fly secrets set PI_VALIDATION_KEY=<포털에서 받은 키>
```

### Privacy Policy / Terms of Service

`server/legal/privacy.html`, `server/legal/terms.html`이 원본이고, 서버가 `/privacy`, `/terms`에서 제공합니다.
`{{contact}}` 자리는 `CONTACT_EMAIL` 값으로 채워지고, 비워 두면 Pi Browser의 앱 페이지로 연락하라는 문장이 들어갑니다.
수집하는 데이터(Pi 사용자명·ID, Guest 이름, 점수, 플레이 중 높이)가 바뀌면 이 두 파일도 함께 고쳐야 합니다.

### 환경 변수 (server)

| 이름 | 기본값 | 설명 |
| --- | --- | --- |
| `PORT` | `8080` | 포트 |
| `APP_ENV` | (없음) | `production`이면 `PI_SANDBOX`, `ALLOW_GUEST` 기본값이 `false`가 됩니다 |
| `PI_SANDBOX` | production이 아니면 `true` | 클라이언트 `Pi.init({sandbox})` 값 |
| `ALLOW_GUEST` | production이 아니면 `true` | Pi Browser 밖 Guest 플레이 허용. 운영에서는 꺼서 랭킹에 인증된 Pioneer만 남깁니다 |
| `PI_VALIDATION_KEY` | (없음) | `/validation-key.txt` 응답 |
| `PI_API_BASE` | `https://api.minepi.com` | Pi Platform API 주소 |
| `MOUNTAIN_SEED` | `333077` | 산 모양의 기준 시드. 매주 산은 이 값에서 만들어집니다 |
| `WEEKLY_MOUNTAIN` | `true` | 매주 월요일 0시(UTC, 한국 시간 오전 9시)에 새 산과 새 주간 랭킹. `false`면 산이 바뀌지 않습니다 |
| `REPLAY_CHECK` | `true` | 끝난 등반마다 입력 기록을 서버가 같은 산에서 다시 재생해, 그 입력으로 정말 그 점수가 나오는지 확인합니다 |
| `NEW_OBSTACLES_FROM_WEEK` | `2972` (2026-12-14 주) | 이 주부터의 산에 낙석과 자갈 비탈이 나옵니다. 그 전 주의 산은 그대로라 랭킹과 유령이 바뀌지 않아요. `0`이면 바로 (테스트용) |
| `GHOSTS_FILE` | `DATA_FILE` 옆 `ghosts.json` | 이번 주 1등 등반(유령으로 재생)의 입력 기록 |
| `DATA_FILE` | `data/scores.json` | 랭킹 저장 파일 |
| `WEB_DIR` | `../app/build/web` | 서빙할 Flutter 웹 빌드 경로 |
| `CONTACT_EMAIL` | (없음) | Privacy/Terms 페이지의 연락처 |
| `LEGAL_DIR` | `legal` | `privacy.html`, `terms.html`이 있는 폴더 |
| `PI_API_KEY` | (없음) | Pi Platform 서버 API 키. 없으면 결제(새기기 · 스킨)가 꺼집니다 |
| `CARVE_PRICE` | `1` | 산에 새기기 가격(π) |
| `CARVING_BLOCKLIST` | (없음) | 새길 수 없는 단어 추가, 쉼표로 구분 (기본 목록에 더해짐) |
| `ADMIN_TOKEN` | (없음) | 글귀 관리 API를 여는 운영자 토큰. 비우면 관리 API가 없음 |
| `CARVINGS_FILE` | `DATA_FILE` 옆 `carvings.json` | 산에 새긴 글 |
| `LOOKS_FILE` | `DATA_FILE` 옆 `looks.json` | 입은 모습과 가진 스킨 |
| `NICKNAMES` | `false` | 닉네임 기능 |
| `NICKNAMES_FILE` | `DATA_FILE` 옆 `nicknames.json` | 닉네임 |
| `FLUTTER_ENGINE` | (없음) | 클라이언트 렌더러 설정 (`/api/engine`) |
| `DEBUG_SHOTS` | `false` | 앱 자체 스크린샷 업로드 (디버그용) |

## API

| | 경로 | 설명 |
| --- | --- | --- |
| GET | `/api/config` | `{sandbox, allowGuest, seed, ...}` |
| POST | `/api/auth` | `{accessToken}` 또는 `{guest: true, name}` → `{token, user, standing}` |
| GET | `/api/me` | 내 기록 (Bearer) |
| POST | `/api/me/nickname` | `{nickname}` (Bearer, `NICKNAMES`) |
| GET/POST | `/api/me/look` | 입은 모습과 가진 스킨 / `{character, skin}`으로 갈아입기 (Bearer) |
| POST | `/api/me/title` | `{feat \| null}` 이름 옆 칭호 (Bearer) |
| GET | `/api/leaderboard` | `{top, stats}` |
| GET | `/api/ghost` | 이번 주 1등의 등반 `{username, score, seed, frames, inputs}` |
| POST | `/api/runs` | 판 시작 `{seed}` → `{runId, seed, week}` (Bearer) |
| POST | `/api/runs/{id}/progress` | `{height, x}` 1초마다 — 실시간 "지금 밀고 있는 사람들" |
| POST | `/api/runs/{id}/finish` | `{score, frames, inputs, tz}` → 재생 검증 후 `{isBest, standing, stats}` |
| GET | `/api/carvings` | 산에 새긴 글 (숨겨진 글 제외) |
| POST | `/api/carvings/check` | `{text, height}` 결제 전에 새길 수 있는지 확인 (Bearer) |
| POST | `/api/carvings/report` | `{ref}` 글귀 신고. 서로 다른 Pi 유저 3명이 신고하면 숨김 (Bearer, Guest 불가) |
| GET | `/api/admin/carvings` | 신고 수·숨김 여부를 포함한 전체 글귀 (`X-Admin-Token`) |
| POST | `/api/admin/carvings/hide` | `{ref, hidden}` 글귀 숨기기/복구 (`X-Admin-Token`) |
| POST | `/api/payments/approve` | `{paymentId}` (Bearer) |
| POST | `/api/payments/complete` | `{paymentId, txid}` (Bearer) |
| POST | `/api/payments/cancel` | `{paymentId}` 거래 없이 멈춘 결제 취소 (Bearer) |
| WS | `/ws` | 서버 → 클라이언트: `{"type":"board"\|"live"\|"carvings",...}` |
| POST | `/api/client-log` | 브라우저 오류 기록 |
| GET | `/privacy`, `/terms` | Privacy Policy, Terms of Service (HTML) |
| GET | `/validation-key.txt` | Pi 도메인 검증 키 |

## License

Copyright (c) 2026 KhankhanLee. **All rights reserved.** 코드는 공개되어 있지만 복사·수정·배포·재게시는 허락 없이 할 수 없습니다. 자세한 내용은 [LICENSE](LICENSE).
