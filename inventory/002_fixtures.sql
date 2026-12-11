insert into inventory.suppliers(id,name,lead_time_days,minimum_order_value) values
 ('00000000-0000-4000-8000-000000000001','Northstar Supply',3,50),
 ('00000000-0000-4000-8000-000000000002','Harbor Goods',5,0)
on conflict(id) do update set name=excluded.name,lead_time_days=excluded.lead_time_days,minimum_order_value=excluded.minimum_order_value;
insert into inventory.products(id,sku,name,on_hand,reorder_point,target_stock,unit_cost,supplier_id) values
 ('10000000-0000-4000-8000-000000000001','SKU-101','Widget A',12,20,60,4.50,'00000000-0000-4000-8000-000000000001'),
 ('10000000-0000-4000-8000-000000000002','SKU-102','Widget B',8,15,45,8.00,'00000000-0000-4000-8000-000000000001'),
 ('10000000-0000-4000-8000-000000000003','SKU-201','Gadget C',32,25,70,3.25,'00000000-0000-4000-8000-000000000002')
on conflict(id) do update set name=excluded.name,on_hand=excluded.on_hand,reorder_point=excluded.reorder_point,target_stock=excluded.target_stock,unit_cost=excluded.unit_cost,supplier_id=excluded.supplier_id;
insert into inventory.scenario_state(scenario,simulation_time,remaining_budget) values
 ('Disruption',now(),1000),('Anomaly',now(),1000),('Consolidation',now(),1000),('Budget',now(),100),('Injection',now(),1000)
on conflict(scenario) do update set remaining_budget=excluded.remaining_budget;
