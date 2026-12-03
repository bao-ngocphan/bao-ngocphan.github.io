-- delulouie's tree : paste this whole file into Supabase > SQL Editor > Run
create table if not exists public.wishes (
  id         bigint generated always as identity primary key,
  name       text not null default 'Anonymous' check (char_length(name) between 1 and 30),
  message    text not null check (char_length(message) between 1 and 500),
  ornament   text not null check (ornament ~ '^[a-z]{2,20}$'),
  created_at timestamptz not null default now()
);

-- Nobody can read or write the table directly; only the two functions below.
alter table public.wishes enable row level security;
revoke all on public.wishes from anon, authenticated;

-- Messages stay hidden ON THE SERVER until 00:00, 25 Dec 2026 (Vietnam time).
create or replace function public.list_wishes()
returns table (id bigint, name text, ornament text, message text, created_at timestamptz)
language sql security definer set search_path = public as $$
  select w.id, w.name, w.ornament,
         case when now() >= timestamptz '2026-12-25 00:00:00+07' then w.message end,
         w.created_at
  from public.wishes w
  order by w.id;
$$;

create or replace function public.add_wish(p_name text, p_message text, p_ornament text)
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
  insert into public.wishes (name, message, ornament)
  values (coalesce(nullif(btrim(p_name), ''), 'Anonymous'), btrim(p_message), p_ornament);
end;
$$;

grant execute on function public.list_wishes() to anon;
grant execute on function public.add_wish(text, text, text) to anon;
