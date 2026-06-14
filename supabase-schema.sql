-- 학교 출석 체크 사이트용 Supabase SQL (에러 방지 버전)
-- 처음 설치 중이거나 이전 SQL이 중간에 실패했다면 이 전체 코드를 Supabase SQL Editor에서 실행하세요.
-- 주의: 아래 DROP 문은 기존 출석 데이터를 삭제합니다.

-- 이전에 실패하면서 남은 함수/테이블 제거
drop function if exists public.teacher_delete_record(text, text, uuid);
drop function if exists public.teacher_delete_record(text, text, text);
drop function if exists public.teacher_update_status(text, text, uuid, text);
drop function if exists public.teacher_update_status(text, text, text, text);
drop function if exists public.teacher_get_attendance(text, text, date);
drop function if exists public.student_check_in(text, text, text, text);
drop function if exists public.check_admin_pin(text, text);

drop table if exists public.attendance_records cascade;
drop table if exists public.class_settings cascade;

-- 반/관리자 설정 테이블
create table public.class_settings (
  class_code text primary key,
  class_name text not null default '우리 반',
  admin_pin_hash text not null,
  created_at timestamptz not null default now()
);

-- 출석 기록 테이블
-- id는 확장 프로그램 없이 만들 수 있도록 text + md5 기반으로 생성합니다.
create table public.attendance_records (
  id text primary key default md5(random()::text || clock_timestamp()::text),
  class_code text not null references public.class_settings(class_code) on delete cascade,
  student_id text not null,
  student_name text not null,
  status text not null default 'present' check (status in ('present', 'late', 'absent')),
  note text,
  attendance_date date not null default ((now() at time zone 'Asia/Seoul')::date),
  checked_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (class_code, student_id, attendance_date)
);

-- 기본 반 설정
-- 실제 사용 전 class_code, class_name, 관리자 PIN('1234')을 바꿔도 됩니다.
insert into public.class_settings (class_code, class_name, admin_pin_hash)
values ('demo-class', '데모 반', md5('1234'));

-- RLS 켜기
alter table public.class_settings enable row level security;
alter table public.attendance_records enable row level security;

-- 관리자 PIN 확인 함수
create or replace function public.check_admin_pin(p_class_code text, p_admin_pin text)
returns boolean
language sql
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.class_settings
    where class_code = p_class_code
      and admin_pin_hash = md5(p_admin_pin)
  );
$$;

-- 학생 출석 체크 함수
create or replace function public.student_check_in(
  p_class_code text,
  p_student_id text,
  p_student_name text,
  p_note text default ''
)
returns table (
  id text,
  class_code text,
  student_id text,
  student_name text,
  status text,
  note text,
  attendance_date date,
  checked_at timestamptz
)
language plpgsql
security definer
set search_path = public
as $$
begin
  if not exists (select 1 from public.class_settings cs where cs.class_code = trim(p_class_code)) then
    raise exception '존재하지 않는 반 코드입니다.';
  end if;

  if length(trim(p_student_id)) < 1 or length(trim(p_student_name)) < 1 then
    raise exception '학번과 이름은 필수입니다.';
  end if;

  return query
  insert into public.attendance_records as ar (
    class_code,
    student_id,
    student_name,
    status,
    note,
    attendance_date,
    checked_at,
    updated_at
  )
  values (
    trim(p_class_code),
    trim(p_student_id),
    trim(p_student_name),
    'present',
    nullif(trim(coalesce(p_note, '')), ''),
    (now() at time zone 'Asia/Seoul')::date,
    now(),
    now()
  )
  on conflict (class_code, student_id, attendance_date)
  do update set
    student_name = excluded.student_name,
    status = 'present',
    note = excluded.note,
    checked_at = now(),
    updated_at = now()
  returning ar.id, ar.class_code, ar.student_id, ar.student_name, ar.status, ar.note, ar.attendance_date, ar.checked_at;
end;
$$;

-- 관리자 출석 목록 조회 함수
create or replace function public.teacher_get_attendance(
  p_class_code text,
  p_admin_pin text,
  p_date date default ((now() at time zone 'Asia/Seoul')::date)
)
returns table (
  id text,
  student_id text,
  student_name text,
  status text,
  note text,
  attendance_date date,
  checked_at timestamptz
)
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.check_admin_pin(p_class_code, p_admin_pin) then
    raise exception '관리자 PIN이 올바르지 않습니다.';
  end if;

  return query
  select ar.id, ar.student_id, ar.student_name, ar.status, ar.note, ar.attendance_date, ar.checked_at
  from public.attendance_records ar
  where ar.class_code = p_class_code
    and ar.attendance_date = p_date
  order by ar.student_id asc, ar.checked_at asc;
end;
$$;

-- 관리자 상태 변경 함수
create or replace function public.teacher_update_status(
  p_class_code text,
  p_admin_pin text,
  p_id text,
  p_status text
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.check_admin_pin(p_class_code, p_admin_pin) then
    raise exception '관리자 PIN이 올바르지 않습니다.';
  end if;

  if p_status not in ('present', 'late', 'absent') then
    raise exception '상태 값이 올바르지 않습니다.';
  end if;

  update public.attendance_records
  set status = p_status, updated_at = now()
  where id = p_id and class_code = p_class_code;
end;
$$;

-- 관리자 기록 삭제 함수
create or replace function public.teacher_delete_record(
  p_class_code text,
  p_admin_pin text,
  p_id text
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.check_admin_pin(p_class_code, p_admin_pin) then
    raise exception '관리자 PIN이 올바르지 않습니다.';
  end if;

  delete from public.attendance_records
  where id = p_id and class_code = p_class_code;
end;
$$;

-- 브라우저에서 RPC 함수를 호출할 수 있게 허용
grant execute on function public.check_admin_pin(text, text) to anon;
grant execute on function public.student_check_in(text, text, text, text) to anon;
grant execute on function public.teacher_get_attendance(text, text, date) to anon;
grant execute on function public.teacher_update_status(text, text, text, text) to anon;
grant execute on function public.teacher_delete_record(text, text, text) to anon;
