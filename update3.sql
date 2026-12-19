-- কল নোটিফিকেশনের জন্য (Supabase > SQL Editor-এ একবার চালান)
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
