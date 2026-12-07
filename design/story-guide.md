# 스토리 쓰는 법

챕터 하나는 텍스트 파일 하나예요. `app/assets/story/` 폴더에 넣으면 앱이 알아서 읽어요.
파일 이름 순서가 곧 챕터 순서예요: `01-verdict.txt`, `02-thanatos.txt`, …

## 파일 형식

```text
# title: 판결
# unlock: best 10

@cast sisyphe 시시페
@cast hermes 헤르메스

@bg night-mountain
@left sisyphe
@right hermes

헤르메스: 또 올라가는 거야?
시시페: 내려올 걸 알면서도.
> 바람이 멈췄다.

@panel verdict-1
> 돌이 다시 굴러 내려갔다.
@panel -
```

| 줄 | 뜻 |
|---|---|
| `# title: …` | 챕터 제목 (목록에 보임) |
| `# unlock: …` | 언제 열리는지 (아래 표) |
| `@cast id 이름` | 그림 id와 대사에 쓸 이름을 연결. `헤르메스: …` 라고 쓰면 `hermes` 그림이 밝아져요 |
| `@bg 이름` | 배경 그림 (`assets/story/backgrounds/`). 그림이 없으면 게임 배경을 그대로 써요: `landing`(쉼터), `foothills`, `cliffs`, `clouds`, `starfield`, `nosummit` |
| `@left id` / `@right id` | 왼쪽/오른쪽 인물 (`assets/story/portraits/`). `@right -` 는 비우기 |
| `이름: 대사` | 대사. 말하는 사람이 밝아지고 다른 쪽은 어두워져요 |
| `> 문장` | 나레이션 (이름표 없이 기울임) |
| `@panel 이름` | 만화 컷처럼 그림 한 장을 크게 (`assets/story/panels/`). `@panel -` 로 끝 |
| `// …` | 메모. 게임에 안 나와요 |

### 언제 열리나 (`# unlock:`)

| 값 | 열리는 때 |
|---|---|
| `start` | 처음부터 |
| `runs 1` | 등반 1번 끝내면 (숫자 바꿔도 돼요) |
| `best 10` | 한 번이라도 10m에 닿으면 |
| `total 300` | 누적 300m를 밀면 (충돌해도 줄지 않는 평생 거리. 스토리 바이블의 진행 조건) |
| `feat wall` | 칭호를 얻으면. id: `first-climb`, `wall`, `hundred`, `two-hundred`, `total-1000`, `total-10000`, `streak-3`, `streak-7`, `carver`, `podium` |

새로 열린 챕터는 등반 결과 화면에 "New chapter" 버튼으로 뜨고, 타이틀의 **Story**에서 언제든 다시 볼 수 있어요.
챕터가 하나도 없으면 Story 버튼은 안 보여요.

### 영어와 한국어

게임 타이틀 아래 **언어: 한국어 / Language: English** 로 바꿀 수 있어요 (한국어 폰은 한국어로 시작).
스토리도 같은 챕터를 두 파일로 두면 고른 언어로 나와요:

- `01-verdict.en.txt` (영어)
- `01-verdict.ko.txt` (한국어)

두 파일의 `@`/`#` 줄(그림, 순서, 열리는 조건)은 같게 하고 대사만 번역하면 돼요.
한쪽 언어가 없으면 영어, 그것도 없으면 있는 파일이 나와요.

## 그림

그림이 아직 없으면 그 자리에 실루엣이 나와요. 대본부터 써도 돼요.
파일 이름이 곧 id예요 (`hermes.png` → `@right hermes`). png, webp, jpg 다 돼요.

| 종류 | 폴더 | 권장 |
|---|---|---|
| 인물 | `assets/story/portraits/` | **배경 투명 PNG**, 세로 3:4~9:16, 허리 위 또는 전신, 1000px 이상 높이. 얼굴이 화면 가운데를 보도록 (왼쪽 인물은 오른쪽을, 오른쪽 인물은 왼쪽을) |
| 배경 | `assets/story/backgrounds/` | 세로 9:16 (1080×1920), jpg |
| 만화 컷 | `assets/story/panels/` | 4:5 (1080×1350) 정도, jpg |

시시페는 인물 그림이 없으면 지금 입고 있는 스킨의 상점 초상화를 대신 써요.
젠존제처럼 보이려면 시시페도 투명 배경 인물 그림이 있으면 좋아요 (`sisyphe.png`, 표정별로 `sisyphe-smile.png` 처럼 여러 장도 가능).

### 등장인물 (Story Bible v1.1 기준)

| id | 누구 | 그림 |
|---|---|---|
| `seorin` | 서린 (The Herald). 은백발, 차분함 | 없으면 입고 있는 시시페 스킨 초상화를 써요. **배경 투명 전신 그림이 있으면 좋아요** |
| `sea` ✅ | 세아 (The Analyst). 적발, 날카로움 | 들어 있음: `sea` (정면 전신), `sea-side` (옆모습, 움직임) |
| `bram` | 브램. 더 랜딩 관리인 겸 상점 주인 | 실루엣 |
| `gravel`, `pip` | 리클레이머 리더와 막내 | 실루엣 |
| `odile`, `vance`, `yunseul` | 챕터 2~4 (아키비스트, 어센던트, 윤슬) | 아직 대본 없음 |

지금 들어 있는 대본: 프롤로그(처음부터), 챕터 1 다섯 편(누적 300 / 400 / 500 / 650 / 800m).

스킨 설명에 이미 이야기 조각이 있어요. 엮어 쓰면 스킨과 스토리가 이어져요:
Exile "유배될 때 입은 옷", Starlight "없는 정상을 위해 차려입은", Lilac "짧은 유예. 오래가지 않는다",
Herald "돌이 떨어지는 걸 지켜보라고 신들이 보낸", Envoy "판결을 들고 온다. 바뀌지 않았다".

## 넣는 법

대본(.txt)과 그림을 채팅으로 보내 주시면 제가 넣어 드려요. GitHub에서 직접 `app/assets/story/` 에 올려도 되고요.
