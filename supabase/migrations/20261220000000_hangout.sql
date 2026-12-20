-- Fresh Supabase projects only. No live records or project configuration.
begin;
create schema hangout;
revoke all on schema hangout from public, anon, authenticated;
create table hangout.rooms(code text primary key, title text not null, board text[] default array_fill(''::text,array[9]), turn text default 'X', result text default '', round_no integer default 0);
create table hangout.guests(code text references hangout.rooms, token uuid primary key default gen_random_uuid(), nickname text not null, seen timestamptz default now(), seat text, vote integer, unique(code,seat));
create unique index guest_name on hangout.guests(code,lower(nickname));
create table hangout.messages(id bigint generated always as identity primary key, code text references hangout.rooms, name text not null, body text not null, sent timestamptz default now());
create index room_history on hangout.messages(code,id desc);
alter table hangout.rooms enable row level security;
alter table hangout.guests enable row level security;
alter table hangout.messages enable row level security;
revoke all on all tables in schema hangout from public,anon,authenticated;
CREATE OR REPLACE FUNCTION public.hangout_room(payload jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
 a text := payload->>'action'; c text:=upper(payload->>'code'); n text:=btrim(payload->>'name'); msg text:=btrim(payload->>'body');
 r hangout.rooms%rowtype; g hangout.guests%rowtype; i int; player_count int; total int; seats text[]; line int[];
 questions jsonb:='[["Midnight chai","Sunrise coffee"],["Beach day","Mountain trek"],["Road trip","Movie marathon"],["Time travel","Teleportation"],["Never lose a game","Never forget a song"],["Play in the rain","Stay in with snacks"]]';
begin
 if a in ('create','join') and coalesce(length(n),0) not between 1 and 32 then return jsonb_build_object('error','Enter a name'); end if;
 if a='create' then
  if coalesce(length(btrim(payload->>'title')),0) not between 1 and 40 then return jsonb_build_object('error','Enter a room title'); end if;
  c:=upper(left(replace(gen_random_uuid()::text,'-',''),10));
  insert into hangout.rooms(code,title) values(c,btrim(payload->>'title'));
 end if;
 select * into r from hangout.rooms where code=c for update;
 if not found then return jsonb_build_object('error','Room not found'); end if;
 if exists(select 1 from hangout.guests where code=c and seen<now()-interval '60 seconds' and seat is not null) then
  r.board:=array_fill(''::text,array[9]); r.turn:='X'; r.result:='';
  update hangout.rooms set board=r.board,turn=r.turn,result=r.result where code=c;
 end if;
 delete from hangout.guests where code=c and seen<now()-interval '60 seconds';
 select count(*) into player_count from hangout.guests where code=c;
 if a in ('create','join') then
  if player_count>=16 then return jsonb_build_object('error','Room full'); end if;
  if exists(select 1 from hangout.guests where code=c and lower(nickname)=lower(n)) then return jsonb_build_object('error','Name in use. Choose another or wait one minute.'); end if;
  insert into hangout.guests(code,nickname) values(c,n) returning * into g;
 else
  select * into g from hangout.guests where code=c and token::text=payload->>'token';
  if not found then return jsonb_build_object('expired',true,'error','Session expired. Please rejoin.'); end if;
  if g.seen<now()-interval '12 seconds' then update hangout.guests set seen=now() where token=g.token; end if;
 end if;
 if a='leave' or a='stand' then
  if g.seat is not null then r.board:=array_fill(''::text,array[9]); r.turn:='X'; r.result:=''; end if;
  if a='leave' then delete from hangout.guests where token=g.token;
  else update hangout.guests set seat=null where token=g.token; end if;
 elsif a='say' then
  if coalesce(length(msg),0) not between 1 and 500 then return jsonb_build_object('error','Check message length'); end if;
  insert into hangout.messages(code,name,body) values(c,g.nickname,msg);
 elsif a='sit' then
  select s into g.seat from unnest(array['X','O']) s where not exists(select 1 from hangout.guests where code=c and seat=s) order by s desc limit 1;
  if g.seat is null or exists(select 1 from hangout.guests where token=g.token and seat is not null) then return jsonb_build_object('error','No seat available'); end if;
  update hangout.guests set seat=g.seat where token=g.token;
 elsif a='move' then
  i:=(payload->>'index')::int+1;
  if g.seat is distinct from r.turn or r.result<>'' or (select count(seat) from hangout.guests where code=c)<>2 or i is null or i not between 1 and 9 or r.board[i]<>'' then return jsonb_build_object('error','Wait for your turn or pick an empty square'); end if;
  r.board[i]:=r.turn;
  foreach line slice 1 in array array[[1,2,3],[4,5,6],[7,8,9],[1,4,7],[2,5,8],[3,6,9],[1,5,9],[3,5,7]] loop
   if r.board[line[1]]=r.turn and r.board[line[2]]=r.turn and r.board[line[3]]=r.turn then r.result:=r.turn; end if;
  end loop;
  if r.result='' then if ''=any(r.board) then r.turn:=case when r.turn='X' then 'O' else 'X' end; else r.result:='draw'; end if; end if;
 elsif a='again' then
  if g.seat is null or r.result='' then return jsonb_build_object('error','Finish this round first'); end if;
  update hangout.guests set seat=null where token=g.token;
  update hangout.guests set seat=g.seat where code=c and seat is not null;
  update hangout.guests set seat=case when g.seat='X' then 'O' else 'X' end where token=g.token;
  r.board:=array_fill(''::text,array[9]); r.turn:='X'; r.result:='';
 elsif a in ('vote','next') then
  if (payload->>'round')::int is distinct from r.round_no then return jsonb_build_object('error','Question changed'); end if;
  if a='vote' then
   i:=(payload->>'index')::int;
   if i is null or i not in (0,1) then return jsonb_build_object('error','Invalid vote'); end if;
   update hangout.guests set vote=i where token=g.token; g.vote:=i;
  else
   select count(vote) into total from hangout.guests where code=c;
   if g.vote is null or total<least(2,player_count) then return jsonb_build_object('error','Wait for another vote'); end if;
   r.round_no:=r.round_no+1; update hangout.guests set vote=null where code=c; g.vote:=null;
  end if;
 elsif a not in ('create','join','sync') or a is null then return jsonb_build_object('error','Unknown action'); end if;
 update hangout.rooms set board=r.board,turn=r.turn,result=r.result,round_no=r.round_no where code=c and (board,turn,result,round_no) is distinct from (r.board,r.turn,r.result,r.round_no);
 if a='leave' then return '{}'::jsonb; end if;
 return jsonb_build_object('code',c,'title',r.title,'token',g.token,'board',r.board,'turn',r.turn,'result',r.result,'round',r.round_no,'choices',questions->(r.round_no%6),'vote',g.vote,
 'counts',jsonb_build_array(count(*) filter(where vote=0),count(*) filter(where vote=1)),
 'people',jsonb_agg(nickname order by nickname),'seats',jsonb_build_array(max(nickname) filter(where seat='X'),max(nickname) filter(where seat='O')),
 'messages',coalesce((select jsonb_agg(m order by m.id desc) from (select id,name,body from hangout.messages where code=c order by id desc limit 60) m),'[]'::jsonb)) from hangout.guests where code=c;
end $function$;
revoke all on function public.hangout_room(jsonb) from public;
grant execute on function public.hangout_room(jsonb) to anon, authenticated;
notify pgrst,'reload schema';
commit;
