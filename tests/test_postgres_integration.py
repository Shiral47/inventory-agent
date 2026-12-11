"""Integration checks use TEST_DATABASE_URL only, never application credentials."""
import os
import pytest

pytestmark=pytest.mark.integration

def test_explicit_isolated_database_url():
    url=os.environ.get("TEST_DATABASE_URL")
    if not url:
        pytest.skip("set TEST_DATABASE_URL to a disposable isolated PostgreSQL database")
    assert url.startswith(("postgres://","postgresql://"))
    assert url not in {os.environ.get("SUPABASE_DB_URI"),os.environ.get("DATABASE_URL")}, "integration database must be isolated"

@pytest.fixture
def test_connection():
    url=os.environ.get("TEST_DATABASE_URL")
    if not url:
        pytest.skip("TEST_DATABASE_URL required")
    import psycopg
    with psycopg.connect(url) as connection:
        yield connection

def test_inventory_schema_present(test_connection):
    with test_connection.cursor() as cursor:
        cursor.execute("select to_regclass('inventory.products')")
        assert cursor.fetchone()[0]=="inventory.products"
