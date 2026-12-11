"""Pure deterministic inventory arithmetic and heuristics."""
from dataclasses import dataclass

@dataclass(frozen=True)
class Stock:
    sku: str
    on_hand: int
    reorder_point: int
    target_stock: int
    unit_cost: float
    daily_demand: float = 0
    lead_time_days: int = 0

def reorder_quantity(stock: Stock) -> int:
    if min(stock.on_hand, stock.reorder_point, stock.target_stock) < 0 or stock.target_stock < stock.reorder_point:
        raise ValueError("invalid stock bounds")
    return max(0, stock.target_stock-stock.on_hand) if stock.on_hand <= stock.reorder_point else 0

def urgency_score(stock: Stock) -> float:
    if stock.daily_demand < 0 or stock.lead_time_days < 0:
        raise ValueError("demand and lead time must be nonnegative")
    coverage = stock.on_hand / stock.daily_demand if stock.daily_demand else float("inf")
    return stock.lead_time_days-coverage

def rank_replenishment(stocks: list[Stock]) -> list[Stock]:
    return sorted(stocks, key=lambda s: (-urgency_score(s), s.sku))

def fit_budget(stocks: list[Stock], budget: float) -> list[tuple[Stock, int]]:
    if budget < 0:
        raise ValueError("budget must be nonnegative")
    chosen=[]
    remaining=budget
    for stock in rank_replenishment(stocks):
        quantity=reorder_quantity(stock)
        affordable=int(remaining // stock.unit_cost) if stock.unit_cost else quantity
        quantity=min(quantity,affordable)
        if quantity:
            chosen.append((stock,quantity))
            remaining-=quantity*stock.unit_cost
    return chosen
