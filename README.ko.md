[English](README.md) | **한국어**

<img src="docs/assets/icon.png" alt="아이콘" width="128"/>

# On My Desk
### Your PR? Yeah, it's on my desk. (그 PR이요? 네, 제 책상에 있어요.)

AI와 함께 코딩하면서 코드를 만드는 속도가 훨씬 빨라졌습니다. 그만큼 PR도 빠르게 늘어나고, 리뷰를 기다리는 PR이 쌓여 갑니다.

문제는 이 일이 눈에 보이지 않는다는 점입니다. 책상 위 서류는 쌓이면 보이지만, PR은 브라우저 탭 뒤에 숨어 있습니다.

On My Desk는 그 일을 눈앞에 꺼내 놓습니다. Mac 바탕화면에 책상을 하나 두고, 열려 있는 PR 하나마다 문서를 한 장씩 올려둡니다.

<img src="docs/assets/desk.png" alt="문서가 쌓인 책상" width="640"/>

### 설치

macOS 14 이상이 필요합니다. 두 가지 방법 중 편한 쪽을 고르세요.

**앱 내려받기** (Apple Silicon Mac)

1. [최신 릴리스](https://github.com/ba912/on-my-desk/releases/latest)에서 `OnMyDesk.zip`을 내려받아 열어서 압축을 풉니다.
2. `On My Desk.app`을 응용 프로그램 폴더로 옮기고 더블클릭합니다.
3. 처음 열 때 macOS가 앱을 확인할 수 없다고 합니다. 유료 Apple 개발자 인증서로 서명하지 않았기 때문입니다. 완료를 누른 뒤 시스템 설정 → 개인정보 보호 및 보안에서 아래로 내려 **그래도 열기**를 누릅니다. 한 번만 하면 됩니다.

**또는 명령 한 줄로 설치** (모든 Mac, 경고 없음)

```sh
curl -fsSL https://raw.githubusercontent.com/ba912/on-my-desk/main/scripts/install.sh | sh
```

내 Mac에서 앱을 빌드해 응용 프로그램 폴더에 넣습니다. 1분 정도 걸리고, Xcode가 아니라 Apple 명령줄 도구(`xcode-select --install`)만 있으면 됩니다. 업데이트할 때도 같은 명령을 다시 실행합니다.

### 사용법

처음 실행하면 설정 창이 열립니다. 필터를 하나 추가하면 책상에 문서가 쌓입니다.

**필터.** 필터는 이름, 색, [GitHub 검색 쿼리](https://docs.github.com/search-github/searching-on-github/searching-issues-and-pull-requests)로 이루어집니다. 쿼리에 걸린 PR 하나하나가 그 색의 문서 한 장이 됩니다. 설정의 `Add filter` 메뉴에서 아래 세 가지를 바로 고를 수 있습니다.

| 필터 | 쿼리 |
|---|---|
| 특정 repo의 열린 PR | `is:pr is:open repo:OWNER/REPO` |
| 나에게 온 리뷰 요청 | `is:pr is:open review-requested:@me` |
| 내가 올린 열린 PR | `is:pr is:open author:@me` |

라벨, 조직, `draft:false` 등 GitHub 검색이 이해하는 조건은 모두 쓸 수 있습니다. 한 PR이 여러 필터에 걸리면 한 장만 놓이고, 목록에서 가장 위에 있는 필터의 색을 씁니다.

**책상.** 끌어서 원하는 곳에 둡니다. 우클릭하면 필터와 개수가 나열된 메뉴가 뜨고, 하나를 고르면 GitHub에서 바로 그 목록이 열립니다. 더미는 5분마다 갱신됩니다.

<img src="docs/assets/menu.png" alt="메뉴가 열린 책상" width="548"/>

**개수.** 문서 수는 메뉴바 아이콘 옆에도 표시되고, Dock 아이콘을 켜면 빨간 배지로도 표시됩니다.

<img src="docs/assets/menubar.png" alt="13이 표시된 메뉴바 아이콘" width="225"/>

**설정.** 크기, 책상 너비(좁을수록 금방 쌓입니다), 투명도, 항상 위, 메뉴바 아이콘, Dock 아이콘, 로그인 시 실행. 두 아이콘을 모두 숨겼다면 응용 프로그램에서 On My Desk를 다시 실행하면 설정 창이 열립니다.

**GitHub 토큰.** 공개 저장소는 토큰 없이 됩니다. 비공개 저장소나 `@me`가 들어간 필터를 쓰려면 설정 → General에 개인 액세스 토큰을 붙여넣습니다. PR 읽기 전용 권한이면 충분합니다. Save를 누르면 GitHub이 토큰을 받아들였는지 "Connected as @계정"으로 표시됩니다. 토큰은 macOS Keychain에만 저장됩니다.

### 자주 묻는 질문

##### 왜 이름이 On My Desk인가요?

"It's on my desk(제 책상에 있어요)"는 아직 안 한 리뷰를 누가 물어볼 때 하는 말입니다. 이제는 사실이 됩니다.

##### macOS가 앱을 열 수 없다고 합니다.

내려받은 앱이 Apple 개발자 인증서로 서명되지 않아서 그렇습니다. 시스템 설정 → 개인정보 보호 및 보안에서 아래로 내려 "그래도 열기"를 누릅니다. 명령 한 줄로 설치하면 이 경고가 뜨지 않습니다.

##### Keychain 암호를 계속 물어봅니다.

앱을 업데이트하거나 다시 빌드할 때마다 macOS가 새 앱으로 보고, 저장된 토큰을 넘겨주기 전에 다시 묻습니다. "항상 허용"을 고르세요.

##### 조직의 비공개 저장소가 안 나옵니다.

조직에서 토큰을 승인해야 할 수 있습니다. 세분화된(fine-grained) 토큰은 조직 소유자의 승인이 필요할 수 있고, 클래식 토큰은 조직이 SSO를 쓰면 "Configure SSO → Authorize"를 해야 합니다. 필터가 실패하면 GitHub이 알려준 이유가 메뉴에 표시됩니다.

오류 없이 숫자가 0으로 나온다면 토큰이 그 저장소를 볼 수 없는 경우가 많습니다. GitHub은 토큰이 읽을 수 없는 저장소를 아무 말 없이 결과에서 뺍니다. 세분화된 토큰이라면 Resource owner가 그 조직인지, 해당 저장소가 선택되어 있는지 확인하세요.

##### 문서는 몇 장까지 보이나요?

필터당 100장까지입니다. 메뉴에는 실제 개수가 표시됩니다.

### 문의

질문, 아이디어, 버그 제보는 이 저장소의 이슈로 남겨주세요. 코드를 고치고 싶다면 [CONTRIBUTING.ko.md](CONTRIBUTING.ko.md)를 봐 주세요.

### 개발

```sh
swift test                                   # 단위 테스트
swift run OnMyDesk --demo 45                 # 가짜 문서 45장이 놓인 책상 (GitHub 불필요)
swift run OnMyDesk --demo 45 --snapshot desk.png --bg "#3a5a80"   # PNG로 저장
```

MIT 라이선스.
