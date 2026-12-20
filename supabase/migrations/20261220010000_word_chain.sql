create table hangout.chains(
  code text primary key references hangout.rooms(code) on delete cascade,
  turns jsonb not null default '[]'::jsonb,
  revision integer not null default 0
);
alter table hangout.chains enable row level security;
revoke all on hangout.chains from public, anon, authenticated;

-- The room function authenticates the guest and locks the room for this transaction.
create function public.hangout_play(payload jsonb) returns jsonb
language plpgsql security definer set search_path='' as $$
declare
  action_name text := payload->>'action';
  state jsonb;
  room_code text;
  turn_list jsonb;
  ver integer;
  who text;
  word text;
  prior text;
begin
  if action_name in ('word','restart_chain') then
    state := public.hangout_room(payload || '{"action":"sync"}'::jsonb);
  else
    state := public.hangout_room(payload);
  end if;
  if state ? 'error' or action_name='leave' then return state; end if;
  room_code := state->>'code';
  select turns,revision into turn_list,ver from hangout.chains where code=room_code;
  if not found then turn_list := '[]'::jsonb; ver := 0; end if;

  if action_name in ('word','restart_chain') then
    select nickname into strict who from hangout.guests
      where code=room_code and token=(state->>'token')::uuid;
    if (payload->>'revision') is distinct from ver::text then
      return jsonb_build_object('error','The chain changed. Try again.');
    end if;
    if action_name='restart_chain' then
      if jsonb_array_length(turn_list) < 10 and exists (
        select 1 from hangout.guests where code=room_code
          and nickname is distinct from turn_list->-1->>'name'
      ) then return jsonb_build_object('error','Finish this chain first.'); end if;
      turn_list := '[]'::jsonb;
    else
      word := lower(btrim(payload->>'word'));
      prior := turn_list->-1->>'word';
      if jsonb_array_length(turn_list)>=10 then
        return jsonb_build_object('error','Start a new chain.');
      elsif word is null or word !~ '^[a-z]{2,24}$' then
        return jsonb_build_object('error','Use 2 to 24 English letters.');
      elsif lower(turn_list->-1->>'name')=lower(who) then
        return jsonb_build_object('error','Let a friend play next.');
      elsif prior is not null and left(word,1)<>right(prior,1) then
        return jsonb_build_object('error','Start with '||upper(right(prior,1)));
      elsif turn_list @> jsonb_build_array(jsonb_build_object('word',word)) then
        return jsonb_build_object('error','That word was already played.');
      end if;
      turn_list := turn_list || jsonb_build_array(jsonb_build_object('word',word,'name',who));
    end if;
    ver := ver+1;
    insert into hangout.chains(code,turns,revision) values(room_code,turn_list,ver)
      on conflict(code) do update set turns=excluded.turns,revision=excluded.revision;
  end if;
  return state || jsonb_build_object('chain',turn_list,'revision',ver);
end $$;
revoke all on function public.hangout_play(jsonb) from public;
grant execute on function public.hangout_play(jsonb) to anon, authenticated;
notify pgrst,'reload schema';
