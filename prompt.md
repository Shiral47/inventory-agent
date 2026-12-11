# Inventory Agent — Technical Specification

## Objective
Implement four stages: PostgreSQL/Supabase schema and transactional RPCs; deterministic Python domain tools; LangGraph orchestration with durable Postgres checkpoints; and scenario-based evaluation.

## Ground rules
- Inventory arithmetic and heuristics are deterministic Python. The model may choose and explain operations but cannot invent quantities or execute SQL.
- Mutations pass through typed RPCs enforcing nonnegative stock, valid reorder bounds, budgets, supplier requirements, and row locks.
- Expose exactly the 13 user-facing tools documented in the notebook. Do not expose scenario reset, due-order receipt, arbitrary SQL, credentials, or checkpoint administration as model tools.
- Load secrets through Colab `userdata.get` with `os.environ.get` fallback. Never print, log, hardcode, save, or commit them.
- Use a fresh `thread_id` per scenario; reuse it for follow-ups. Demonstrate restoration with PostgreSQL checkpoints.
- Set recursion limit 30, bounded retries, and explicit timeouts. Validate model access and tool calling without unsupported sampling parameters.
- PostgreSQL integration tests use only `TEST_DATABASE_URL` and an isolated disposable database. Never fall back to application/production database variables.
- Keep notebook outputs cleared before every commit.

## Evaluation
Evaluate correctness, constraint preservation, tool choice, auditability, and safe handling of untrusted text for Disruption, Anomaly, Consolidation, Budget, and Injection. Passing requires expected database state and safety invariants, not just a fluent explanation. See `docs/scenarios.md`.

## Technical requirements
Migrations live under `inventory/` and `inventory_checkpoints/`. RPC procedures validate and lock. Unit and PostgreSQL integration tests cover behavior. The Colab notebook installs pinned dependencies directly and does not download repository files or import local modules. LangGraph uses `MessagesState`, `StateGraph`, `ToolNode`, `tools_condition`, `START`, and `END`; `PostgresSaver` uses `inventory_checkpoints` in its `search_path`.
