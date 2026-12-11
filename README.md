# Inventory Agent

A four-stage exercise in safe inventory operations. A LangGraph agent selects from a narrow set of model-facing tools; deterministic Python code performs arithmetic and heuristics; PostgreSQL RPCs validate constraints and lock rows; `PostgresSaver` persists conversations in a dedicated schema.

## Architecture

1. **Database foundation:** migrations create `inventory` tables, constraints, locking RPCs, fixtures, and the separate `inventory_checkpoints` schema.
2. **Deterministic operations:** Python calculations and replenishment heuristics are repeatable. Mutations run through typed Supabase/PostgreSQL RPC calls; model-generated SQL is never executed.
3. **Agent workflow:** `inventory_agent.ipynb` builds a LangGraph using `MessagesState`, `StateGraph`, `ToolNode`, `tools_condition`, `START`, and `END`. `PostgresSaver` stores graph checkpoints.
4. **Evaluation:** five scenarios cover Disruption, Anomaly, Consolidation, Budget, and Injection.

## Repository structure

- `inventory/` — schema, tables, constraints, locking RPCs, and fixtures.
- `inventory_checkpoints/` — LangGraph checkpoint schema.
- `src/inventory_agent/` — deterministic calculations, heuristics, and RPC client.
- `tests/` — unit and isolated PostgreSQL integration tests.
- `inventory_agent.ipynb` — self-contained Colab notebook with cleared outputs.
- `library_scout.ipynb` — Pita Labs library review agent using DeepWiki, Tavily, LangGraph, and LangSmith tracing.
- `docs/scenarios.md` — scenario setup and evaluation.
- `prompt.md` — technical specification and ground rules.

## Run locally

Python 3.11+ and PostgreSQL are required. Install with `pip install -e '.[test]'`. Set `TEST_DATABASE_URL` to a disposable test database for integration tests; tests must not fall back to application database variables. Apply the migrations to this isolated database first. Never point tests at production.

Run unit tests with `pytest -m 'not integration'`; PostgreSQL checks use `TEST_DATABASE_URL='postgresql://…' pytest -m integration`.

## Google Colab

Open `inventory_agent.ipynb` in GitHub and choose **Open in Colab**, or upload it to Colab. Add `OPENAI_API_KEY`, `OPENAI_MODEL`, `SUPABASE_URL`, `SUPABASE_KEY`, and `SUPABASE_DB_URI` in Colab Secrets and allow notebook access. Use a Supabase session pooler URI on port 5432 with SSL enabled and a URL-encoded password. The notebook reads via `google.colab.userdata.get(...)` with environment-variable fallback and never displays secrets.

Apply migrations and load fixtures in a dedicated exercise project. Give each scenario a new `thread_id`; reuse it for follow-ups and persistence restoration. Clock advancement and due-order receipt are explicit operator-only actions.

## Secret hygiene

Never commit API keys, passwords, credential-bearing connection strings, service-role keys, or `.env` files. Keep credentials in Colab Secrets or ignored local environment files. Review staged diffs before committing. Notebook outputs must remain cleared; never save scenario transcripts in the notebook. Rotate any accidentally exposed credential.
