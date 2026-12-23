-- Fondasi database Kelas Qur'an Online
-- Jalankan di Supabase SQL Editor pada proyek baru.
-- Role tidak dapat dipilih sendiri oleh pengguna saat mendaftar.

create extension if not exists pgcrypto;

create table if not exists public.profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null default '',
  role text not null default 'santri'
    check (role in ('super_admin', 'admin', 'ustadz', 'santri', 'wali')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (user_id, full_name, role)
  values (
    new.id,
    coalesce(new.raw_user_meta_data ->> 'full_name', ''),
    'santri'
  )
  on conflict (user_id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure public.handle_new_user();

create or replace function public.is_staff()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.profiles
    where user_id = (select auth.uid())
      and role in ('super_admin', 'admin', 'ustadz')
  );
$$;

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.profiles
    where user_id = (select auth.uid())
      and role in ('super_admin', 'admin')
  );
$$;

create table if not exists public.participants (
  id uuid primary key default gen_random_uuid(),
  user_id uuid unique references public.profiles(user_id) on delete set null,
  full_name text not null,
  current_surah_no integer check (current_surah_no between 78 and 114),
  notes text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.weeks (
  id uuid primary key default gen_random_uuid(),
  label text not null,
  starts_on date not null,
  ends_on date not null,
  created_by uuid references public.profiles(user_id) on delete set null,
  created_at timestamptz not null default now(),
  constraint weeks_valid_range check (ends_on >= starts_on),
  constraint weeks_unique_label unique (label)
);

create table if not exists public.submissions (
  id uuid primary key default gen_random_uuid(),
  participant_id uuid not null references public.participants(id) on delete cascade,
  week_id uuid not null references public.weeks(id) on delete cascade,
  surah text not null default '',
  recording_path text,
  recording_url text,
  status text not null default 'Menunggu'
    check (status in ('Menunggu', 'Lulus', 'Perlu Revisi')),
  teacher_notes text not null default '',
  reviewed_by uuid references public.profiles(user_id) on delete set null,
  reviewed_at timestamptz,
  submitted_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint submissions_participant_week_unique unique (participant_id, week_id)
);

create index if not exists participants_user_id_idx on public.participants(user_id);
create index if not exists submissions_week_id_idx on public.submissions(week_id);
create index if not exists submissions_participant_id_idx on public.submissions(participant_id);

alter table public.profiles enable row level security;
alter table public.participants enable row level security;
alter table public.weeks enable row level security;
alter table public.submissions enable row level security;

-- Profil: pengguna hanya dapat membaca profil sendiri; staf dapat membaca semua.
drop policy if exists "profiles_read_self_or_staff" on public.profiles;
create policy "profiles_read_self_or_staff" on public.profiles
  for select to authenticated
  using (user_id = (select auth.uid()) or (select public.is_staff()));

-- Perubahan profil/role dilakukan administrator melalui jalur tepercaya,
-- bukan oleh pengguna dari browser.

drop policy if exists "participants_read_authorized" on public.participants;
create policy "participants_read_authorized" on public.participants
  for select to authenticated
  using (
    (select public.is_staff())
    or user_id = (select auth.uid())
    or exists (
      select 1 from public.profiles guardian
      where guardian.user_id = (select auth.uid())
        and guardian.role = 'wali'
        and false
    )
  );

drop policy if exists "participants_manage_admin" on public.participants;
create policy "participants_manage_admin" on public.participants
  for all to authenticated
  using ((select public.is_admin()))
  with check ((select public.is_admin()));

drop policy if exists "weeks_read_authenticated" on public.weeks;
create policy "weeks_read_authenticated" on public.weeks
  for select to authenticated
  using (true);

drop policy if exists "weeks_manage_admin" on public.weeks;
create policy "weeks_manage_admin" on public.weeks
  for all to authenticated
  using ((select public.is_admin()))
  with check ((select public.is_admin()));

drop policy if exists "submissions_read_authorized" on public.submissions;
create policy "submissions_read_authorized" on public.submissions
  for select to authenticated
  using (
    (select public.is_staff())
    or exists (
      select 1 from public.participants p
      where p.id = participant_id and p.user_id = (select auth.uid())
    )
  );

drop policy if exists "submissions_insert_owner_or_staff" on public.submissions;
create policy "submissions_insert_owner_or_staff" on public.submissions
  for insert to authenticated
  with check (
    (select public.is_staff())
    or exists (
      select 1 from public.participants p
      where p.id = participant_id and p.user_id = (select auth.uid())
    )
  );

drop policy if exists "submissions_update_staff_only" on public.submissions;
create policy "submissions_update_staff_only" on public.submissions
  for update to authenticated
  using ((select public.is_staff()))
  with check ((select public.is_staff()));

-- Bucket rekaman privat. Buat bucket bernama 'setoran-audio' di Storage.
-- Format nama objek: <auth.uid()>/<nama-file>.
drop policy if exists "recordings_upload_own_folder" on storage.objects;
create policy "recordings_upload_own_folder" on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'setoran-audio'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

drop policy if exists "recordings_read_owner_or_staff" on storage.objects;
create policy "recordings_read_owner_or_staff" on storage.objects
  for select to authenticated
  using (
    bucket_id = 'setoran-audio'
    and (
      (storage.foldername(name))[1] = (select auth.uid())::text
      or (select public.is_staff())
    )
  );

drop policy if exists "recordings_delete_owner_or_staff" on storage.objects;
create policy "recordings_delete_owner_or_staff" on storage.objects
  for delete to authenticated
  using (
    bucket_id = 'setoran-audio'
    and (
      (storage.foldername(name))[1] = (select auth.uid())::text
      or (select public.is_admin())
    )
  );

-- PENTING: relasi wali-anak belum diaktifkan pada skema awal.
-- Tambahkan tabel guardian_student_links dan kebijakan RLS sebelum
-- memberikan akses wali ke data santri.
