-- কথা: ব্যাকগ্রাউন্ড ছবি ও বন্ধুর অনুরোধ (একবার চালান)
alter table public.profiles add column if not exists cover text;
grant insert (cover), update (cover) on public.profiles to authenticated;

create table if not exists public.friend_requests (
  id uuid primary key default gen_random_uuid(),
  from_id uuid not null references auth.users on delete cascade,
  to_id uuid not null references auth.users on delete cascade,
  status text not null default 'pending' check (status in ('pending','accepted')),
  created_at timestamptz not null default now(),
  unique (from_id, to_id),
  check (from_id <> to_id)
);
alter table public.friend_requests enable row level security;

drop policy if exists "fr read" on public.friend_requests;
drop policy if exists "fr send" on public.friend_requests;
drop policy if exists "fr accept" on public.friend_requests;
drop policy if exists "fr delete" on public.friend_requests;
create policy "fr read" on public.friend_requests for select to authenticated using (auth.uid() in (from_id, to_id));
create policy "fr send" on public.friend_requests for insert to authenticated with check (from_id = auth.uid());
create policy "fr accept" on public.friend_requests for update to authenticated using (to_id = auth.uid()) with check (to_id = auth.uid());
create policy "fr delete" on public.friend_requests for delete to authenticated using (auth.uid() in (from_id, to_id));
grant select, delete on public.friend_requests to authenticated;
grant insert (from_id, to_id) on public.friend_requests to authenticated;
grant update (status) on public.friend_requests to authenticated;

-- ডেমো অ্যাকাউন্ট সাথে সাথে অনুরোধ গ্রহণ করবে
create or replace function public.fr_demo_accept() returns trigger language plpgsql security definer set search_path=public as $$
begin
  if exists (select 1 from public.profiles p where p.id = new.to_id and p.is_demo) then
    new.status := 'accepted';
  end if;
  return new;
end $$;
drop trigger if exists fr_demo_accept_trg on public.friend_requests;
create trigger fr_demo_accept_trg before insert on public.friend_requests for each row execute function public.fr_demo_accept();

do $$ begin
  alter publication supabase_realtime add table public.friend_requests;
exception when duplicate_object then null; end $$;


-- কল নোটিফিকেশন ও কল হিস্টোরির জন্য
create table if not exists push_subs(
  endpoint text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  p256dh text not null, auth text not null,
  created_at timestamptz default now());
alter table push_subs enable row level security;
drop policy if exists "own subs" on push_subs;
create policy "own subs" on push_subs for all using (user_id=auth.uid()) with check (user_id=auth.uid());

create table if not exists calls(
  id text primary key, chat_id text not null,
  caller uuid not null, callee uuid not null,
  kind text not null default 'video', offer jsonb,
  status text not null default 'ringing',
  created_at timestamptz default now());
alter table calls enable row level security;
drop policy if exists "calls read" on calls;
drop policy if exists "calls insert" on calls;
drop policy if exists "calls update" on calls;
create policy "calls read" on calls for select using (auth.uid() in (caller,callee));
create policy "calls insert" on calls for insert with check (caller=auth.uid());
create policy "calls update" on calls for update using (auth.uid() in (caller,callee));
do $$ begin alter publication supabase_realtime add table calls; exception when others then null; end $$;

create or replace function public.msg_touch() returns trigger language plpgsql security definer set search_path=public as $$
declare t text;
begin
  t := case new.kind
    when 'image' then 'ছবি'
    when 'voice' then 'ভয়েস মেসেজ'
    when 'call' then case when split_part(new.body,':',2)='ok' then (case when split_part(new.body,':',1)='video' then 'ভিডিও কল' else 'ভয়েস কল' end) else 'মিসড কল' end
    else new.body end;
  update public.chats set last_text=t, last_from=new.sender, last_at=new.created_at where id=new.chat_id;
  return new;
end $$;

notify pgrst, 'reload schema';
