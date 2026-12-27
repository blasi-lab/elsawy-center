-- =====================================================================
-- نظام إدارة السنتر — المخطط الكامل
-- Supabase / Postgres. ينفّذ مرة واحدة على مشروع فاضي.
-- كل جدول مربوط بسنتر (centre_id) و RLS بتمنع أي سنتر يشوف بيانات سنتر تاني.
-- =====================================================================

create extension if not exists pgcrypto;

-- ---------------------------------------------------------------------
-- 1) السناتر والحسابات
-- ---------------------------------------------------------------------
create table if not exists public.centres (
  id          uuid primary key default gen_random_uuid(),
  name        text not null,
  phone       text,
  address     text,
  currency    text not null default 'ج.م',
  is_demo     boolean not null default false,
  created_at  timestamptz not null default now()
);

create table if not exists public.profiles (
  id          uuid primary key references auth.users(id) on delete cascade,
  centre_id   uuid references public.centres(id) on delete cascade,
  full_name   text,
  role        text not null default 'secretary' check (role in ('owner','secretary','teacher')),
  teacher_id  uuid,
  active      boolean not null default true,
  created_at  timestamptz not null default now()
);

create or replace function public.my_centre() returns uuid
language sql stable security definer set search_path = public as $$
  select centre_id from public.profiles where id = auth.uid()
$$;

create or replace function public.my_role() returns text
language sql stable security definer set search_path = public as $$
  select role from public.profiles where id = auth.uid() and active
$$;

create or replace function public.is_staff() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce((select role in ('owner','secretary') and active from public.profiles where id = auth.uid()), false)
$$;

create or replace function public.is_owner() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce((select role = 'owner' and active from public.profiles where id = auth.uid()), false)
$$;

-- ---------------------------------------------------------------------
-- 2) القاعات والمدرسين
-- ---------------------------------------------------------------------
create table if not exists public.rooms (
  id          uuid primary key default gen_random_uuid(),
  centre_id   uuid not null default public.my_centre() references public.centres(id) on delete cascade,
  name        text not null,
  capacity    integer not null default 30 check (capacity > 0),
  floor       text,
  notes       text,
  active      boolean not null default true,
  created_at  timestamptz not null default now()
);

create table if not exists public.teachers (
  id          uuid primary key default gen_random_uuid(),
  centre_id   uuid not null default public.my_centre() references public.centres(id) on delete cascade,
  name        text not null,
  phone       text,
  subject     text,
  active      boolean not null default true,
  created_at  timestamptz not null default now()
);

-- ---------------------------------------------------------------------
-- 3) المجموعات والطلاب والتسجيل
--    days: 0=السبت 1=الأحد 2=الاثنين 3=الثلاثاء 4=الأربعاء 5=الخميس 6=الجمعة
-- ---------------------------------------------------------------------
create table if not exists public.groups (
  id          uuid primary key default gen_random_uuid(),
  centre_id   uuid not null default public.my_centre() references public.centres(id) on delete cascade,
  name        text not null,
  stage       text not null default 'ثانوي' check (stage in ('إعدادي','ثانوي')),
  grade       text,
  subject     text,
  teacher_id  uuid references public.teachers(id) on delete set null,
  room_id     uuid references public.rooms(id) on delete set null,
  days        smallint[] not null default '{}',
  start_time  time,
  end_time    time,
  capacity    integer check (capacity is null or capacity > 0),
  price       numeric(10,2),
  active      boolean not null default true,
  created_at  timestamptz not null default now()
);

create table if not exists public.students (
  id            uuid primary key default gen_random_uuid(),
  centre_id     uuid not null default public.my_centre() references public.centres(id) on delete cascade,
  name          text not null,
  phone         text,
  parent_phone  text,
  stage         text check (stage in ('إعدادي','ثانوي')),
  grade         text,
  notes         text,
  code          text unique,
  active        boolean not null default true,
  created_at    timestamptz not null default now()
);

create table if not exists public.enrollments (
  id          uuid primary key default gen_random_uuid(),
  centre_id   uuid not null default public.my_centre() references public.centres(id) on delete cascade,
  student_id  uuid not null references public.students(id) on delete cascade,
  group_id    uuid not null references public.groups(id) on delete cascade,
  status      text not null default 'مسجل' check (status in ('مسجل','انتظار')),
  joined_at   timestamptz not null default now(),
  unique (student_id, group_id)
);

-- ---------------------------------------------------------------------
-- 4) الحصص والحضور
-- ---------------------------------------------------------------------
create table if not exists public.sessions (
  id          uuid primary key default gen_random_uuid(),
  centre_id   uuid not null default public.my_centre() references public.centres(id) on delete cascade,
  group_id    uuid not null references public.groups(id) on delete cascade,
  session_date date not null,
  start_time  time,
  end_time    time,
  room_id     uuid references public.rooms(id) on delete set null,
  status      text not null default 'مجدولة' check (status in ('مجدولة','اتعقدت','ملغية')),
  created_at  timestamptz not null default now(),
  unique (group_id, session_date, start_time)
);

create table if not exists public.attendance (
  id          uuid primary key default gen_random_uuid(),
  centre_id   uuid not null default public.my_centre() references public.centres(id) on delete cascade,
  session_id  uuid not null references public.sessions(id) on delete cascade,
  student_id  uuid not null references public.students(id) on delete cascade,
  status      text not null default 'حاضر' check (status in ('حاضر','غائب','متأخر','بعذر')),
  marked_at   timestamptz not null default now(),
  unique (session_id, student_id)
);

-- ---------------------------------------------------------------------
-- 5) الامتحانات واللجان والمراقبة
-- ---------------------------------------------------------------------
create table if not exists public.exams (
  id          uuid primary key default gen_random_uuid(),
  centre_id   uuid not null default public.my_centre() references public.centres(id) on delete cascade,
  title       text not null,
  exam_date   date not null,
  start_time  time,
  end_time    time,
  group_ids   uuid[] not null default '{}',
  notes       text,
  created_at  timestamptz not null default now()
);

create table if not exists public.committees (
  id                uuid primary key default gen_random_uuid(),
  centre_id         uuid not null default public.my_centre() references public.centres(id) on delete cascade,
  exam_id           uuid not null references public.exams(id) on delete cascade,
  room_id           uuid references public.rooms(id) on delete set null,
  name              text,
  capacity          integer,
  chief_teacher_id  uuid references public.teachers(id) on delete set null,
  created_at        timestamptz not null default now()
);

create table if not exists public.committee_students (
  id            uuid primary key default gen_random_uuid(),
  centre_id     uuid not null default public.my_centre() references public.centres(id) on delete cascade,
  committee_id  uuid not null references public.committees(id) on delete cascade,
  student_id    uuid not null references public.students(id) on delete cascade,
  unique (committee_id, student_id)
);

create table if not exists public.invigilators (
  id            uuid primary key default gen_random_uuid(),
  centre_id     uuid not null default public.my_centre() references public.centres(id) on delete cascade,
  committee_id  uuid not null references public.committees(id) on delete cascade,
  teacher_id    uuid not null references public.teachers(id) on delete cascade,
  role          text not null default 'مراقب' check (role in ('رئيس لجنة','مراقب')),
  unique (committee_id, teacher_id)
);

-- ---------------------------------------------------------------------
-- 6) RLS
-- ---------------------------------------------------------------------
alter table public.centres           enable row level security;
alter table public.profiles          enable row level security;
alter table public.rooms             enable row level security;
alter table public.teachers          enable row level security;
alter table public.groups            enable row level security;
alter table public.students          enable row level security;
alter table public.enrollments       enable row level security;
alter table public.sessions          enable row level security;
alter table public.attendance        enable row level security;
alter table public.exams             enable row level security;
alter table public.committees        enable row level security;
alter table public.committee_students enable row level security;
alter table public.invigilators      enable row level security;

-- السنتر: أعضاؤه بس
drop policy if exists centres_read on public.centres;
create policy centres_read on public.centres for select using (id = public.my_centre());
drop policy if exists centres_update on public.centres;
create policy centres_update on public.centres for update using (id = public.my_centre() and public.is_owner());

-- البروفايل: نفسه أو زملاؤه في نفس السنتر
drop policy if exists profiles_read on public.profiles;
create policy profiles_read on public.profiles for select using (id = auth.uid() or centre_id = public.my_centre());
drop policy if exists profiles_update_self on public.profiles;
create policy profiles_update_self on public.profiles for update using (id = auth.uid()) with check (id = auth.uid());

-- باقي الجداول: قراءة لكل أعضاء السنتر، كتابة للسكرتارية وصاحب السنتر
do $$
declare t text;
begin
  foreach t in array array['rooms','teachers','groups','students','enrollments','sessions','attendance','exams','committees','committee_students','invigilators']
  loop
    execute format('drop policy if exists %I_read on public.%I', t, t);
    execute format('create policy %I_read on public.%I for select using (centre_id = public.my_centre())', t, t);
    execute format('drop policy if exists %I_staff_write on public.%I', t, t);
    execute format('create policy %I_staff_write on public.%I for all using (centre_id = public.my_centre() and public.is_staff()) with check (centre_id = public.my_centre() and public.is_staff())', t, t);
  end loop;
end $$;

-- المدرسين يقدرون يسجّلوا حضور مجموعاتهم بس
drop policy if exists attendance_teacher_write on public.attendance;
create policy attendance_teacher_write on public.attendance for insert
  with check (
    centre_id = public.my_centre()
    and exists (
      select 1 from public.sessions s
      join public.groups g on g.id = s.group_id
      join public.profiles p on p.id = auth.uid()
      where s.id = session_id and p.teacher_id = g.teacher_id
    )
  );

-- ---------------------------------------------------------------------
-- 7) Views
-- ---------------------------------------------------------------------
drop view if exists public.group_stats;
create view public.group_stats with (security_invoker = true) as
select
  g.id as group_id,
  g.centre_id,
  g.name,
  g.stage,
  g.grade,
  g.subject,
  g.capacity,
  g.days,
  g.start_time,
  g.end_time,
  g.price,
  g.room_id,
  g.teacher_id,
  r.name  as room_name,
  r.capacity as room_capacity,
  t.name  as teacher_name,
  (select count(*) from public.enrollments e where e.group_id = g.id and e.status = 'مسجل')  as enrolled,
  (select count(*) from public.enrollments e where e.group_id = g.id and e.status = 'انتظار') as waiting
from public.groups g
left join public.rooms r on r.id = g.room_id
left join public.teachers t on t.id = g.teacher_id;

drop view if exists public.room_stats;
create view public.room_stats with (security_invoker = true) as
select
  r.id as room_id,
  r.centre_id,
  r.name,
  r.capacity,
  r.floor,
  (select count(*) from public.groups g where g.room_id = r.id and g.active) as groups_using,
  coalesce((select sum((select count(*) from public.enrollments e where e.group_id = g.id and e.status = 'مسجل'))
            from public.groups g where g.room_id = r.id and g.active), 0) as seats_booked,
  coalesce((select max((select count(*) from public.enrollments e where e.group_id = g.id and e.status = 'مسجل'))
            from public.groups g where g.room_id = r.id and g.active), 0) as peak_group
from public.rooms r;

-- ---------------------------------------------------------------------
-- 8) دوال مساعدة
-- ---------------------------------------------------------------------

-- إنشاء سنتر جديد لصاحب حساب جديد (بعد التسجيل)
create or replace function public.create_centre(p_name text, p_full_name text)
returns uuid language plpgsql security definer set search_path = public as $$
declare cid uuid;
begin
  if auth.uid() is null then raise exception 'لازم تسجيل دخول'; end if;
  if exists (select 1 from public.profiles where id = auth.uid() and centre_id is not null) then
    raise exception 'الحساب ده مربوط بسنتر بالفعل';
  end if;
  insert into public.centres(name) values (p_name) returning id into cid;
  insert into public.profiles(id, centre_id, full_name, role)
  values (auth.uid(), cid, p_full_name, 'owner')
  on conflict (id) do update set centre_id = cid, full_name = p_full_name, role = 'owner';
  return cid;
end $$;

-- فتح (أو إنشاء) حصة النهاردة لمجموعة
create or replace function public.ensure_session(p_group_id uuid, p_date date)
returns uuid language plpgsql security definer set search_path = public as $$
declare g public.groups; sid uuid;
begin
  select * into g from public.groups where id = p_group_id and centre_id = public.my_centre();
  if g.id is null then raise exception 'المجموعة غير موجودة'; end if;
  select id into sid from public.sessions
    where group_id = p_group_id and session_date = p_date and start_time is not distinct from g.start_time;
  if sid is null then
    insert into public.sessions(centre_id, group_id, session_date, start_time, end_time, room_id)
    values (g.centre_id, g.id, p_date, g.start_time, g.end_time, g.room_id)
    returning id into sid;
  end if;
  return sid;
end $$;

grant execute on function public.create_centre(text, text) to authenticated;
grant execute on function public.ensure_session(uuid, date) to authenticated;
