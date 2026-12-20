begin;
set local role anon;
do $$
declare a jsonb; b jsonb; t jsonb; w text; i int:=0;
begin
 a:=public.hangout_play('{"action":"create","title":"Test","name":"Ada"}');
 b:=public.hangout_play(jsonb_build_object('action','join','code',a->>'code','name','Ben'));
 foreach w in array array['ant','tree','egg','goat','tap','pear','rat','tea','ape','eel'] loop
   t:=public.hangout_play((case when i%2=0 then a else b end)||jsonb_build_object('action','word','word',w,'revision',i));
   if jsonb_array_length(t->'chain') is distinct from i+1 then raise exception 'chain failed at %: %',i,t->>'error'; end if;
   if i=0 then
     if not(public.hangout_play(a||'{"action":"word","word":"top","revision":1}')?'error') then raise exception 'turn'; end if;
     if not(public.hangout_play(b||'{"action":"word","word":"tap","revision":0}')?'error') then raise exception 'stale'; end if;
     if not(public.hangout_play(b||'{"action":"word","word":"egg","revision":1}')?'error') then raise exception 'letter'; end if;
     if not(public.hangout_play(b||'{"action":"word","word":"tap","revision":1,"token":null}')?'error') then raise exception 'token'; end if;
   end if;
   i:=i+1;
 end loop;
 t:=public.hangout_play(a||'{"action":"restart_chain","revision":10}');
 if t->'chain' is distinct from '[]'::jsonb then raise exception 'reset'; end if;
end $$;
select 'passed' as test;
rollback;
