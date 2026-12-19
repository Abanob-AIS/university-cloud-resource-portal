# Final Test Results — executed 2026-12-05 (UTC)

Every number below comes from a command run in this session against
disposable resources (Postgres 16 container `portal-audit-test` on
127.0.0.1:5434, db `cloud_portal_test`; audit-only image tag). The
container was removed afterwards. Nothing AWS-related was executed.

## 1. Pytest suite

```
TEST_DATABASE_URL='postgresql+psycopg2://portal:***@127.0.0.1:5434/cloud_portal_test' \
  python -m pytest -q
```

Result: **64 passed, 0 failed, 0 skipped, 44.82 s**
(raw transcript: `docs/evidence/pytest_full_run.txt`).
The proposal's "64 passing tests" claim was verified by execution, not copied.

## 2. Migration on a clean database

```
TEST_DATABASE_URL=... python -m flask db upgrade        # fresh empty DB
```
Result: **PASS** — revision `2b0258b11c6b` applied; `btree_gist` 1.7;
constraint `ex_booking_no_approved_overlap EXCLUDE USING gist (server_id
WITH =, tstzrange(start_time, end_time, '[)') WITH &&) WHERE
(status='approved')` present.

Raw SQL conflict probes (bypassing all application code):

| Probe | Expected | Actual |
|---|---|---|
| first approved booking | OK | INSERT 0 1 |
| overlapping approved INSERT | rejected | ERROR 23P01 (exclusion) |
| two overlapping pending | allowed | INSERT 0 1 ×2 |
| UPDATE pending→approved onto occupied window | rejected | ERROR 23P01 |
| adjacent approved 12:00–15:00 after 09:00–12:00 | allowed | INSERT 0 1 |
| same window, different server | allowed | INSERT 0 1 |

## 3. Seed initialization + idempotency

```
SEED_ADMIN_PASSWORD=... SEED_STUDENT_PASSWORD=... python -m flask portal seed   # run twice
```
Result: **PASS** — first run created 1 admin + 3 students + 6 servers;
second run: "nothing new (already present)".

## 4. Docker Compose validation

- `docker compose -f compose.yaml config --quiet` → **PASS**.
- `docker compose -f compose.yaml -f compose.ec2.yaml config` without
  `PGDATA_HOST_BIND` → **fails with required-variable error (by design)**.
- With `PGDATA_HOST_BIND=/mnt/ebs-pgdata/pgdata` → resolves to a single
  bind volume `/mnt/ebs-pgdata/pgdata -> /var/lib/postgresql/data`
  (named volume replaced, not double-mounted). **PASS**.

## 5. Docker image build

```
docker build -q -t cloud-portal-web:audit-final .
```
Result: **PASS** — 330 MB; `id` inside container: uid 10001 (portal);
`which gcc`: absent; `/app/instance` owned portal:portal. Tag deleted
afterwards; the running stack's `:latest` image was not touched.

## 6. Live stack runtime checks (pre-existing local stack, read-only)

| Check | Result |
|---|---|
| `curl http://127.0.0.1:8080/healthz` (WEB_PORT=8080 mapping) | **200** |
| `docker inspect` health states web/db | **healthy / healthy** |
| `docker port <db> 5432` | **no public port** |
| `docker exec <web> python -c "socket.create_connection(('db',5432))"` | **OK** |
| db volume mount | `cloud-portal_portal-db-data -> /var/lib/postgresql/data` |

## 7. Page-render sweep (frontend)

21 GET/POST flows against the seeded disposable DB (anonymous, student,
admin, empty states, search, maintenance redirect, 403/302/404):
**0 problems**. Static scan: 0 broken `url_for` targets, 0 static-asset
misses, all forms have methods.

## 8. Shell scripts

`bash -n scripts/*.sh` → **8/8 OK**. `check_ebs_mount.sh` exit paths
verified earlier with stubbed mountpoint (0/0/1).

## 9. End-to-end workflow (`scripts/e2e_check.sh`)

**NOT RUN** — requires `STUDENT_PASSWORD`/`ADMIN_PASSWORD` for the live
stack's seeded accounts; those exist only in the local `.env` and were not
echoed into this report. Command for the team:

```
STUDENT_PASSWORD='<from .env>' ADMIN_PASSWORD='<from .env>' bash scripts/e2e_check.sh
```

## 10. Persistence after container recreation

**PASS (prior evidence, not re-executed here)** —
`docs/evidence/t3_persistence_recreation.txt`: sentinel row survived
`compose rm -f` + recreate via named volume. Re-execution would have
recreated the user's running containers, which this audit must not touch.

## 11. Not runnable locally (honest list)

T4 real S3 versioning/presign, T5 EBS snapshot/restore drill, T6 external
probes, T7 AWS CLI evidence, live `deploy.sh` — all require an AWS Learner
Lab session; no substitute was presented as a pass.
