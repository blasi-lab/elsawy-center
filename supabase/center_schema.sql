create schema if not exists center;
set search_path = center, public;

-- =====================================================================
-- نظام إدارة السنتر — المخطط الكامل
-- Supabase / Postgres. ينفّذ مرة واحدة على مشروع فاضي.
-- كل جدول مربوط بسنتر (centre_id) و RLS بتمنع أي سنتر يشوف بيانات سنتر تاني.
-- =====================================================================



-- ---------------------------------------------------------------------
-- 1) السناتر والحسابات
-- ---------------------------------------------------------------------
create table if not exists center.centres (
  id          uuid primary key default gen_random_uuid(),
  name        text not null,
  phone       text,
  address     text,
  currency    text not null default 'ج.م',
  is_demo     boolean not null default false,
  created_at  timestamptz not null default now()
);

create table if not exists center.profiles (
  id          uuid primary key references auth.users(id) on delete cascade,
  centre_id   uuid references center.centres(id) on delete cascade,
  full_name   text,
  role        text not null default 'secretary' check (role in ('owner','secretary','teacher')),
  teacher_id  uuid,
  active      boolean not null default true,
  created_at  timestamptz not null default now()
);

create or replace function center.my_centre() returns uuid
language sql stable security definer set search_path = public as $$
  select centre_id from center.profiles where id = auth.uid()
$$;

create or replace function center.my_role() returns text
language sql stable security definer set search_path = public as $$
  select role from center.profiles where id = auth.uid() and active
$$;

create or replace function center.is_staff() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce((select role in ('owner','secretary') and active from center.profiles where id = auth.uid()), false)
$$;

create or replace function center.is_owner() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce((select role = 'owner' and active from center.profiles where id = auth.uid()), false)
$$;

-- ---------------------------------------------------------------------
-- 2) القاعات والمدرسين
-- ---------------------------------------------------------------------
create table if not exists center.rooms (
  id          uuid primary key default gen_random_uuid(),
  centre_id   uuid not null default center.my_centre() references center.centres(id) on delete cascade,
  name        text not null,
  capacity    integer not null default 30 check (capacity > 0),
  floor       text,
  notes       text,
  active      boolean not null default true,
  created_at  timestamptz not null default now()
);

create table if not exists center.teachers (
  id          uuid primary key default gen_random_uuid(),
  centre_id   uuid not null default center.my_centre() references center.centres(id) on delete cascade,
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
create table if not exists center.groups (
  id          uuid primary key default gen_random_uuid(),
  centre_id   uuid not null default center.my_centre() references center.centres(id) on delete cascade,
  name        text not null,
  stage       text not null default 'ثانوي' check (stage in ('إعدادي','ثانوي')),
  grade       text,
  subject     text,
  teacher_id  uuid references center.teachers(id) on delete set null,
  room_id     uuid references center.rooms(id) on delete set null,
  days        smallint[] not null default '{}',
  start_time  time,
  end_time    time,
  capacity    integer check (capacity is null or capacity > 0),
  price       numeric(10,2),
  active      boolean not null default true,
  created_at  timestamptz not null default now()
);

create table if not exists center.students (
  id            uuid primary key default gen_random_uuid(),
  centre_id     uuid not null default center.my_centre() references center.centres(id) on delete cascade,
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

create table if not exists center.enrollments (
  id          uuid primary key default gen_random_uuid(),
  centre_id   uuid not null default center.my_centre() references center.centres(id) on delete cascade,
  student_id  uuid not null references center.students(id) on delete cascade,
  group_id    uuid not null references center.groups(id) on delete cascade,
  status      text not null default 'مسجل' check (status in ('مسجل','انتظار')),
  joined_at   timestamptz not null default now(),
  unique (student_id, group_id)
);

-- ---------------------------------------------------------------------
-- 4) الحصص والحضور
-- ---------------------------------------------------------------------
create table if not exists center.sessions (
  id          uuid primary key default gen_random_uuid(),
  centre_id   uuid not null default center.my_centre() references center.centres(id) on delete cascade,
  group_id    uuid not null references center.groups(id) on delete cascade,
  session_date date not null,
  start_time  time,
  end_time    time,
  room_id     uuid references center.rooms(id) on delete set null,
  status      text not null default 'مجدولة' check (status in ('مجدولة','اتعقدت','ملغية')),
  created_at  timestamptz not null default now(),
  unique (group_id, session_date, start_time)
);

create table if not exists center.attendance (
  id          uuid primary key default gen_random_uuid(),
  centre_id   uuid not null default center.my_centre() references center.centres(id) on delete cascade,
  session_id  uuid not null references center.sessions(id) on delete cascade,
  student_id  uuid not null references center.students(id) on delete cascade,
  status      text not null default 'حاضر' check (status in ('حاضر','غائب','متأخر','بعذر')),
  marked_at   timestamptz not null default now(),
  unique (session_id, student_id)
);

-- ---------------------------------------------------------------------
-- 5) الامتحانات واللجان والمراقبة
-- ---------------------------------------------------------------------
create table if not exists center.exams (
  id          uuid primary key default gen_random_uuid(),
  centre_id   uuid not null default center.my_centre() references center.centres(id) on delete cascade,
  title       text not null,
  exam_date   date not null,
  start_time  time,
  end_time    time,
  group_ids   uuid[] not null default '{}',
  notes       text,
  created_at  timestamptz not null default now()
);

create table if not exists center.committees (
  id                uuid primary key default gen_random_uuid(),
  centre_id         uuid not null default center.my_centre() references center.centres(id) on delete cascade,
  exam_id           uuid not null references center.exams(id) on delete cascade,
  room_id           uuid references center.rooms(id) on delete set null,
  name              text,
  capacity          integer,
  chief_teacher_id  uuid references center.teachers(id) on delete set null,
  created_at        timestamptz not null default now()
);

create table if not exists center.committee_students (
  id            uuid primary key default gen_random_uuid(),
  centre_id     uuid not null default center.my_centre() references center.centres(id) on delete cascade,
  committee_id  uuid not null references center.committees(id) on delete cascade,
  student_id    uuid not null references center.students(id) on delete cascade,
  unique (committee_id, student_id)
);

create table if not exists center.invigilators (
  id            uuid primary key default gen_random_uuid(),
  centre_id     uuid not null default center.my_centre() references center.centres(id) on delete cascade,
  committee_id  uuid not null references center.committees(id) on delete cascade,
  teacher_id    uuid not null references center.teachers(id) on delete cascade,
  role          text not null default 'مراقب' check (role in ('رئيس لجنة','مراقب')),
  unique (committee_id, teacher_id)
);

-- ---------------------------------------------------------------------
-- 6) RLS
-- ---------------------------------------------------------------------
alter table center.centres           enable row level security;
alter table center.profiles          enable row level security;
alter table center.rooms             enable row level security;
alter table center.teachers          enable row level security;
alter table center.groups            enable row level security;
alter table center.students          enable row level security;
alter table center.enrollments       enable row level security;
alter table center.sessions          enable row level security;
alter table center.attendance        enable row level security;
alter table center.exams             enable row level security;
alter table center.committees        enable row level security;
alter table center.committee_students enable row level security;
alter table center.invigilators      enable row level security;

-- السنتر: أعضاؤه بس
drop policy if exists centres_read on center.centres;
create policy centres_read on center.centres for select using (id = center.my_centre());
drop policy if exists centres_update on center.centres;
create policy centres_update on center.centres for update using (id = center.my_centre() and center.is_owner());

-- البروفايل: نفسه أو زملاؤه في نفس السنتر
drop policy if exists profiles_read on center.profiles;
create policy profiles_read on center.profiles for select using (id = auth.uid() or centre_id = center.my_centre());
drop policy if exists profiles_update_self on center.profiles;
create policy profiles_update_self on center.profiles for update using (id = auth.uid()) with check (id = auth.uid());

-- باقي الجداول: قراءة لكل أعضاء السنتر، كتابة للسكرتارية وصاحب السنتر
do $$
declare t text;
begin
  foreach t in array array['rooms','teachers','groups','students','enrollments','sessions','attendance','exams','committees','committee_students','invigilators']
  loop
    execute format('drop policy if exists %I_read on center.%I', t, t);
    execute format('create policy %I_read on center.%I for select using (centre_id = center.my_centre())', t, t);
    execute format('drop policy if exists %I_staff_write on center.%I', t, t);
    execute format('create policy %I_staff_write on center.%I for all using (centre_id = center.my_centre() and center.is_staff()) with check (centre_id = center.my_centre() and center.is_staff())', t, t);
  end loop;
end $$;

-- المدرسين يقدرون يسجّلوا حضور مجموعاتهم بس
drop policy if exists attendance_teacher_write on center.attendance;
create policy attendance_teacher_write on center.attendance for insert
  with check (
    centre_id = center.my_centre()
    and exists (
      select 1 from center.sessions s
      join center.groups g on g.id = s.group_id
      join center.profiles p on p.id = auth.uid()
      where s.id = session_id and p.teacher_id = g.teacher_id
    )
  );

-- ---------------------------------------------------------------------
-- 7) Views
-- ---------------------------------------------------------------------
drop view if exists center.group_stats;
create view center.group_stats with (security_invoker = true) as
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
  (select count(*) from center.enrollments e where e.group_id = g.id and e.status = 'مسجل')  as enrolled,
  (select count(*) from center.enrollments e where e.group_id = g.id and e.status = 'انتظار') as waiting
from center.groups g
left join center.rooms r on r.id = g.room_id
left join center.teachers t on t.id = g.teacher_id;

drop view if exists center.room_stats;
create view center.room_stats with (security_invoker = true) as
select
  r.id as room_id,
  r.centre_id,
  r.name,
  r.capacity,
  r.floor,
  (select count(*) from center.groups g where g.room_id = r.id and g.active) as groups_using,
  coalesce((select sum((select count(*) from center.enrollments e where e.group_id = g.id and e.status = 'مسجل'))
            from center.groups g where g.room_id = r.id and g.active), 0) as seats_booked,
  coalesce((select max((select count(*) from center.enrollments e where e.group_id = g.id and e.status = 'مسجل'))
            from center.groups g where g.room_id = r.id and g.active), 0) as peak_group
from center.rooms r;

-- ---------------------------------------------------------------------
-- 8) دوال مساعدة
-- ---------------------------------------------------------------------

-- إنشاء سنتر جديد لصاحب حساب جديد (بعد التسجيل)
create or replace function center.create_centre(p_name text, p_full_name text)
returns uuid language plpgsql security definer set search_path = public as $$
declare cid uuid;
begin
  if auth.uid() is null then raise exception 'لازم تسجيل دخول'; end if;
  if exists (select 1 from center.profiles where id = auth.uid() and centre_id is not null) then
    raise exception 'الحساب ده مربوط بسنتر بالفعل';
  end if;
  insert into center.centres(name) values (p_name) returning id into cid;
  insert into center.profiles(id, centre_id, full_name, role)
  values (auth.uid(), cid, p_full_name, 'owner')
  on conflict (id) do update set centre_id = cid, full_name = p_full_name, role = 'owner';
  return cid;
end $$;

-- فتح (أو إنشاء) حصة النهاردة لمجموعة
create or replace function center.ensure_session(p_group_id uuid, p_date date)
returns uuid language plpgsql security definer set search_path = public as $$
declare g center.groups; sid uuid;
begin
  select * into g from center.groups where id = p_group_id and centre_id = center.my_centre();
  if g.id is null then raise exception 'المجموعة غير موجودة'; end if;
  select id into sid from center.sessions
    where group_id = p_group_id and session_date = p_date and start_time is not distinct from g.start_time;
  if sid is null then
    insert into center.sessions(centre_id, group_id, session_date, start_time, end_time, room_id)
    values (g.centre_id, g.id, p_date, g.start_time, g.end_time, g.room_id)
    returning id into sid;
  end if;
  return sid;
end $$;

grant execute on function center.create_centre(text, text) to authenticated;
grant execute on function center.ensure_session(uuid, date) to authenticated;
