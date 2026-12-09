-- Run this entire script in Supabase SQL Editor.
create extension if not exists pgcrypto;
create table if not exists public.profiles (
 id uuid primary key references auth.users(id) on delete cascade,
 username text unique not null check (char_length(username) between 3 and 24),
 display_name text not null default 'Автор Youintu',
 description text not null default '',
 avatar_url text,
 created_at timestamptz not null default now()
);
create table if not exists public.videos (
 id uuid primary key default gen_random_uuid(),
 user_id uuid not null references public.profiles(id) on delete cascade,
 title text not null check(char_length(title) between 1 and 120),
 description text not null default '',
 category text not null default 'Другое',
 video_url text not null,
 thumbnail_url text,
 status text not null default 'published' check(status in ('published','hidden','removed')),
 views bigint not null default 0 check(views >= 0),
 created_at timestamptz not null default now()
);
create table if not exists public.likes (
 id uuid primary key default gen_random_uuid(), video_id uuid not null references public.videos(id) on delete cascade,
 user_id uuid not null references public.profiles(id) on delete cascade, created_at timestamptz not null default now(), unique(video_id,user_id)
);
create table if not exists public.comments (
 id uuid primary key default gen_random_uuid(), video_id uuid not null references public.videos(id) on delete cascade,
 user_id uuid not null references public.profiles(id) on delete cascade, body text not null check(char_length(body) between 1 and 1000),
 is_hidden boolean not null default false, created_at timestamptz not null default now()
);
create table if not exists public.subscriptions (
 id uuid primary key default gen_random_uuid(), creator_id uuid not null references public.profiles(id) on delete cascade,
 subscriber_id uuid not null references public.profiles(id) on delete cascade, created_at timestamptz not null default now(),
 check(creator_id <> subscriber_id), unique(creator_id,subscriber_id)
);
create table if not exists public.reports (
 id uuid primary key default gen_random_uuid(), video_id uuid not null references public.videos(id) on delete cascade,
 reporter_id uuid not null references public.profiles(id) on delete cascade, reason text not null check(char_length(reason) between 5 and 500),
 status text not null default 'pending' check(status in ('pending','reviewed','dismissed')), created_at timestamptz not null default now(), unique(video_id,reporter_id)
);
create index if not exists videos_feed_idx on public.videos(status,created_at desc);
create index if not exists comments_video_idx on public.comments(video_id,created_at desc);
create index if not exists subscriptions_subscriber_idx on public.subscriptions(subscriber_id);

alter table public.profiles enable row level security;
alter table public.videos enable row level security;
alter table public.likes enable row level security;
alter table public.comments enable row level security;
alter table public.subscriptions enable row level security;
alter table public.reports enable row level security;
create policy "profiles public read" on public.profiles for select using(true);
create policy "users create own profile" on public.profiles for insert with check(auth.uid()=id);
create policy "users update own profile" on public.profiles for update using(auth.uid()=id) with check(auth.uid()=id);
create policy "published videos public read" on public.videos for select using(status='published' or auth.uid()=user_id);
create policy "users publish own videos" on public.videos for insert with check(auth.uid()=user_id);
create policy "owners update videos" on public.videos for update using(auth.uid()=user_id) with check(auth.uid()=user_id);
create policy "owners delete videos" on public.videos for delete using(auth.uid()=user_id);
create policy "likes public read" on public.likes for select using(true);
create policy "users add own likes" on public.likes for insert with check(auth.uid()=user_id);
create policy "users remove own likes" on public.likes for delete using(auth.uid()=user_id);
create policy "visible comments public read" on public.comments for select using(is_hidden=false or auth.uid()=user_id);
create policy "users add own comments" on public.comments for insert with check(auth.uid()=user_id);
create policy "users delete own comments" on public.comments for delete using(auth.uid()=user_id);
create policy "subscriptions public read" on public.subscriptions for select using(true);
create policy "users subscribe as self" on public.subscriptions for insert with check(auth.uid()=subscriber_id);
create policy "users unsubscribe as self" on public.subscriptions for delete using(auth.uid()=subscriber_id);
create policy "users submit own reports" on public.reports for insert with check(auth.uid()=reporter_id);

create or replace function public.increment_video_views(video_id uuid) returns void language sql security definer set search_path=public as $$
 update public.videos set views=views+1 where id=video_id and status='published';
$$;
grant execute on function public.increment_video_views(uuid) to anon, authenticated;

-- Automatically create a profile after email signup.
create or replace function public.handle_new_user() returns trigger language plpgsql security definer set search_path=public as $$
begin
 insert into public.profiles(id,username,display_name)
 values(new.id,
   coalesce(nullif(new.raw_user_meta_data->>'username',''), 'user_'||substr(new.id::text,1,8)),
   coalesce(nullif(new.raw_user_meta_data->>'display_name',''), 'Автор Youintu'))
 on conflict(id) do nothing;
 return new;
end; $$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users for each row execute procedure public.handle_new_user();

-- Public buckets. Enforce upload limits and MIME types in Storage settings too.
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values ('videos','videos',true,524288000,array['video/mp4','video/webm','video/quicktime']),
       ('thumbnails','thumbnails',true,5242880,array['image/jpeg','image/png','image/webp'])
on conflict(id) do update set public=excluded.public,file_size_limit=excluded.file_size_limit,allowed_mime_types=excluded.allowed_mime_types;
create policy "public read video objects" on storage.objects for select using(bucket_id in ('videos','thumbnails'));
create policy "users upload own media" on storage.objects for insert to authenticated with check(bucket_id in ('videos','thumbnails') and (storage.foldername(name))[1]=auth.uid()::text);
create policy "users delete own media" on storage.objects for delete to authenticated using(bucket_id in ('videos','thumbnails') and (storage.foldername(name))[1]=auth.uid()::text);
