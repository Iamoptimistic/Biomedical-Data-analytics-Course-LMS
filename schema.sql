-- PRIMA Analytics LMS: run this entire file in Supabase SQL Editor.
-- Uses Supabase Auth for secure code + PIN sign-in. Do not expose service_role keys.
create extension if not exists pgcrypto with schema extensions;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null default 'Participant',
  access_code text unique,
  role text not null default 'participant' check (role in ('participant','admin')),
  created_at timestamptz not null default now()
);

create table if not exists public.course_weeks (
  week_number int primary key check (week_number between 1 and 15),
  title text not null,
  description text not null default '',
  video_url text,
  live_url text,
  material_url text,
  updated_at timestamptz not null default now()
);

create table if not exists public.attendance_codes (
  week_number int primary key references public.course_weeks(week_number) on delete cascade,
  code_hash text not null,
  updated_at timestamptz not null default now()
);

create table if not exists public.lesson_progress (
  id bigint generated always as identity primary key,
  participant_id uuid not null references public.profiles(id) on delete cascade,
  week_number int not null references public.course_weeks(week_number),
  completed boolean not null default false,
  completed_at timestamptz,
  unique(participant_id,week_number)
);

create table if not exists public.attendance (
  id bigint generated always as identity primary key,
  participant_id uuid not null references public.profiles(id) on delete cascade,
  week_number int not null references public.course_weeks(week_number),
  status text not null default 'present' check (status in ('present','absent','excused')),
  checked_in_at timestamptz not null default now(),
  unique(participant_id,week_number)
);

create table if not exists public.certificates (
  id uuid primary key default gen_random_uuid(),
  participant_id uuid not null unique references public.profiles(id) on delete cascade,
  certificate_number text unique not null default ('PRIMA-' || upper(substr(replace(gen_random_uuid()::text,'-',''),1,12))),
  status text not null default 'pending' check (status in ('pending','approved','rejected')),
  created_at timestamptz not null default now(),
  issued_at timestamptz,
  approved_by uuid references public.profiles(id)
);

-- Create profile rows automatically for accounts created in Supabase Auth.
create or replace function public.handle_new_user() returns trigger language plpgsql security definer set search_path=public as $$
begin
 insert into public.profiles(id,full_name) values(new.id,coalesce(new.raw_user_meta_data->>'full_name','Participant')) on conflict(id) do nothing;
 return new;
end; $$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users for each row execute procedure public.handle_new_user();

insert into public.course_weeks(week_number,title,description) values
(1,'Introduction to Biomedical Data Analytics','Course orientation, learning expectations, data analytics in biomedical research, and an overview of the 15-week programme.'),
(2,'Foundations of Biomedical Research Data','Types of biomedical data, variables, measurement scales, study designs, and data sources.'),
(3,'Data Collection and Data Management','Data collection tools, data dictionaries, coding, data entry, and good data management practices.'),
(4,'Data Cleaning and Preparation','Missing data, duplicates, outliers, validation, transformation, and preparing analysis-ready datasets.'),
(5,'Descriptive Statistics','Measures of central tendency, dispersion, distributions, tables, and summary statistics.'),
(6,'Introduction to Statistical Inference','Sampling, probability, confidence intervals, hypotheses, p-values, and statistical significance.'),
(7,'Comparative Statistical Tests','Choosing and interpreting appropriate parametric and non-parametric tests.'),
(8,'Correlation and Regression','Association, correlation, simple and multiple regression, assumptions, and interpretation.'),
(9,'Biomedical Data Visualisation','Principles of effective graphs, charts, plots, and communicating scientific findings.'),
(10,'Introduction to SPSS and Practical Analysis','Navigating SPSS, importing data, running analyses, and interpreting output.'),
(11,'Introduction to GraphPad Prism and Excel','Practical analysis and visualisation workflows using common biomedical research tools.'),
(12,'Research Reporting and Interpretation','Presenting results, interpreting findings, tables, figures, and avoiding common analytical errors.'),
(13,'Reproducible Research and Data Ethics','Research integrity, privacy, reproducibility, data protection, and responsible analysis.'),
(14,'Applied Biomedical Data Analysis Project','Plan and conduct an applied analysis using a biomedical dataset.'),
(15,'Project Presentation and Course Review','Present findings, receive feedback, review key concepts, and complete the programme.')
on conflict(week_number) do nothing;

create or replace function public.is_admin() returns boolean language sql stable security definer set search_path=public as $$
 select exists(select 1 from public.profiles where id=auth.uid() and role='admin'); $$;

-- Participant may complete only an unlocked week. Completion is self-attested after viewing lesson.
create or replace function public.complete_week(p_week_number int) returns void language plpgsql security definer set search_path=public as $$
declare prev_done boolean; prev_present boolean;
begin
 if auth.uid() is null then raise exception 'Please sign in.'; end if;
 if p_week_number not between 1 and 15 then raise exception 'Invalid course week.'; end if;
 if p_week_number>1 then
  select exists(select 1 from public.lesson_progress where participant_id=auth.uid() and week_number=p_week_number-1 and completed) into prev_done;
  select exists(select 1 from public.attendance where participant_id=auth.uid() and week_number=p_week_number-1 and status='present') into prev_present;
  if not(prev_done and prev_present) then raise exception 'Complete the previous lesson and attendance before proceeding.'; end if;
 end if;
 insert into public.lesson_progress(participant_id,week_number,completed,completed_at) values(auth.uid(),p_week_number,true,now())
 on conflict(participant_id,week_number) do update set completed=true,completed_at=coalesce(public.lesson_progress.completed_at,now());
end; $$;

create or replace function public.check_in_attendance(p_week_number int,p_attendance_code text) returns void language plpgsql security definer set search_path=public,extensions as $$
declare stored_hash text; prev_done boolean; prev_present boolean;
begin
 if auth.uid() is null then raise exception 'Please sign in.'; end if;
 if p_week_number not between 1 and 15 then raise exception 'Invalid course week.'; end if;
 if p_week_number>1 then
  select exists(select 1 from public.lesson_progress where participant_id=auth.uid() and week_number=p_week_number-1 and completed) into prev_done;
  select exists(select 1 from public.attendance where participant_id=auth.uid() and week_number=p_week_number-1 and status='present') into prev_present;
  if not(prev_done and prev_present) then raise exception 'Complete the previous lesson and attendance before proceeding.'; end if;
 end if;
 select code_hash into stored_hash from public.attendance_codes where week_number=p_week_number;
 if stored_hash is null or crypt(p_attendance_code,stored_hash)<>stored_hash then raise exception 'The attendance code is incorrect or has not been activated.'; end if;
 insert into public.attendance(participant_id,week_number,status) values(auth.uid(),p_week_number,'present') on conflict(participant_id,week_number) do update set status='present',checked_in_at=now();
end; $$;

create or replace function public.set_week_attendance_code(p_week_number int,p_attendance_code text) returns void language plpgsql security definer set search_path=public,extensions as $$
begin
 if not public.is_admin() then raise exception 'Administrator access required.'; end if;
 if p_week_number not between 1 and 15 or length(trim(p_attendance_code))<4 then raise exception 'Use a valid week and an attendance code of at least four characters.'; end if;
 insert into public.attendance_codes(week_number,code_hash,updated_at) values(p_week_number,crypt(trim(p_attendance_code),gen_salt('bf')),now()) on conflict(week_number) do update set code_hash=excluded.code_hash,updated_at=now();
end; $$;

create or replace function public.request_certificate() returns uuid language plpgsql security definer set search_path=public as $$
declare new_id uuid; completed_count int; attendance_count int;
begin
 if auth.uid() is null then raise exception 'Please sign in.'; end if;
 select count(*) into completed_count from public.lesson_progress where participant_id=auth.uid() and completed;
 select count(*) into attendance_count from public.attendance where participant_id=auth.uid() and status='present';
 if completed_count<15 or attendance_count<15 then raise exception 'All 15 lessons and all 15 attendance sessions must be completed first.'; end if;
 insert into public.certificates(participant_id,status) values(auth.uid(),'pending') on conflict(participant_id) do update set status=case when public.certificates.status='rejected' then 'pending' else public.certificates.status end returning id into new_id;
 return new_id;
end; $$;

create or replace function public.approve_certificate(p_certificate_id uuid) returns void language plpgsql security definer set search_path=public as $$
begin
 if not public.is_admin() then raise exception 'Administrator access required.'; end if;
 update public.certificates set status='approved',issued_at=now(),approved_by=auth.uid() where id=p_certificate_id and status='pending';
 if not found then raise exception 'Pending certificate request not found.'; end if;
end; $$;

alter table public.profiles enable row level security;
alter table public.course_weeks enable row level security;
alter table public.lesson_progress enable row level security;
alter table public.attendance enable row level security;
alter table public.attendance_codes enable row level security;
alter table public.certificates enable row level security;

-- Profiles: participants see their own profile; admins see all. No direct profile updates.
drop policy if exists "profile read own or admin" on public.profiles;
create policy "profile read own or admin" on public.profiles for select to authenticated using(id=auth.uid() or public.is_admin());
-- Course weeks are readable by authenticated users. Writes are admin-only.
drop policy if exists "weeks readable" on public.course_weeks;
create policy "weeks readable" on public.course_weeks for select to authenticated using(true);
drop policy if exists "weeks admin update" on public.course_weeks;
create policy "weeks admin update" on public.course_weeks for update to authenticated using(public.is_admin()) with check(public.is_admin());
-- Participant progress/attendance read own; admins read all. Writes occur through controlled RPCs.
drop policy if exists "progress read own or admin" on public.lesson_progress;
create policy "progress read own or admin" on public.lesson_progress for select to authenticated using(participant_id=auth.uid() or public.is_admin());
drop policy if exists "attendance read own or admin" on public.attendance;
create policy "attendance read own or admin" on public.attendance for select to authenticated using(participant_id=auth.uid() or public.is_admin());
-- Certificates: participant reads own; admin reads all. Writes via RPC.
drop policy if exists "certificates read own or admin" on public.certificates;
create policy "certificates read own or admin" on public.certificates for select to authenticated using(participant_id=auth.uid() or public.is_admin());

grant usage on schema public to authenticated;
grant select on public.profiles,public.course_weeks,public.lesson_progress,public.attendance,public.certificates to authenticated;
grant update on public.course_weeks to authenticated;
grant execute on function public.complete_week(int) to authenticated;
grant execute on function public.check_in_attendance(int,text) to authenticated;
grant execute on function public.set_week_attendance_code(int,text) to authenticated;
grant execute on function public.request_certificate() to authenticated;
grant execute on function public.approve_certificate(uuid) to authenticated;
grant execute on function public.is_admin() to authenticated;

-- Admin bootstrap instructions are in README.md. Create the admin auth user first,
-- then run: update public.profiles set role='admin',full_name='Dr. Mobolaji Abdulateef Ayoola' where id='YOUR_AUTH_USER_UUID';
