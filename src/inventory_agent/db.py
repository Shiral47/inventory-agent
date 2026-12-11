"""Guarded Supabase RPC client; no arbitrary SQL entry point."""
import os
from typing import Any
from supabase import Client, create_client

RPC_ALLOWLIST={"get_inventory", "place_replenishment"}

def create_supabase_client() -> Client:
    return create_client(os.environ["SUPABASE_URL"],os.environ["SUPABASE_KEY"])

def call_inventory_rpc(client: Client, name: str, params: dict[str,Any]) -> Any:
    if name not in RPC_ALLOWLIST:
        raise ValueError("RPC is not available to this client")
    return client.schema("inventory").rpc(name,params).execute().data

def inventory(client: Client, scenario: str):
    return call_inventory_rpc(client,"get_inventory",{"p_scenario":scenario})

def place_order(client: Client, scenario: str, lines: list[dict[str,Any]]):
    return call_inventory_rpc(client,"place_replenishment",{"p_scenario":scenario,"p_lines":lines})
