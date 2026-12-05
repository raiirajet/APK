-- Isolated staging-only delayed campaign. Requires the first migration.
begin;
create table conq_private.campaign_orders(
 id bigint generated always as identity primary key,
 attacker uuid not null references conq_private.players(id),
 defender uuid not null references conq_private.players(id),
 target text not null references conq_private.plots(id),
 source text references conq_private.plots(id),
 units bigint[] not null check(cardinality(units) between 1 and 6),
 request_id uuid not null,
 request jsonb not null,
 kind text not null check(kind in ('siege','raid','sabotage')),
 created_at timestamptz not null default now(),
 deadline timestamptz not null,
 cost integer not null check(cost>=0),
 premium integer not null check(premium>=0),
 status text not null default 'pending' check(status in ('pending','resolved','cancelled')),
 result jsonb,
 unique(attacker,request_id)
);
create unique index campaign_one_target on conq_private.campaign_orders(target) where status='pending';
create index campaign_due on conq_private.campaign_orders(deadline,id) where status='pending';
create table conq_private.campaign_locks(
 hero bigint primary key references conq_private.heroes(id),
 order_id bigint not null references conq_private.campaign_orders(id)
);
alter table conq_private.campaign_orders enable row level security;
alter table conq_private.campaign_locks enable row level security;
revoke all on conq_private.campaign_orders,conq_private.campaign_locks from public,anon,authenticated;
revoke all on all sequences in schema conq_private from public,anon,authenticated;
alter table conq_private.plots add column sabotage_until timestamptz not null default '-infinity';
-- The immediate conquest endpoint is deliberately disabled for client roles.
revoke execute on function public.conq_remote_attack(text,text,bigint[],bigint,uuid) from authenticated,anon,public;

create or replace function public.conq_station(target text,defenders bigint[],reserves bigint[],expected_revision bigint) returns bigint
language plpgsql security definer set search_path='' as $$
declare u uuid:=conq_private.actor(); p conq_private.plots%rowtype; ids bigint[]; n integer; new_revision bigint;
begin
 perform pg_advisory_xact_lock(824016);
 select * into p from conq_private.plots where id=target and owner=u and not blocked;
 if not found or p.revision is distinct from expected_revision then raise exception 'plot_changed'; end if;
 if exists(select 1 from conq_private.campaign_orders q where q.target=conq_station.target and q.status='pending' and q.deadline<=now()) then raise exception 'battle_due'; end if;
 if defenders is null or reserves is null then raise exception 'invalid_formation'; end if;
 ids:=defenders||reserves;
 if cardinality(ids)>conq_private.capacity(p.level) or array_position(ids,null) is not null
 or cardinality(ids)<>(select count(distinct v) from unnest(ids) v) then raise exception 'invalid_formation'; end if;
 select count(*) into n from conq_private.heroes h where h.id=any(ids) and h.owner=u and h.ready_at<=now() and not exists(select 1 from conq_private.campaign_locks l where l.hero=h.id) and (h.plot is null or h.plot=target);
 if n<>cardinality(ids) then raise exception 'hero_unavailable'; end if;
 update conq_private.heroes set plot=null,role=null where owner=u and plot=target;
 update conq_private.heroes set plot=target,role=case when id=any(defenders) then 'defense' else 'reserve' end where owner=u and id=any(ids);
 update conq_private.plots set revision=revision+1 where id=target returning revision into new_revision;
 return new_revision;
end $$;

create function public.conq_announce_attack(target text,source text,units bigint[],expected_revision bigint,request_id uuid,kind text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=conq_private.actor(); p conq_private.plots%rowtype; player conq_private.players%rowtype;
 s conq_private.campaign_orders%rowtype; payload jsonb; ac integer; cost integer; premium integer;
 today date:=(now() at time zone 'UTC')::date; due timestamptz;
begin
 if request_id is null or kind is null or kind not in ('siege','raid','sabotage') or units is null or cardinality(units) not between 1 and 6
 or array_position(units,null) is not null or cardinality(units)<>(select count(distinct v) from unnest(units) v) then raise exception 'invalid_request'; end if;
 payload:=jsonb_build_object('target',target,'source',source,'units',to_jsonb(units),'revision',expected_revision,'kind',kind);
 perform pg_advisory_xact_lock(824016);
 select * into s from conq_private.campaign_orders q where q.attacker=u and q.request_id=conq_announce_attack.request_id;
 if found then
   if s.request<>payload then raise exception 'request_conflict'; end if;
   return jsonb_build_object('id',s.id,'status',s.status,'deadline',s.deadline,'result',s.result);
 end if;
 select * into p from conq_private.plots where id=target and not blocked;
 if not found or p.owner=u or p.revision is distinct from expected_revision or p.protected_until>now() then raise exception 'plot_unavailable_or_changed'; end if;
 if exists(select 1 from conq_private.campaign_orders q where q.target=conq_announce_attack.target and q.status='pending') then raise exception 'target_busy'; end if;
 if (select count(*) from conq_private.campaign_orders q where q.attacker=u and q.status='pending')>=3 then raise exception 'attack_limit'; end if;
 if source is not null and not exists(select 1 from conq_private.plots where id=source and owner=u and not blocked) then raise exception 'source_unavailable'; end if;
 if source is not null and exists(select 1 from conq_private.campaign_orders q where q.target=conq_announce_attack.source and q.status='pending' and q.deadline<=now()) then raise exception 'battle_due'; end if;
 if exists(select 1 from conq_private.cooldowns c where c.attacker=u and c.plot=target and c.last_at>now()-interval '24 hours') then raise exception 'cooldown'; end if;
 select count(*) into ac from conq_private.heroes h where h.owner=u and h.id=any(units) and h.ready_at<=now()
 and (h.plot is null or (h.plot=source and h.role='reserve'))
 and not exists(select 1 from conq_private.campaign_locks l where l.hero=h.id);
 if ac<>cardinality(units) then raise exception 'hero_unavailable'; end if;
 select * into player from conq_private.players where id=u;
 cost:=(array[100,250,500,1000,2500,5000])[p.level];
 premium:=case when player.remote_day=today and player.remote_count>0 then 10 else 0 end;
 if player.gold<cost or player.diamonds<premium then raise exception 'insufficient_funds'; end if;
 due:=now()+case when kind='siege' then interval '24 hours' else interval '12 hours' end;
 update conq_private.players set gold=gold-cost,diamonds=diamonds-premium,
 remote_count=case when remote_day=today then remote_count+1 else 1 end,remote_day=today where id=u;
 insert into conq_private.campaign_orders(attacker,defender,target,source,units,request_id,request,kind,deadline,cost,premium)
 values(u,p.owner,conq_announce_attack.target,conq_announce_attack.source,conq_announce_attack.units,conq_announce_attack.request_id,payload,conq_announce_attack.kind,due,cost,premium) returning * into s;
 insert into conq_private.campaign_locks(hero,order_id) select v,s.id from unnest(units) v;
 update conq_private.heroes set plot=null,role=null where id=any(units);
 update conq_private.plots set revision=revision+1 where id=source;
 insert into conq_private.cooldowns values(u,target,now()) on conflict(attacker,plot) do update set last_at=excluded.last_at;
 insert into conq_private.inbox(recipient,body) values(p.owner,jsonb_build_object('type','attack_announced','id',s.id,'target',target,'kind',kind,'deadline',due));
 return jsonb_build_object('id',s.id,'status',s.status,'deadline',s.deadline,'result',s.result);
end $$;

create function public.conq_campaign_orders() returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare u uuid:=conq_private.actor();
begin
 return coalesce((select jsonb_agg(jsonb_build_object('id',s.id,'direction',case when s.attacker=u then 'outgoing' else 'incoming' end,
 'target',s.target,'kind',s.kind,'deadline',s.deadline,'status',s.status,'result',s.result,
 'opponent',(select nickname from conq_private.players where id=case when s.attacker=u then s.defender else s.attacker end),
 'units',case when s.attacker=u then to_jsonb(s.units) else null end) order by s.id desc)
 from (select * from conq_private.campaign_orders q where q.attacker=u or q.defender=u order by q.id desc limit 100) s),'[]'::jsonb);
end $$;

-- Private resolver. Invoked only by the trusted scheduler/DB owner, never by an APK.
create function conq_private.resolve_campaign(order_key bigint) returns jsonb
language plpgsql security definer set search_path='' as $$
declare s conq_private.campaign_orders%rowtype; p conq_private.plots%rowtype;
 u uuid; target text; units bigint[]; defenders bigint[]; atk numeric; def numeric; ac integer; dc integer;
 won boolean; ratio numeric; ai integer; di integer; ah integer; dh integer;
 injured_a bigint[]; injured_d bigint[]; fort numeric; a_rate numeric; d_rate numeric;
 answer jsonb; loot bigint:=0; reward bigint:=0;
begin
 perform pg_advisory_xact_lock(824016);
 select * into s from conq_private.campaign_orders where id=order_key;
 if not found then raise exception 'order_missing'; end if;
 if s.status<>'pending' then return s.result; end if;
 if s.deadline>now() then raise exception 'not_due'; end if;
 u:=s.attacker;target:=s.target;units:=s.units;
 select * into p from conq_private.plots where id=target;
 select count(*) into ac from conq_private.heroes h join conq_private.campaign_locks l on l.hero=h.id
 where h.owner=u and h.id=any(units) and l.order_id=s.id and h.ready_at<=s.deadline and h.plot is null;
 if p.blocked or p.owner<>s.defender or ac<>cardinality(units) then
   update conq_private.players set gold=gold+s.cost,diamonds=diamonds+s.premium where id=u;
   answer:=jsonb_build_object('id',s.id,'status','cancelled','reason','state_changed');
   update conq_private.campaign_orders set status='cancelled',result=answer where id=s.id;
   delete from conq_private.campaign_locks where order_id=s.id;
   insert into conq_private.inbox(recipient,body) values(u,answer),(s.defender,answer);
   return answer;
 end if;
 select coalesce(array_agg(h.id order by h.id),'{}'::bigint[]) into defenders from conq_private.heroes h
 where h.owner=p.owner and h.plot=target and h.role='defense' and h.ready_at<=s.deadline;
 dc:=cardinality(defenders);
 if dc>conq_private.capacity(p.level) then raise exception 'invalid_defense_state'; end if;
 select coalesce(sum(a.atk*(1+case a.kind
 when 'archer' then .20*(select count(*) from conq_private.power_units(defenders) where kind='guard')/greatest(dc,1)
 when 'rider' then .25*(select count(*) from conq_private.power_units(defenders) where kind='archer')/greatest(dc,1)
 when 'assassin' then .20*(select count(*) from conq_private.power_units(defenders) where kind='commander')/greatest(dc,1)
 else 0 end)),0) into atk from conq_private.power_units(units) a;
 select coalesce(sum(d.def*(1+case when d.kind='guard' then .25*(select count(*) from conq_private.power_units(units) where kind='rider')/greatest(ac,1) else 0 end)),0) into def from conq_private.power_units(defenders) d;
 if exists(select 1 from conq_private.power_units(units) where kind='commander') then atk:=atk*1.1; end if;
 if exists(select 1 from conq_private.power_units(defenders) where kind='commander') then def:=def*1.1; end if;
 fort:=(array[0,.05,.10,.20,.30,.40])[p.level];
 if exists(select 1 from conq_private.power_units(units) where kind='mage') then fort:=fort*.5; end if;
 atk:=round(atk,2);def:=round(def*(1+fort),2);won:=atk>def;
 ratio:=case when least(atk,def)=0 then 999 else greatest(atk,def)/least(atk,def) end;
 a_rate:=case when ratio>=1.5 then case when won then .05 else .40 end when ratio>=1.2 then case when won then .10 else .30 end else case when won then .20 else .25 end end;
 d_rate:=case when ratio>=1.5 then case when won then .40 else .05 end when ratio>=1.2 then case when won then .30 else .10 end else case when won then .25 else .20 end end;
 if exists(select 1 from conq_private.power_units(units) where kind='paladin') then a_rate:=a_rate*.8; end if;
 if exists(select 1 from conq_private.power_units(defenders) where kind='paladin') then d_rate:=d_rate*.8; end if;
 ai:=least(ac-case when won then 1 else 0 end,round(ac*a_rate)::integer);
 di:=least(greatest(0,dc-case when not won and dc>0 then 1 else 0 end),round(dc*d_rate)::integer);
 select coalesce(max(hospital),0) into ah from conq_private.plots where owner=u and not blocked;
 select coalesce(max(hospital),0) into dh from conq_private.plots where owner=p.owner and not blocked;
 select coalesce(array_agg(q.id),'{}'::bigint[]) into injured_a from (select id from unnest(units) as z(id) order by id limit ai) q;
 select coalesce(array_agg(q.id),'{}'::bigint[]) into injured_d from (select id from unnest(defenders) as z(id) order by id limit di) q;
 update conq_private.heroes set plot=null,role=null,ready_at=s.deadline+make_interval(secs=>((case when won then 900 else 3600 end)*(100-ah*15)/100.0)::double precision) where id=any(injured_a);
 update conq_private.heroes set plot=null,role=null,ready_at=s.deadline+make_interval(secs=>((case when won then 3600 else 900 end)*(100-dh*15)/100.0)::double precision) where id=any(injured_d);

 if won and s.kind='siege' then
   reward:=25;
   update conq_private.heroes set plot=null,role=null where plot=target and owner=p.owner;
   update conq_private.plots set owner=u,level=greatest(1,level-1),hospital=least(hospital,greatest(1,level-1)),sabotage_until='-infinity' where id=target;
 elsif won and s.kind='raid' then
   select least(100,gold/10) into loot from conq_private.players where id=s.defender;
   update conq_private.players set gold=gold-loot where id=s.defender;
   reward:=loot;
 elsif won and s.kind='sabotage' then
   update conq_private.plots set sabotage_until=s.deadline+interval '12 hours' where id=target;
 end if;
 update conq_private.players set gold=gold+reward,xp=xp+case when won then 25 else 0 end where id=u;
 if not won then update conq_private.players set xp=xp+25 where id=s.defender; end if;
 update conq_private.plots set protected_until=greatest(protected_until,s.deadline+interval '24 hours'),revision=revision+1 where id=target;
 answer:=jsonb_build_object('id',s.id,'status','resolved','target',target,'kind',s.kind,'attacker_won',won,
 'attack',atk,'defense',def,'gold_cost',s.cost,'diamond_cost',s.premium,'reward',reward,'attacker_wounded',ai,'defender_wounded',di);
 update conq_private.campaign_orders set status='resolved',result=answer where id=s.id;
 delete from conq_private.campaign_locks where order_id=s.id;
 insert into conq_private.inbox(recipient,body) values(u,answer||jsonb_build_object('type','attack_result')),(s.defender,answer||jsonb_build_object('type','defense_result'));
 return answer;
end $$;
create function conq_private.resolve_due_campaign(max_orders integer default 25) returns integer
language plpgsql security definer set search_path='' as $$
declare s record; n integer:=0;
begin
 perform pg_advisory_xact_lock(824016);
 for s in select id from conq_private.campaign_orders where status='pending' and deadline<=now() order by deadline,id limit greatest(1,least(100,coalesce(max_orders,25))) loop
   perform conq_private.resolve_campaign(s.id);n:=n+1;
 end loop;
 return n;
end $$;
revoke all on function public.conq_announce_attack(text,text,bigint[],bigint,uuid,text),public.conq_campaign_orders() from public,anon,authenticated;
grant execute on function public.conq_announce_attack(text,text,bigint[],bigint,uuid,text),public.conq_campaign_orders() to authenticated;
revoke all on function conq_private.resolve_campaign(bigint),conq_private.resolve_due_campaign(integer) from public,anon,authenticated;
commit;
