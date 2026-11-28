# Maze Wall Game

미로를 잠깐 외우고, 벽이 사라진 판에서 기억만으로 깃발까지 가는 게임이에요.

- 스테이지: 1단계 3×3(4초), 2단계 5×5(6초), 3단계 8×8(8초), 4단계 10×10(10초)
- 목숨 3개: 숨은 벽에 부딪히면 하나 줄고 그 벽이 드러나요
- 닉네임(중복 불가)으로 스테이지별 랭킹에 기록, 1~3위는 트로피

## 파일

- `index.html`: 게임 전체 (이 파일 하나로 동작)
- `supabase.sql`: 랭킹 서버(Supabase) 설정 SQL

## 랭킹 서버 연결

1. Supabase 프로젝트의 SQL Editor에서 `supabase.sql` 전체를 실행
2. `index.html` 안의 `const CFG={url:'',key:''};`에 프로젝트 URL과 공개(anon / publishable) 키 입력

설정 전에는 기록이 각 브라우저에만 저장돼요.
