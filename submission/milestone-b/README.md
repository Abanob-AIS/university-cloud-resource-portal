# Milestone B — Technical Checkpoint Package

**University Cloud Resource Management Portal** · CSE363 Cloud Computing · Alamein International University

> **Status label:** `TECHNICAL CHECKPOINT EVIDENCE PACKAGE — COMPILED FROM RECORDED PROJECT EVIDENCE`
>
> This package was compiled on 14 December 2026 from evidence collected between 3 and 8 December 2026. The workspace holds no proof of formal Milestone B acceptance, attendance or grade. This package claims no official acceptance. It shows only what the recorded evidence supports.

---

## 1. What is in this package

| Path | Content |
|---|---|
| `MILESTONE_B_REPORT.md` | The checkpoint report (Markdown, one authoritative copy) |
| `MILESTONE_B_REPORT.pdf` | The same report as PDF |
| `README.md` | This index |
| `../..//` | Flask application, Alembic migrations and Docker files |
| `evidence/` | 11 local Docker, test and workflow transcripts |
| `evidence/aws/` | 4 read-only EC2, route-table, security-group and status output files |

The report covers ten points: objective, problem and users, initial architecture, local Flask/PostgreSQL implementation, Dockerfile and Compose, the two cooperating containers, the working vertical slice, EC2/VPC evidence, local test results, and known risks. Section 9.1 records T1–T8 individually with goal, steps, expected result, actual result, status, date and evidence reference; T4–T8 are marked NOT VERIFIED for this checkpoint window.

## 2. Scope rule

This package holds **only** checkpoint evidence, dated 3–8 December 2026. Phase 2 work (administrator student management, password change on first login, student activity reporting) happened later. It is **not** part of this package and is documented in the Milestone C package.

## 3. Source snapshot

`../..//` is the repository code as packaged for Milestone B. It is not a frozen December snapshot, because the repository keeps no tagged commit for the checkpoint date. Differences from checkpoint scope are one Alembic revision (`9c4d1e7a3b2f`, later) and the Phase 2 routes in `app/admin/` and `app/auth/`. The snapshot also predates the narrow 14 December 2026 future-start booking validation, which is a Milestone C change; this checkpoint report does not claim that rule.

Included: `Dockerfile`, `Dockerfile.baseline`, `compose.yaml`, `compose.ec2.yaml`, `.dockerignore`, `.env.example`, `requirements.txt`, `run.py`, `config.py`, `app/`, `migrations/`.

Excluded on purpose: `.env`, `.git/`, `__pycache__/`, tests, documentation, Terraform state.

## 4. How to repeat the local checkpoint

```bash
cd ../../
cp .env.example .env          # fill SECRET_KEY, POSTGRES_PASSWORD, seed passwords
docker compose up -d --build
docker compose exec -T web flask db upgrade
docker compose exec -T web flask portal seed
curl -fsS http://127.0.0.1/healthz
```

Expected: two containers `Up (healthy)`, `5432` not published, `/healthz` returns `{"status":"ok"}`.

## 5. Evidence map

| Report section | Evidence file |
|---|---|
| §4 database schema and constraint | `evidence/compose_startup_and_seed.txt`, `evidence/db_schema_psql.txt` |
| §5 Docker files | `../..//Dockerfile`, `../..//Dockerfile.baseline`, `../..//compose.yaml` |
| §6 container cooperation | `evidence/t2_container_cooperation.txt` |
| §6 persistence | `evidence/t3_persistence_recreation.txt` |
| §7 vertical slice | `evidence/t1_http_workflow.txt`, `evidence/t1_booking_and_approval.txt`, `evidence/t1_db_state.txt` |
| §8 EC2 and VPC | `evidence/aws/r1_ec2_instance.txt`, `evidence/aws/r2_route_tables.json`, `evidence/aws/r2_security_group.json`, `evidence/aws/r8_ec2_status.json` |
| §9 measurements and tests | `evidence/docker_measured_comparison.txt`, `evidence/docker_quality_and_observability.txt`, `evidence/static_checks.md`, `evidence/local_tests_2026-12-05.md` |

## 6. Accuracy notes

1. The optimized Docker image is **24 MB larger** than the baseline (`330 MB` against `306 MB`), and its clean build was slower on 3 December 2026 (48.9 s against 39.8 s). The report states this.
2. The `64 passed` test figure of 5 December 2026 is reported from the summary file. The raw transcript was overwritten by the later 85-test run, which belongs to Milestone C.
3. The public IP `35.171.191.160` is historical. It changed after the instance was stopped and started.
4. The package holds 15 evidence files (11 local plus 4 AWS). An earlier draft said 13.
5. The checkpoint transcript does not record an AMI ID. A later read of the same instance reports `ami-03131b864b200af53`; the checkpoint image is therefore not verified.
6. Three route-table records exist: public, private and the automatically created VPC main table. Only the public and private tables are associated with the two designed subnets.
7. Steps 3 and 6 of `t1_booking_and_approval.txt` show an `xargs` quoting error in the display step only; the booking POST, the approval POST and the committed database row all succeeded.
8. No AWS resource was created, changed or stopped to build this package.
