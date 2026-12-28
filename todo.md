# 여울 — 작업 목록

## 유료 순간 고치기 (2026-12-28)

- [x] 연도만 · 연월까지 날짜 적기를 Pro 에서 무료로 내림 (PlanFeature.datePrecision 지움, 편집 화면 문턱 걷음, 비교표는 무료 줄로, Spec proOnly 에서 뺌)
- [x] 셋째 타임라인 페이월에 무료로 계속 쓰는 길 한 줄 (하나 지우기 · 해시태그로 나누기), 25개 언어
- [x] 릴리즈노트 2026.53.1 (25개 언어)
- [ ] 스토어 설명: Pro 줄에 날짜 정밀도를 적은 적이 없어 어긋난 곳이 없다. 무료 줄에 더 적을지는 다음 문구 손볼 때
- [ ] 순간을 N개 남긴 직후의 Plus 제안: 남긴 직후는 만족도 질문이 서는 자리라 겹쳐서 넣지 않음
- [ ] 사람이 정할 것: 무료 체험을 둘지 (지금은 연 구독 첫 해 할인만)

## 아이폰 듀오 대응 (2026-10-30, 듀오 시뮬레이터 빌드 성공 · `-FoldPretend` 세로 화면 · 접힌 바깥 화면 확인 · 실기기 확인 안 함)
- [x] 앱 루트에 `.foldAware()` (LeeoKit Fold) — 시트 · 알림창이 접힌 선을 비킨다
- [x] 펴면 왼쪽(세로면 아래) 타임라인 목록 | 오른쪽(위) 고른 타임라인. 목록을 누르면 밀어 넣지 않고 오른쪽 판에 연다. 아직 연 것이 없으면 맥처럼 첫 타임라인 (`TimelineListView`)
- [x] 펴고 접어도 보던 타임라인이 이어진다: 열어 둔 채 펴면 그 타임라인이 오른쪽으로 가고 왼쪽은 목록, 접으면 오른쪽에서 보던 것을 목록 위에 열어 둔다 (`carryOpened`)
- [x] 툴바 글자 버튼에 아이콘: 취소 · 저장 · 만들기 · 완료. 맥은 `titleOnlyOnMac()` 으로 글자 그대로 (새 문자열 없음)
- [ ] 태그 타임라인을 목록 바로 위에 열어 둔 채 펴면 왼쪽에 그대로 남는다(오른쪽으로 옮기지 않음)
- [ ] 가로로 편 화면 · 실기기 확인
- 확인: 듀오 시뮬레이터에 `-localOnly -demoSeed scripts/screenshot_demo/ko.json -demoScreen list -FoldPretend`, 바깥 화면은 `simctl io … screenshot --display=<바깥 화면 UUID>`

## 완료
- [x] 빌드 에러 해결 — `DEVELOPMENT_TEAM = QGAQ3AY3R3`을 Debug/Release 타겟에 추가
      (원인: 팀 미설정 → 실기기 빌드 시 "Signing for 'Yeoul' requires a development team")
- [x] 키보드가 안 내려가는 문제 — `@FocusState` + 키보드 툴바 "완료" +
      드래그로 내리기(`scrollDismissesKeyboard`) + 입력 필드 바깥 탭 시 내림(`Support/KeyboardDismiss`)
- [x] 타임라인을 세로로 전환 (`TimelineTrackView`) — 아이폰 세로 비율에 맞춤
- [x] 시간 간격을 절대적으로 표현 — 전체에 하나의 pt/day 배율. 시뮬레이터에서 3일:5일 = 285px:475px로 검증
- [x] 노드 탭 → 사진·내용이 그 자리에서 펼쳐짐 (`.snappy` 0.32s)
- [x] 사진이 카드 폭을 밀어내던 레이아웃 버그 수정 (`scaledToFill` → 레이아웃에 관여 않는 오버레이)
- [x] 빌드 검증 — Debug/Release × 시뮬레이터/실기기 4개 구성 에러·경고 0

- [x] 마일스톤 카드 날짜로 그 날 찍은 사진 찾기 (`Support/DayPhotoFinder`) → 직접 찾기로 이어짐
      시뮬레이터 검증: 예측자 matched=3, 썸네일 3장, 원본 551x1200 / 47KB 압축까지 확인
- [x] 썸네일이 항상 nil이던 버그 수정 — `.fastFormat`은 캐시 없는 사진에 nil을 반환

- [x] 순간에 해시태그 달기 — 칩 표시, 기존 태그 자동 추천
- [x] 태그를 누르면 그 태그의 모든 순간으로 타임라인 재구성 (`TagTimelineView`)
- [x] 재구성한 타임라인 저장 — `Timeline.tagFilter`를 쓰는 '저장된 뷰' 방식
      시뮬레이터 검증: 두 타임라인에 걸친 #처음 4개 수집, 목록에 태그 타임라인 표시,
      삭제해도 순간 5개 그대로(before=5 after=5), 구 스키마 데이터 마이그레이션 성공
- [x] 태그 색이 실행마다 바뀌던 버그 수정 — `hashValue`는 프로세스마다 시드가 다름

- [x] 카드 디자인 4종(기본·포스터·필름·여백) — 사진과 타이포를 살린 레이아웃
- [x] 카드마다 디자인 선택 + 도식 스와치 + 실시간 미리보기
      시뮬레이터 검증: 4종 렌더, Form 안 미리보기 레이아웃, styleID 마이그레이션 성공

- [x] 앱 아이콘 — 명조 '결' + 옅은 결무늬 바탕, 라이트/다크/틴트 3종
      (`Tools/MakeAppIcon.swift`로 재생성 가능). 이전에 비어 있어 제출 검증에 걸리던 항목

- [x] 앱 이름 '결' → '여울' (App Store 이름은 2글자 이상이어야 함)
      표시 이름·앱 내 제목·아이콘·번들 ID(com.leeo.yeoul) 교체.
      주의: 번들 ID가 바뀌어 기기에서는 별개 앱으로 취급됩니다 — 기존 설치본의 기록은
      새 앱으로 넘어오지 않고, 예전 앱이 따로 남아 있습니다.

- [x] macOS 앱 별도 프로젝트(`YeoulMac.xcodeproj`) — NavigationSplitView로 넓은 화면 활용
- [x] 공통 코드를 `Shared/`로 분리, 두 프로젝트가 동기화 그룹으로 참조
- [x] iCloud(CloudKit) 공유 설정 — 같은 컨테이너 `iCloud.com.leeo.yeoul`
      CloudKit 제약에 맞춰 모델 수정(기본값, 관계 옵셔널화)
- [x] 맥에서 카드가 창 전체로 늘어나던 문제 — 읽기 좋은 컬럼 폭(760pt)으로 제한
- [x] iOS용 플로팅 '순간 추가' 버튼을 맥에서는 툴바로

- [x] 맥에서 편집 시트가 화면보다 길어져 스크롤도 안 되고 사진 섹션에 닿을 수 없던 문제
      — 시트에 크기를 주어 Form이 그 안에서 스크롤되게 함 (`editorSheetFrame`)
- [x] 맥 Form을 grouped 스타일로 (기본 2열 격자에서 넓은 행이 눌리던 문제)
- [x] macOS App Category 누락 경고 해소

## 다음 단계 후보
- [ ] 압축된 구간(점선)을 핀치로 펴보기
- [ ] iCloud 동기화: `ModelConfiguration(cloudKitDatabase: .automatic)` + CloudKit capability
- [ ] 순간당 사진 여러 장
- [x] 날짜 정밀도(연도만/월만) — 2026-12-24 CloudKit 스키마(`CD_precisionID`, 큰 사진용 `CD_photoData_ckAsset`)를 Production 에 배포하고 main 에 합침
- [ ] 이미지·PDF로 내보내기
- [ ] 제한 접근(limited) 시 `presentLimitedLibraryPicker`로 사진 더 고르기
- [ ] 날짜로 찾기를 사진 외 다른 기록(메모 등)으로 확장
- [ ] 태그 여러 개를 AND/OR로 묶어 재구성하기
- [ ] 태그 이름 바꾸기·병합
- [ ] 타임라인 단위로 카드 디자인 일괄 변경
- [ ] 카드 이미지로 내보내 공유하기
- [ ] **실제 iCloud 동기화 확인** — 프로비저닝 프로파일이 있어야 검증 가능 (아래 참고)
- [ ] 맥 전용: 여러 타임라인 나란히 보기, 창 여러 개
- [ ] 원하면 프로젝트·타깃·디렉터리·GitHub 레포 이름까지 Yeoul로 개명 (지금은 내부 코드명이 Yeoul)

## 확인 필요
CloudKit 동기화는 **아직 실제로 확인하지 못했습니다.** App ID에 iCloud 기능을 켜고
프로비저닝 프로파일을 만들어야 하는데, 이는 Apple 개발자 계정을 변경하는 일이라
임의로 실행하지 않았습니다. Xcode에서 두 프로젝트를 열고 Run 하면 자동으로 처리되거나,
`xcodebuild ... -allowProvisioningUpdates`로 진행할 수 있습니다.
