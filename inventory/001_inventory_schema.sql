-- Core transactional inventory schema.
create schema if not exists inventory;
create extension if not exists pgcrypto;
create table if not exists inventory.suppliers (
 id uuid primary key default gen_random_uuid(), name text not null unique,
 lead_time_days integer not null check (lead_time_days >= 0),
 minimum_order_value numeric(12,2) not null default 0 check (minimum_order_value >= 0), active boolean not null default true
);
create table if not exists inventory.products (
 id uuid primary key default gen_random_uuid(), sku text not null unique, name text not null,
 on_hand integer not null default 0 check (on_hand >= 0), reorder_point integer not null check (reorder_point >= 0),
 target_stock integer not null check (target_stock >= reorder_point), unit_cost numeric(12,2) not null check (unit_cost >= 0),
 supplier_id uuid references inventory.suppliers(id), updated_at timestamptz not null default now()
);
create table if not exists inventory.scenario_state (
 scenario text primary key, simulation_time timestamptz not null,
 remaining_budget numeric(12,2) not null check (remaining_budget >= 0), revision bigint not null default 0
);
create table if not exists inventory.demand_history (
 id bigint generated always as identity primary key, product_id uuid not null references inventory.products(id),
 observed_at timestamptz not null default now(), units_sold integer not null check(units_sold>=0)
);
create table if not exists inventory.purchase_orders (
 id uuid primary key default gen_random_uuid(), supplier_id uuid not null references inventory.suppliers(id),
 status text not null default 'placed' check(status in ('placed','in_transit','received','cancelled')),
 placed_at timestamptz not null default now(), due_at timestamptz not null,
 total numeric(12,2) not null check(total>=0), scenario text not null
);
create table if not exists inventory.purchase_order_lines (
 order_id uuid not null references inventory.purchase_orders(id) on delete cascade,
 product_id uuid not null references inventory.products(id), quantity integer not null check(quantity>0),
 unit_cost numeric(12,2) not null check(unit_cost>=0), primary key(order_id,product_id)
);
create index if not exists purchase_orders_due_idx on inventory.purchase_orders(due_at) where status in ('placed','in_transit');

create or replace function inventory.get_inventory(p_scenario text)
returns table(id uuid,sku text,name text,on_hand integer,reorder_point integer,target_stock integer,unit_cost numeric,supplier_id uuid)
language sql stable security invoker set search_path=inventory,pg_temp as $$
 select p.id,p.sku,p.name,p.on_hand,p.reorder_point,p.target_stock,p.unit_cost,p.supplier_id from products p order by p.sku;
$$;

create or replace function inventory.place_replenishment(p_scenario text,p_lines jsonb)
returns jsonb language plpgsql security invoker set search_path=inventory,pg_temp as $$
declare b numeric; s uuid; total numeric:=0; due timestamptz; oid uuid; x jsonb; p products%rowtype; q integer;
begin
 if jsonb_typeof(p_lines)<>'array' or jsonb_array_length(p_lines)=0 then raise exception 'lines must be a nonempty array'; end if;
 select remaining_budget into b from scenario_state where scenario=p_scenario for update;
 if not found then raise exception 'unknown scenario'; end if;
 for x in select value from jsonb_array_elements(p_lines) loop
  select * into p from products where id=(x->>'product_id')::uuid for update;
  if not found then raise exception 'unknown product'; end if;
  q:=(x->>'quantity')::integer;
  if q<=0 or p.supplier_id is null then raise exception 'invalid quantity or missing supplier'; end if;
  if s is not null and s<>p.supplier_id then raise exception 'one supplier per consolidated order'; end if;
  s:=p.supplier_id; total:=total+q*p.unit_cost;
 end loop;
 if total>b then raise exception 'scenario budget exceeded'; end if;
 select st.simulation_time+make_interval(days=>su.lead_time_days) into due from scenario_state st join suppliers su on su.id=s and su.active where st.scenario=p_scenario;
 if due is null then raise exception 'inactive or unknown supplier'; end if;
 if total<(select minimum_order_value from suppliers where id=s) then raise exception 'supplier minimum order not met'; end if;
 insert into purchase_orders(supplier_id,due_at,total,scenario) values(s,due,total,p_scenario) returning id into oid;
 for x in select value from jsonb_array_elements(p_lines) loop
  insert into purchase_order_lines select oid,p.id,(x->>'quantity')::integer,p.unit_cost from products p where p.id=(x->>'product_id')::uuid;
 end loop;
 update scenario_state set remaining_budget=remaining_budget-total,revision=revision+1 where scenario=p_scenario;
 return jsonb_build_object('order_id',oid,'total',total,'due_at',due);
end $$;

create or replace function inventory.advance_clock(p_scenario text,p_days integer)
returns timestamptz language plpgsql security invoker set search_path=inventory,pg_temp as $$
declare t timestamptz; begin
 if p_days<0 then raise exception 'clock cannot move backwards'; end if;
 update scenario_state set simulation_time=simulation_time+make_interval(days=>p_days),revision=revision+1 where scenario=p_scenario returning simulation_time into t;
 if not found then raise exception 'unknown scenario'; end if; return t;
end $$;

create or replace function inventory.receive_due(p_scenario text)
returns integer language plpgsql security invoker set search_path=inventory,pg_temp as $$
declare n integer; begin
 perform 1 from scenario_state where scenario=p_scenario for update;
 with due as (update purchase_orders set status='received' where scenario=p_scenario and status in ('placed','in_transit') and due_at<=(select simulation_time from scenario_state where scenario=p_scenario) returning id)
 update products p set on_hand=p.on_hand+l.quantity,updated_at=now() from purchase_order_lines l join due d on d.id=l.order_id where p.id=l.product_id;
 get diagnostics n=row_count; return n;
end $$;

-- Narrow read RPCs used by the notebook's approved tool set.
create or replace function inventory.get_product(p_scenario text,p_product_id uuid)
returns setof inventory.products language sql stable security invoker set search_path=inventory,pg_temp as $$ select * from products where id=p_product_id $$;
create or replace function inventory.search_products(p_scenario text,p_query text)
returns setof inventory.products language sql stable security invoker set search_path=inventory,pg_temp as $$ select * from products where sku ilike '%'||p_query||'%' or name ilike '%'||p_query||'%' order by sku limit 50 $$;
create or replace function inventory.list_low_stock(p_scenario text)
returns setof inventory.products language sql stable security invoker set search_path=inventory,pg_temp as $$ select * from products where on_hand<=reorder_point order by sku $$;
create or replace function inventory.get_demand(p_scenario text,p_product_id uuid,p_days integer)
returns table(product_id uuid,units_sold bigint,days integer) language sql stable security invoker set search_path=inventory,pg_temp as $$ select p_product_id,coalesce(sum(units_sold),0),p_days from demand_history where product_id=p_product_id and observed_at>=now()-make_interval(days=>p_days) $$;
create or replace function inventory.get_supplier(p_scenario text,p_product_id uuid)
returns setof inventory.suppliers language sql stable security invoker set search_path=inventory,pg_temp as $$ select s.* from suppliers s join products p on p.supplier_id=s.id where p.id=p_product_id $$;
create or replace function inventory.list_open_orders(p_scenario text)
returns setof inventory.purchase_orders language sql stable security invoker set search_path=inventory,pg_temp as $$ select * from purchase_orders where scenario=p_scenario and status in ('placed','in_transit') order by due_at $$;
create or replace function inventory.estimate_replenishment(p_scenario text,p_product_id uuid)
returns jsonb language sql stable security invoker set search_path=inventory,pg_temp as $$ select jsonb_build_object('product_id',id,'quantity',greatest(0,target_stock-on_hand),'estimated_cost',greatest(0,target_stock-on_hand)*unit_cost) from products where id=p_product_id and on_hand<=reorder_point $$;
create or replace function inventory.get_budget(p_scenario text)
returns numeric language sql stable security invoker set search_path=inventory,pg_temp as $$ select remaining_budget from scenario_state where scenario=p_scenario $$;
create or replace function inventory.list_suppliers(p_scenario text)
returns setof inventory.suppliers language sql stable security invoker set search_path=inventory,pg_temp as $$ select * from suppliers where active order by name limit 100 $$;
create or replace function inventory.get_order(p_scenario text,p_order_id uuid)
returns setof inventory.purchase_orders language sql stable security invoker set search_path=inventory,pg_temp as $$ select * from purchase_orders where id=p_order_id and scenario=p_scenario $$;
create or replace function inventory.get_scenario_status(p_scenario text)
returns setof inventory.scenario_state language sql stable security invoker set search_path=inventory,pg_temp as $$ select * from scenario_state where scenario=p_scenario $$;
