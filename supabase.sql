-- delulouie's tree : paste this whole file into Supabase > SQL Editor > Run
-- (safe to run again on top of the old version: existing wishes are kept and become public)
create table if not exists public.wishes (
  id         bigint generated always as identity primary key,
  name       text not null default 'Anonymous' check (char_length(name) between 1 and 30),
  message    text not null check (char_length(message) between 1 and 500),
  ornament   text not null check (ornament ~ '^[a-z]{2,20}$'),
  is_public  boolean not null default true,
  created_at timestamptz not null default now()
);
alter table public.wishes add column if not exists is_public boolean not null default true;

-- Failed passcode tries (used to slow down guessing)
create table if not exists public.wish_attempts (
  id         bigint generated always as identity primary key,
  created_at timestamptz not null default now()
);

-- Nobody can read or write the tables directly; only the functions below.
alter table public.wishes enable row level security;
alter table public.wish_attempts enable row level security;
revoke all on public.wishes from anon, authenticated;
revoke all on public.wish_attempts from anon, authenticated;

drop function if exists public.list_wishes();
drop function if exists public.add_wish(text, text, text);

-- The passcode lives ONLY here, on the server. It is never sent to the browser.
-- Not callable from outside; only the functions below use it.
create or replace function public.verify_passcode(p text)
returns boolean
language plpgsql security definer set search_path = public as $$
begin
  if p is null or p = '' then return false; end if;
  -- more than 20 wrong tries in 10 minutes: refuse everything for a while
  if (select count(*) from public.wish_attempts where created_at > now() - interval '10 minutes') >= 20 then
    return false;
  end if;
  if p = '280808' then return true; end if;
  insert into public.wish_attempts default values;
  delete from public.wish_attempts where created_at < now() - interval '1 day';
  return false;
end;
$$;
revoke all on function public.verify_passcode(text) from public, anon, authenticated;

-- Public wishes stay hidden ON THE SERVER until 00:00, 25 Dec 2026 (Vietnam time).
-- Private wishes are NEVER sent unless the correct passcode is given.
create or replace function public.list_wishes(p_passcode text default null)
returns table (id bigint, name text, ornament text, message text, is_public boolean, created_at timestamptz)
language plpgsql security definer set search_path = public as $$
declare
  is_owner boolean := public.verify_passcode(p_passcode);
begin
  return query
  select w.id, w.name, w.ornament,
         case
           when w.is_public and now() >= timestamptz '2026-12-25 00:00:00+07' then w.message
           when not w.is_public and is_owner then w.message
         end,
         w.is_public, w.created_at
  from public.wishes w
  order by w.id;
end;
$$;

create or replace function public.check_passcode(p_passcode text)
returns boolean
language sql security definer set search_path = public as $$
  select public.verify_passcode(p_passcode);
$$;

create or replace function public.add_wish(p_name text, p_message text, p_ornament text, p_public boolean default true)
returns void
language plpgsql security definer set search_path = public as $$
begin
  if now() >= timestamptz '2027-01-02 00:00:00+07' then
    raise exception 'The tree is closed for this season';
  end if;
  -- simple anti-spam: at most 15 new wishes per minute for the whole tree
  if (select count(*) from public.wishes where created_at > now() - interval '1 minute') >= 15 then
    raise exception 'Too many wishes at once, please try again in a minute';
  end if;
  insert into public.wishes (name, message, ornament, is_public)
  values (coalesce(nullif(btrim(p_name), ''), 'Anonymous'), btrim(p_message), p_ornament, coalesce(p_public, true));
end;
$$;

grant execute on function public.list_wishes(text) to anon;
grant execute on function public.check_passcode(text) to anon;
grant execute on function public.add_wish(text, text, text, boolean) to anon;

-- ============================================================
-- XOÁ LỜI CHÚC TEST: chỉ chạy 1 LẦN rồi XOÁ đoạn này khỏi file.
-- (Nếu để lại mà chạy file này lần nữa thì sẽ xoá luôn lời chúc thật)
delete from public.wishes;
delete from public.wish_attempts;
alter table public.wishes alter column id restart with 1;
-- ============================================================
