-- Сила Притяжения — целевая PostgreSQL-схема платформы (этап backend).
-- Текущее MVP хранит данные локально; эта схема — контракт для серверной миграции.

create extension if not exists pgcrypto;
create extension if not exists btree_gist; -- для exclusion-constraints по времени

create type user_role as enum ('director','admin','teacher','parent');
create type lesson_status as enum ('scheduled','done','cancelled');
create type attendance_status as enum ('planned','present','absent','excused','late');
create type application_stage as enum ('new','contacted','trial','trial_done','waiting','enrolled','refused','archive');
create type invoice_status as enum ('unpaid','paid');

create table users (
  id uuid primary key default gen_random_uuid(),
  email text unique,
  phone text unique,
  password_hash text,
  role user_role not null,
  name text not null,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);
create table teachers (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references users(id) on delete set null,
  name text not null,
  specialization text,
  phone text,
  photo_url text,
  bio text,
  is_active boolean not null default true
);
create table parents (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references users(id) on delete set null,
  name text not null,
  phone text not null,
  email text
);
create table children (
  id uuid primary key default gen_random_uuid(),
  parent_id uuid not null references parents(id) on delete cascade,
  name text not null,
  birth_date date,
  age_text text,
  photo_url text,
  parent_notes text,
  is_archived boolean not null default false,
  created_at timestamptz not null default now()
);
create table programs (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  description text,
  goal text,
  age_label text,
  duration_label text,
  lessons_count text,
  price_label text,
  photo_url text,
  teacher_id uuid references teachers(id) on delete set null,
  capacity int,
  enrollment_status text not null default 'setup',
  is_active boolean not null default true
);
create table rooms (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  capacity int,
  equipment text,
  is_available boolean not null default true
);
create table groups (
  id uuid primary key default gen_random_uuid(),
  program_id uuid not null references programs(id) on delete restrict,
  teacher_id uuid references teachers(id) on delete set null,
  room_id uuid references rooms(id) on delete set null,
  name text not null,
  age_label text,
  capacity int,
  price_label text,
  enrollment_status text not null default 'open'
);
create table enrollments (
  child_id uuid not null references children(id) on delete cascade,
  group_id uuid not null references groups(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (child_id, group_id)
);
create table lessons (
  id uuid primary key default gen_random_uuid(),
  group_id uuid not null references groups(id) on delete cascade,
  teacher_id uuid references teachers(id) on delete set null,
  room_id uuid references rooms(id) on delete set null,
  lesson_date date not null,
  starts_at time not null,
  ends_at time,
  topic text,
  status lesson_status not null default 'scheduled',
  created_at timestamptz not null default now()
);
-- Защита от дублей: один кабинет/педагог не может вести два занятия одновременно.
alter table lessons add constraint lessons_no_room_overlap
  exclude using gist (room_id with =, tstzrange(lesson_date + starts_at, lesson_date + coalesce(ends_at, starts_at + interval '1 hour')) with &&)
  where (room_id is not null and status <> 'cancelled');
alter table lessons add constraint lessons_no_teacher_overlap
  exclude using gist (teacher_id with =, tstzrange(lesson_date + starts_at, lesson_date + coalesce(ends_at, starts_at + interval '1 hour')) with &&)
  where (teacher_id is not null and status <> 'cancelled');

create table attendance (
  lesson_id uuid not null references lessons(id) on delete cascade,
  child_id uuid not null references children(id) on delete cascade,
  status attendance_status not null default 'planned',
  comment text,
  updated_at timestamptz not null default now(),
  primary key (lesson_id, child_id)
);
create table applications (
  id uuid primary key default gen_random_uuid(),
  stage application_stage not null default 'new',
  parent_name text,
  child_name text,
  age_text text,
  phone text not null,
  program_id uuid references programs(id) on delete set null,
  requested_group_id uuid references groups(id) on delete set null,
  child_id uuid references children(id) on delete set null,
  parent_id uuid references parents(id) on delete set null,
  responsible_user_id uuid references users(id) on delete set null,
  comment text,
  delivered jsonb not null default '[]',
  created_at timestamptz not null default now()
);
create table application_history (
  id uuid primary key default gen_random_uuid(),
  application_id uuid not null references applications(id) on delete cascade,
  user_id uuid references users(id) on delete set null,
  action text not null,
  created_at timestamptz not null default now()
);
create table invoices (
  id uuid primary key default gen_random_uuid(),
  child_id uuid not null references children(id) on delete cascade,
  program_id uuid references programs(id) on delete set null,
  group_id uuid references groups(id) on delete set null,
  title text not null,
  amount numeric(12,2) not null check (amount >= 0),
  status invoice_status not null default 'unpaid',
  due_date date,
  paid_at date,
  payment_method text,
  created_at timestamptz not null default now()
);
create table expenses (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  amount numeric(12,2) not null check (amount >= 0),
  category text,
  spent_on date,
  created_at timestamptz not null default now()
);
create table teacher_payments (
  id uuid primary key default gen_random_uuid(),
  teacher_id uuid not null references teachers(id) on delete cascade,
  amount numeric(12,2) not null check (amount >= 0),
  period_label text,
  scheme text not null default 'manual', -- fixed | per_lesson | percent | manual
  note text,
  created_at timestamptz not null default now()
);
create table documents (
  id uuid primary key default gen_random_uuid(),
  child_id uuid references children(id) on delete cascade,
  title text not null,
  url text not null,
  kind text,
  created_at timestamptz not null default now()
);
create table notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references users(id) on delete cascade,
  to_role user_role not null,
  title text not null,
  body text,
  child_id uuid references children(id) on delete set null,
  created_at timestamptz not null default now()
);
create table notification_reads (
  notification_id uuid not null references notifications(id) on delete cascade,
  user_id uuid not null references users(id) on delete cascade,
  read_at timestamptz not null default now(),
  primary key (notification_id, user_id)
);
create table messages (
  id uuid primary key default gen_random_uuid(),
  from_user_id uuid references users(id) on delete set null,
  to_user_id uuid references users(id) on delete set null,
  to_role user_role,
  child_id uuid references children(id) on delete set null,
  body text not null,
  created_at timestamptz not null default now()
);
create table news (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  body text,
  kind text not null default 'news',
  published_on date,
  is_published boolean not null default true
);
create table audit_logs (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references users(id) on delete set null,
  entity text not null,
  entity_id text,
  action text not null,
  payload jsonb,
  created_at timestamptz not null default now()
);
create table push_subscriptions (
  endpoint text primary key,
  subscription jsonb not null,
  created_at timestamptz not null default now()
);

create index idx_children_parent on children(parent_id);
create index idx_enrollments_group on enrollments(group_id);
create index idx_lessons_date on lessons(lesson_date, starts_at);
create index idx_lessons_group_date on lessons(group_id, lesson_date);
create index idx_lessons_teacher_date on lessons(teacher_id, lesson_date);
create index idx_applications_stage_created on applications(stage, created_at desc);
create index idx_applications_phone on applications(phone);
create index idx_invoices_child_status on invoices(child_id, status);
create index idx_notifications_user_created on notifications(user_id, created_at desc);
create index idx_messages_created on messages(created_at desc);
