-- CONQARO online foundation. Apply to a NEW Supabase staging project only.
-- No local save imports. Only trusted provisioning may create players/plots/heroes.
begin;
create schema conq_private;
revoke all on schema conq_private from public, anon, authenticated;
create table conq_private.players(
 id uuid primary key references auth.users(id),
 nickname text not null check(char_length(nickname) between 3 and 24),
 gold bigint not null default 0 check(gold>=0),
 diamonds bigint not null default 0 check(diamonds>=0),
 xp bigint not null default 0 check(xp>=0),
 remote_day date, remote_count integer not null default 0 check(remote_count>=0),
 enabled boolean not null default false
);
create table conq_private.plots(
 id text primary key check(id ~ '^8a[0-9a-f]{13}$'),
 owner uuid not null references conq_private.players(id),
 level integer not null default 1 check(level between 1 and 6),
 hospital integer not null default 0 check(hospital between 0 and 3 and hospital<=level),
 protected_until timestamptz not null default '-infinity',
 blocked boolean not null default true, -- trusted geographic review required
 revision bigint not null default 0
);
create table conq_private.kinds(
 id text primary key, attack integer not null, defense integer not null
);
insert into conq_private.kinds values
 ('sword',40,30),('archer',55,20),('guard',20,75),('rider',80,35),
 ('assassin',90,15),('paladin',75,100),('mage',100,25),('commander',60,60);
create table conq_private.heroes(
 id bigint generated always as identity primary key,
 owner uuid not null references conq_private.players(id),
 kind text not null references conq_private.kinds(id),
 tier integer not null default 0 check(tier between 0 and 3),
 level integer not null default 1 check(level between 1 and 10),
 ready_at timestamptz not null default '-infinity',
 plot text references conq_private.plots(id),
 role text check(role in ('defense','reserve')),
 check((plot is null)=(role is null))
);
create index on conq_private.heroes(owner,plot,role);
create table conq_private.cooldowns(
 attacker uuid references conq_private.players(id), plot text references conq_private.plots(id),
 last_at timestamptz not null, primary key(attacker,plot)
);
create table conq_private.battles(
 attacker uuid references conq_private.players(id),
 request_id uuid not null,
 defender uuid not null references conq_private.players(id),
 target text not null references conq_private.plots(id),
 request jsonb not null, result jsonb not null,
 created_at timestamptz not null default now(),
 primary key(attacker,request_id)
);
create table conq_private.inbox(
 id bigint generated always as identity primary key,
 recipient uuid not null references conq_private.players(id),
 created_at timestamptz not null default now(),
 body jsonb not null
);
alter table conq_private.players enable row level security;
alter table conq_private.plots enable row level security;
alter table conq_private.kinds enable row level security;
alter table conq_private.heroes enable row level security;
alter table conq_private.cooldowns enable row level security;
alter table conq_private.battles enable row level security;
alter table conq_private.inbox enable row level security;
revoke all on all tables in schema conq_private from public,anon,authenticated;
revoke all on all sequences in schema conq_private from public,anon,authenticated;

-- Functions derive identity from verified JWT, never a supplied player ID.
create function conq_private.actor() returns uuid
language plpgsql stable security definer set search_path='' as $$
declare u uuid:=auth.uid();
begin
 if u is null or not exists(select 1 from conq_private.players p join auth.users a on a.id=p.id
   where p.id=u and p.enabled and a.email_confirmed_at is not null) then
   raise exception 'account_not_enabled' using errcode='42501';
 end if;
 return u;
end $$;
create function conq_private.power_units(ids bigint[])
returns table(id bigint,kind text,atk numeric,def numeric)
language sql stable set search_path='' as $$
 select h.id,h.kind,(k.attack+h.tier*10)*(1+(h.level-1)*0.1),
 (k.defense+h.tier*10)*(1+(h.level-1)*0.1)
 from conq_private.heroes h join conq_private.kinds k on k.id=h.kind where h.id=any(ids)
$$;
create function conq_private.capacity(l integer) returns integer
language sql immutable set search_path='' as $$select (array[3,5,8,12,16,20])[l]$$;

create function public.conq_me() returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare u uuid:=conq_private.actor();
begin
 return jsonb_build_object(
 'player',(select to_jsonb(p)-'enabled' from conq_private.players p where id=u),
 'heroes',coalesce((select jsonb_agg(to_jsonb(h) order by h.id) from conq_private.heroes h where owner=u),'[]'::jsonb),
 'plots',coalesce((select jsonb_agg(to_jsonb(p) order by p.id) from conq_private.plots p where owner=u),'[]'::jsonb),
 'inbox',coalesce((select jsonb_agg(to_jsonb(i) order by i.id desc) from (select * from conq_private.inbox where recipient=u order by id desc limit 50) i),'[]'::jsonb));
end $$;

-- Public information is intentionally restricted to defense, not reserves/balances.
create function public.conq_defense(target text) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare u uuid:=conq_private.actor(); p conq_private.plots%rowtype;
begin
 select * into p from conq_private.plots where id=target and not blocked;
 if not found then raise exception 'plot_unavailable'; end if;
 return jsonb_build_object('plot',p.id,'owner',(select nickname from conq_private.players where id=p.owner),
 'level',p.level,'revision',p.revision,'protected_until',case when isfinite(p.protected_until) then p.protected_until else null end,
 'defenders',coalesce((select jsonb_agg(jsonb_build_object('kind',h.kind,'tier',h.tier,'level',h.level) order by h.id)
 from conq_private.heroes h where h.owner=p.owner and h.plot=p.id and h.role='defense' and h.ready_at<=now()),'[]'::jsonb));
end $$;

-- Trusted staging only: one transaction lock serializes all military mutations.
-- Before public launch replace with reviewed row locks and rate limits.
create function public.conq_station(target text,defenders bigint[],reserves bigint[],expected_revision bigint) returns bigint
language plpgsql security definer set search_path='' as $$
declare u uuid:=conq_private.actor(); p conq_private.plots%rowtype; ids bigint[]; n integer; new_revision bigint;
begin
 perform pg_advisory_xact_lock(824016);
 select * into p from conq_private.plots where id=target and owner=u and not blocked;
 if not found or p.revision is distinct from expected_revision then raise exception 'plot_changed'; end if;
 if defenders is null or reserves is null then raise exception 'invalid_formation'; end if;
 ids:=defenders||reserves;
 if cardinality(ids)>conq_private.capacity(p.level) or array_position(ids,null) is not null
 or cardinality(ids)<>(select count(distinct v) from unnest(ids) v) then raise exception 'invalid_formation'; end if;
 select count(*) into n from conq_private.heroes h where h.id=any(ids) and h.owner=u and h.ready_at<=now() and (h.plot is null or h.plot=target);
 if n<>cardinality(ids) then raise exception 'hero_unavailable'; end if;
 update conq_private.heroes set plot=null,role=null where owner=u and plot=target;
 update conq_private.heroes set plot=target,role=case when id=any(defenders) then 'defense' else 'reserve' end where owner=u and id=any(ids);
 update conq_private.plots set revision=revision+1 where id=target returning revision into new_revision;
 return new_revision;
end $$;

-- Remote-only prototype. Local GPS cannot be trusted from client input.
create function public.conq_remote_attack(target text,source text,units bigint[],expected_revision bigint,request_id uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare u uuid:=conq_private.actor(); p conq_private.plots%rowtype; player conq_private.players%rowtype;
 old_request jsonb; answer jsonb; payload jsonb;
 defenders bigint[]; atk numeric; def numeric; ac integer; dc integer;
 cost integer; premium integer; today date:=(now() at time zone 'UTC')::date;
 won boolean; ratio numeric; ai integer; di integer; ah integer; dh integer;
 injured_a bigint[]; injured_d bigint[]; fort numeric; a_rate numeric; d_rate numeric;
begin
 if request_id is null or units is null or cardinality(units) not between 1 and 6 or array_position(units,null) is not null
 or cardinality(units)<>(select count(distinct v) from unnest(units) v) then raise exception 'invalid_request'; end if;
 payload:=jsonb_build_object('target',target,'source',source,'units',to_jsonb(units),'revision',expected_revision);
 perform pg_advisory_xact_lock(824016);
 select b.request,b.result into old_request,answer from conq_private.battles b where b.attacker=u and b.request_id=conq_remote_attack.request_id;
 if found then
   if old_request<>payload then raise exception 'request_conflict'; end if;
   return answer;
 end if;
 select * into p from conq_private.plots where id=target and not blocked;
 if not found or p.owner=u or p.revision is distinct from expected_revision or p.protected_until>now() then raise exception 'plot_unavailable_or_changed'; end if;
 if source is not null and not exists(select 1 from conq_private.plots where id=source and owner=u and not blocked) then raise exception 'source_unavailable'; end if;
 if exists(select 1 from conq_private.cooldowns c where c.attacker=u and c.plot=target and c.last_at>now()-interval '24 hours') then raise exception 'cooldown'; end if;
 select count(*) into ac from conq_private.heroes h where h.owner=u and h.id=any(units) and h.ready_at<=now() and (h.plot is null or (h.plot=source and h.role='reserve'));
 if ac<>cardinality(units) then raise exception 'hero_unavailable'; end if;
 select coalesce(array_agg(h.id order by h.id),'{}'::bigint[]) into defenders from conq_private.heroes h
 where h.owner=p.owner and h.plot=target and h.role='defense' and h.ready_at<=now();
 dc:=cardinality(defenders);
 if dc>conq_private.capacity(p.level) then raise exception 'invalid_defense_state'; end if;
 select * into player from conq_private.players where id=u;
 cost:=(array[100,250,500,1000,2500,5000])[p.level];
 premium:=case when player.remote_day=today and player.remote_count>0 then 10 else 0 end;
 if player.gold<cost or player.diamonds<premium then raise exception 'insufficient_funds'; end if;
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
 update conq_private.heroes set plot=null,role=null,ready_at=now()+make_interval(secs=>((case when won then 900 else 3600 end)*(100-ah*15)/100.0)::double precision) where id=any(injured_a);
 update conq_private.heroes set plot=null,role=null,ready_at=now()+make_interval(secs=>((case when won then 3600 else 900 end)*(100-dh*15)/100.0)::double precision) where id=any(injured_d);
 update conq_private.players set gold=gold-cost+case when won then 25 else 0 end,diamonds=diamonds-premium,
 xp=xp+case when won then 25 else 0 end,remote_count=case when remote_day=today then remote_count+1 else 1 end,remote_day=today where id=u;
 if not won then update conq_private.players set xp=xp+25 where id=p.owner; end if;
 if won then
   update conq_private.heroes set plot=null,role=null where plot=target and owner=p.owner;
   update conq_private.plots set owner=u,level=greatest(1,level-1),hospital=least(hospital,greatest(1,level-1)),protected_until=now()+interval '24 hours',revision=revision+1 where id=target;
   update conq_private.heroes set plot=target,role='defense' where id=(select pu.id from conq_private.power_units(units) pu where not(pu.id=any(injured_a)) order by pu.def desc,pu.id limit 1);
 else
   update conq_private.plots set revision=revision+1 where id=target;
 end if;
 -- Any own reserve source may have lost units; invalidate its old revision.
 if source is not null then update conq_private.plots set revision=revision+1 where id=source; end if;
 insert into conq_private.cooldowns values(u,target,now()) on conflict(attacker,plot) do update set last_at=excluded.last_at;
 answer:=jsonb_build_object('request_id',request_id,'target',target,'attacker_won',won,'attack',atk,'defense',def,'gold_cost',cost,'diamond_cost',premium,'reward',case when won then 25 else 0 end,'attacker_wounded',ai,'defender_wounded',di);
 insert into conq_private.battles(attacker,request_id,defender,target,request,result) values(u,conq_remote_attack.request_id,p.owner,target,payload,answer);
 insert into conq_private.inbox(recipient,body) values(p.owner,answer||jsonb_build_object('type','defense_result'));
 return answer;
end $$;
revoke all on function conq_private.actor() from public,anon,authenticated;
revoke all on function conq_private.power_units(bigint[]) from public,anon,authenticated;
revoke all on function conq_private.capacity(integer) from public,anon,authenticated;
revoke all on function public.conq_me() from public,anon,authenticated;
revoke all on function public.conq_defense(text) from public,anon,authenticated;
revoke all on function public.conq_station(text,bigint[],bigint[],bigint) from public,anon,authenticated;
revoke all on function public.conq_remote_attack(text,text,bigint[],bigint,uuid) from public,anon,authenticated;
grant execute on function public.conq_me(), public.conq_defense(text),public.conq_station(text,bigint[],bigint[],bigint),public.conq_remote_attack(text,text,bigint[],bigint,uuid) to authenticated;
commit;
