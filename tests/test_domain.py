import pytest
from inventory_agent.domain import Stock,reorder_quantity,urgency_score,rank_replenishment,fit_budget

def test_reorder_trigger():
    assert reorder_quantity(Stock("A",10,10,30,2))==20
    assert reorder_quantity(Stock("B",11,10,30,2))==0

def test_urgency_and_tie_break():
    a=Stock("A",2,5,10,1,2,4)
    b=Stock("B",2,5,10,1,2,4)
    assert urgency_score(a)==3 and rank_replenishment([b,a])==[a,b]

def test_budget_cap():
    stock=Stock("A",0,2,10,3,1,5)
    assert fit_budget([stock],8)==[(stock,2)]

def test_bad_bounds():
    with pytest.raises(ValueError):
        reorder_quantity(Stock("A",0,5,3,1))
