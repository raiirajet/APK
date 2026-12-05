\set ON_ERROR_STOP on
begin;
insert into auth.users values
 ('00000000-0000-0000-0000-000000000011',now()),('00000000-0000-0000-0000-000000000012',now());
insert into conq_private.players(id,nickname,gold,diamonds,enabled) values
 ('00000000-0000-0000-0000-000000000011','Alpha',1000,50,true),
 ('00000000-0000-0000-0000-000000000012','Bravo',1000,50,true);
insert into conq_private.plots(id,owner,level,blocked) values
 ('8a0000000000011','00000000-0000-0000-0000-000000000011',3,false),
 ('8a0000000000012','00000000-0000-0000-0000-000000000012',1,false),
 ('8a0000000000013','00000000-0000-0000-0000-000000000012',1,false);
insert into conq_private.heroes(owner,kind,tier,level) values
 ('00000000-0000-0000-0000-000000000011','mage',3,10),
 ('00000000-0000-0000-0000-000000000012','guard',0,1);
-- First fixture rolled back its rows but identity sequences may have advanced.
select set_config('test.attacker_hero',(select id::text from conq_private.heroes where kind='mage'),true);
select set_config('test.defender_hero',(select id::text from conq_private.heroes where kind='guard'),true);
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000011',true);
do $$
declare a jsonb;b jsonb;unit bigint:=current_setting('test.attacker_hero')::bigint;
begin
 if has_function_privilege(current_user,'public.conq_remote_attack(text,text,bigint[],bigint,uuid)','EXECUTE') then raise exception 'instant bypass';end if;
 a:=public.conq_announce_attack('8a0000000000012',null,array[unit],0,'10000000-0000-0000-0000-000000000011','siege');
 b:=public.conq_announce_attack('8a0000000000012',null,array[unit],0,'10000000-0000-0000-0000-000000000011','siege');
 if a<>b or a->>'status'<>'pending' or (a->>'deadline')::timestamptz<>now()+interval '24 hours' then raise exception 'announce mismatch';end if;
 if (public.conq_me()->'player'->>'gold')::int<>900 then raise exception 'escrow mismatch';end if;
 begin
  perform public.conq_station('8a0000000000011',array[unit],'{}'::bigint[],0);
  raise exception 'locked unit stationed';
 exception when raise_exception then if sqlerrm<>'hero_unavailable' then raise;end if;end;
 begin
  perform public.conq_announce_attack('8a0000000000013',null,array[unit],0,'10000000-0000-0000-0000-000000000012','raid');
  raise exception 'locked unit attacked';
 exception when raise_exception then if sqlerrm<>'hero_unavailable' then raise;end if;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000012',true);
select public.conq_station('8a0000000000012',array[current_setting('test.defender_hero')::bigint],'{}'::bigint[],0);
do $$begin
 if jsonb_array_length(public.conq_campaign_orders())<>1 then raise exception 'missing incoming';end if;
 if jsonb_array_length(public.conq_me()->'plots')<>2 then raise exception 'premature capture';end if;
end $$;
reset role;
do $$begin
 if conq_private.resolve_due_campaign()<>0 then raise exception 'early resolution';end if;
end $$;
-- Test-only time advancement as database owner, not accessible to clients.
update conq_private.campaign_orders set deadline=now()-interval '1 second';
set local role authenticated;
do $$begin
 begin
 perform public.conq_station('8a0000000000012','{}'::bigint[],'{}'::bigint[],1);
 raise exception 'late defense accepted';
 exception when raise_exception then if sqlerrm<>'battle_due' then raise;end if;end;
end $$;
reset role;
do $$declare n integer;r jsonb;begin
 n:=conq_private.resolve_due_campaign();if n<>1 or conq_private.resolve_due_campaign()<>0 then raise exception 'worker not idempotent';end if;
 select result into r from conq_private.campaign_orders;
 if not (r->>'attacker_won')::boolean or (r->>'attack')::numeric<>247 or (r->>'defense')::numeric<>75 then raise exception 'battle mismatch %',r;end if;
 if exists(select 1 from conq_private.campaign_locks) then raise exception 'lock leaked';end if;
 if (select gold from conq_private.players where nickname='Alpha')<>925 then raise exception 'double debit';end if;
 if (select owner from conq_private.plots where id='8a0000000000012')<>'00000000-0000-0000-0000-000000000011' then raise exception 'ownership';end if;
end $$;
rollback;
