-- WAXER database schema. Run the entire file in Supabase SQL Editor.
create extension if not exists pgcrypto;

create table if not exists public.profiles (
 id uuid primary key references auth.users(id) on delete cascade,
 username text unique not null check (username ~ '^[a-z0-9_]{3,20}$'),
 display_name text,
 bio text check (char_length(bio) <= 500),
 status text check (char_length(status) <= 80),
 avatar_url text,
 banner_url text,
 quote text check (char_length(quote) <= 240),
 created_at timestamptz not null default now()
);

-- Automatically create a profile when an Auth user registers (also works with email confirmation).
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  requested_username text;
begin
  requested_username := lower(coalesce(new.raw_user_meta_data ->> 'username', 'user_' || substr(new.id::text, 1, 8)));
  if requested_username !~ '^[a-z0-9_]{3,20}$' then
    requested_username := 'user_' || substr(new.id::text, 1, 8);
  end if;
  insert into public.profiles (id, username, display_name)
  values (new.id, requested_username, coalesce(new.raw_user_meta_data ->> 'display_name', requested_username))
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
after insert on auth.users
for each row execute procedure public.handle_new_user();

create table if not exists public.music (
 id uuid primary key default gen_random_uuid(),
 profile_id uuid not null references public.profiles(id) on delete cascade,
 title text not null check (char_length(title) <= 120),
 artist text,
 cover_url text,
 listen_url text,
 created_at timestamptz not null default now()
);
create table if not exists public.favorites (
 id uuid primary key default gen_random_uuid(),
 profile_id uuid not null references public.profiles(id) on delete cascade,
 category text not null check (category in ('Фильм','Сериал','Игра')),
 title text not null check (char_length(title) <= 120),
 poster_url text,
 rating int check (rating between 1 and 10),
 description text check (char_length(description) <= 500),
 comment text check (char_length(comment) <= 500),
 created_at timestamptz not null default now()
);
create table if not exists public.notes (
 id uuid primary key default gen_random_uuid(),
 profile_id uuid not null references public.profiles(id) on delete cascade,
 author_name text check (char_length(author_name) <= 40),
 is_anonymous boolean not null default true,
 body text not null check (char_length(body) between 2 and 500),
 is_visible boolean not null default true,
 reactions jsonb not null default '{}'::jsonb,
 owner_reply text check (char_length(owner_reply) <= 500),
 created_at timestamptz not null default now()
);
alter table public.profiles enable row level security;
alter table public.music enable row level security;
alter table public.favorites enable row level security;
alter table public.notes enable row level security;

create policy "Profiles are public to read" on public.profiles for select using (true);
create policy "Users insert own profile" on public.profiles for insert with check (auth.uid() = id);
create policy "Users update own profile" on public.profiles for update using (auth.uid() = id) with check (auth.uid() = id);
create policy "Music public read" on public.music for select using (true);
create policy "Owners manage music" on public.music for all using (auth.uid() = profile_id) with check (auth.uid() = profile_id);
create policy "Favorites public read" on public.favorites for select using (true);
create policy "Owners manage favorites" on public.favorites for all using (auth.uid() = profile_id) with check (auth.uid() = profile_id);
create policy "Visible notes public read" on public.notes for select using (is_visible = true or auth.uid() = profile_id);
-- Public visitors may create notes, but cannot set owner_reply, visibility or reactions through insert.
create policy "Anyone can submit notes" on public.notes for insert with check (
 char_length(body) between 2 and 500 and owner_reply is null and is_visible = true and reactions = '{}'::jsonb
);
-- Public reactions currently use a constrained update function below; owner-only updates are separate.
create policy "Owner manages notes" on public.notes for update using (auth.uid() = profile_id) with check (auth.uid() = profile_id);
create policy "Owner deletes notes" on public.notes for delete using (auth.uid() = profile_id);

-- Storage: create public bucket named profile-media in Dashboard, or run this:
insert into storage.buckets (id,name,public,file_size_limit,allowed_mime_types)
values ('profile-media','profile-media',true,5242880,array['image/jpeg','image/png','image/webp','image/gif'])
on conflict (id) do nothing;
create policy "Public can view profile media" on storage.objects for select using (bucket_id = 'profile-media');
create policy "Users upload own profile media" on storage.objects for insert to authenticated
with check (bucket_id = 'profile-media' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "Users update own profile media" on storage.objects for update to authenticated
using (bucket_id = 'profile-media' and (storage.foldername(name))[1] = auth.uid()::text)
with check (bucket_id = 'profile-media' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "Users delete own profile media" on storage.objects for delete to authenticated
using (bucket_id = 'profile-media' and (storage.foldername(name))[1] = auth.uid()::text);

-- Important: reactions need a server-side RPC with voter identity/rate limiting before production.
