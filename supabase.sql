-- Maze Wall Game 랭킹 서버 설정
-- Supabase 대시보드 > SQL Editor 에 전체를 붙여넣고 Run 을 누르세요. 여러 번 실행해도 안전합니다.

create extension if not exists pgcrypto;

-- 플레이어: 닉네임은 대소문자 구분 없이 중복 불가
create table if not exists public.players (
  nickname   text primary key check (char_length(nickname) between 2 and 12),
  token      uuid not null,
  created_at timestamptz not null default now()
);
create unique index if not exists players_nickname_lower on public.players (lower(nickname));

-- 기록: 스테이지 1~13
create table if not exists public.scores (
  id         bigint generated always as identity primary key,
  nickname   text not null references public.players(nickname) on delete cascade,
  stage      int  not null,
  time_ms    int  not null check (time_ms between 300 and 3600000),
  hits       int  not null check (hits between 0 and 4),
  moves      int  not null check (moves between 1 and 10000),
  created_at timestamptz not null default now()
);
-- 스테이지 1~13 (3×3 ~ 15×15), 앞으로 늘릴 여유를 두고 20까지 허용. 예전 설정을 썼다면 여기서 바꿔 줍니다
alter table public.scores drop constraint if exists scores_stage_check;
alter table public.scores add constraint scores_stage_check check (stage between 1 and 20);
create index if not exists scores_stage_time on public.scores (stage, time_ms, hits, created_at);

-- 테이블은 직접 읽고 쓸 수 없게 잠그고, 아래 함수로만 접근합니다
alter table public.players enable row level security;
alter table public.scores  enable row level security;
revoke all on public.players from anon, authenticated;
revoke all on public.scores  from anon, authenticated;

-- 닉네임 사용 가능 여부
create or replace function public.nickname_available(p_nick text)
returns boolean language sql stable security definer set search_path = public as $$
  select not exists (select 1 from players where lower(nickname) = lower(btrim(p_nick)));
$$;

-- 닉네임 등록: 성공하면 이 기기용 비밀 토큰을 돌려줍니다
create or replace function public.register_player(p_nick text)
returns uuid language plpgsql security definer set search_path = public as $$
declare t uuid := gen_random_uuid();
begin
  p_nick := btrim(p_nick);
  if p_nick !~ '^[0-9A-Za-z가-힣_]{2,12}$' then
    raise exception 'invalid_nickname';
  end if;
  begin
    insert into players(nickname, token) values (p_nick, t);
  exception when unique_violation then
    raise exception 'nickname_taken';
  end;
  return t;
end $$;

-- 기록 제출: 닉네임과 토큰이 맞아야만 저장
create or replace function public.submit_score(p_nick text, p_token uuid, p_stage int, p_time_ms int, p_hits int, p_moves int)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from players where nickname = p_nick and token = p_token) then
    raise exception 'not_allowed';
  end if;
  insert into scores(nickname, stage, time_ms, hits, moves)
  values (p_nick, p_stage, p_time_ms, p_hits, p_moves);
end $$;

-- 스테이지 랭킹: 닉네임마다 최고 기록 1개, 빠른 시간 > 적게 부딪힘 > 먼저 달성 순
create or replace function public.leaderboard(p_stage int, p_limit int default 50)
returns table(rank bigint, nickname text, time_ms int, hits int, moves int, created_at timestamptz)
language sql stable security definer set search_path = public as $$
  with best as (
    select distinct on (s.nickname) s.nickname, s.time_ms, s.hits, s.moves, s.created_at
    from scores s
    where s.stage = p_stage
    order by s.nickname, s.time_ms, s.hits, s.created_at
  )
  select row_number() over (order by b.time_ms, b.hits, b.created_at) as rank,
         b.nickname, b.time_ms, b.hits, b.moves, b.created_at
  from best b
  order by b.time_ms, b.hits, b.created_at
  limit least(greatest(p_limit, 1), 100);
$$;

revoke all on function public.nickname_available(text) from public;
revoke all on function public.register_player(text) from public;
revoke all on function public.submit_score(text, uuid, int, int, int, int) from public;
revoke all on function public.leaderboard(int, int) from public;
grant execute on function public.nickname_available(text) to anon, authenticated;
grant execute on function public.register_player(text) to anon, authenticated;
grant execute on function public.submit_score(text, uuid, int, int, int, int) to anon, authenticated;
grant execute on function public.leaderboard(int, int) to anon, authenticated;
