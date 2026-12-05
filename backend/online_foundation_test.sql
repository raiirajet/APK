\set ON_ERROR_STOP on
begin;
insert into auth.users values
 ('00000000-0000-0000-0000-000000000001',now()),
 ('00000000-0000-0000-0000-000000000002',now());
insert into conq_private.players(id,nickname,gold,diamonds,enabled) values
 ('00000000-0000-0000-0000-000000000001','Alpha',1000,50,true),
 ('00000000-0000-0000-0000-000000000002','Bravo',1000,50,true);
insert into conq_private.plots(id,owner,level,blocked) values
 ('8a0000000000001','00000000-0000-0000-0000-000000000001',3,false),
 ('8a0000000000002','00000000-0000-0000-0000-000000000002',1,false);
insert into conq_private.heroes(owner,kind,tier,level) values
 ('00000000-0000-0000-0000-000000000001','mage',3,10),
 ('00000000-0000-0000-0000-000000000002','guard',0,1),
 ('00000000-0000-0000-0000-000000000002','commander',0,1);
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000002',true);
select public.conq_station('8a0000000000002',array[2]::bigint[],array[3]::bigint[],0);
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000001',true);
do $$
declare a jsonb; b jsonb; r jsonb;
begin
 if has_schema_privilege(current_user,'conq_private','USAGE') then raise exception 'private schema exposed'; end if;
 r:=public.conq_defense('8a0000000000002');
 if jsonb_array_length(r->'defenders')<>1 or r::text like '%commander%' then raise exception 'reserve leaked'; end if;
 begin
 perform public.conq_remote_attack('8a0000000000002',null,array[2]::bigint[],1,'10000000-0000-0000-0000-000000000000');
 raise exception 'foreign hero accepted';
 exception when raise_exception then if sqlerrm<>'hero_unavailable' then raise; end if; end;
 a:=public.conq_remote_attack('8a0000000000002',null,array[1]::bigint[],1,'10000000-0000-0000-0000-000000000001');
 b:=public.conq_remote_attack('8a0000000000002',null,array[1]::bigint[],1,'10000000-0000-0000-0000-000000000001');
 if a<>b or not (a->>'attacker_won')::boolean or (a->>'attack')::numeric<>247 or (a->>'defense')::numeric<>75 then raise exception 'combat mismatch %',a; end if;
 if (public.conq_me()->'player'->>'gold')::int<>925 then raise exception 'duplicate debit'; end if;
 begin
 perform public.conq_remote_attack('8a0000000000002',null,array[1]::bigint[],2,'10000000-0000-0000-0000-000000000002');
 raise exception 'own plot attack accepted';
 exception when raise_exception then if sqlerrm<>'plot_unavailable_or_changed' then raise; end if; end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000002',true);
do $$begin
 if jsonb_array_length(public.conq_me()->'inbox')<>1 then raise exception 'offline result missing'; end if;
 if jsonb_array_length(public.conq_me()->'plots')<>0 then raise exception 'ownership not transferred'; end if;
end $$;
reset role;
do $$begin
 if (select count(*) from conq_private.battles)<>1 then raise exception 'duplicate battle'; end if;
 if has_function_privilege('anon','public.conq_me()','EXECUTE') then raise exception 'anonymous read allowed'; end if;
end $$;
rollback;
