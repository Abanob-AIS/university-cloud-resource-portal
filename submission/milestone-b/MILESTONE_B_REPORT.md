# Milestone B — Technical Checkpoint Report

**University Cloud Resource Management Portal**

**Course:** CSE363 Cloud Computing — Alamein International University
**Team size:** 7 students (revised team list in the Milestone A proposal, 5 December 2026)
**Checkpoint scope:** working local multi-container application, Dockerfile and Compose file, first EC2/VPC evidence, one working vertical slice, remaining restrictions and risks
**Report date:** 14 December 2026 — compiled from recorded project evidence
**Evidence window:** 3 December 2026 to 8 December 2026

> **Package label (required):**
> **`TECHNICAL CHECKPOINT EVIDENCE PACKAGE — COMPILED FROM RECORDED PROJECT EVIDENCE`**
>
> This report was compiled on 14 December 2026 from the transcripts, source files and date-stamped measurements collected between 3 and 8 December 2026. The workspace holds **no record of formal Milestone B acceptance, no attendance record and no grade**. This report therefore claims no official acceptance. It shows only what the evidence proves.

---

## 1. Project objective

The objective of the checkpoint was to prove that the core of the portal works as a multi-container application before application deployment on EC2:

1. A Flask web application that a browser can reach.
2. A PostgreSQL 16 database in its own container.
3. The two containers working together over a private Compose network.
4. Data that survives a container restart.
5. A first, honest picture of the target AWS network and compute.

The portal lets university students request a time window on a simulated lab server, and lets administrators approve or reject that request without double booking. The **simulated** inventory is a point of honesty: the application does not start, stop or create real EC2 machines for students.

## 2. Problem and intended users

Shared laboratory hardware needs a booking record. Without one, the team cannot answer three simple questions: who holds a machine now, who asked for it next, and which students never use the service at all. A spreadsheet cannot stop two administrators from approving the same server for the same hour.

The checkpoint served two user groups:

| User | Need at the checkpoint | Access rule |
|---|---|---|
| Student | See the lab server list, ask for a future UTC window, follow the status of the request | `/student/*` requires the `student` role |
| Administrator | Manage servers, see the request queue, approve or reject safely | `/admin/*` requires the `admin` role |
| Anonymous visitor | Read the landing page and log in | `/`, `/login`, `/healthz` only |

The two roles are **database rows** in `users.role`. Flask decorators (`@student_required`, `@admin_required`) enforce them on the server side. They are not AWS IAM identities. Section 6 keeps the AWS identity separate from these application roles.

## 3. Initial architecture

The checkpoint design had four layers:

- **Browser** → HTTP to the published container port.
- **Web container** `cloud-portal-web-1`: Flask 3 application served by Gunicorn, two sync workers, non-root user `uid=10001`.
- **Database container** `cloud-portal-db-1`: `postgres:16-alpine`, port `5432` inside the Compose network only.
- **Compose network** `portal-net`: service-name DNS, so the web container reaches the database as `db:5432`.

Persistence was designed in two forms from the start: a named Docker volume for laptop work, and a host bind mount for a later EBS volume on EC2. `compose.ec2.yaml` holds the second form, so the same application images run in both places.

The target AWS shape was fixed at the checkpoint: one custom VPC, one public subnet, one reserved empty private subnet, one Internet Gateway, one security group with HTTP only, one EC2 instance, and the pre-provisioned `LabInstanceProfile` instead of self-made IAM users.

## 4. Flask and PostgreSQL local implementation

The application was a Flask 3 app factory with SQLAlchemy 2 models and Alembic migrations:

| Area | Implementation at the checkpoint |
|---|---|
| Auth | PBKDF2-SHA256 password hashes, Flask-Login sessions, Flask-WTF CSRF tokens |
| Models | `users`, `servers`, `booking_requests`, `booking_status_events`, `usage_logs`, `attachments` |
| Booking | UTC start and end validation, maintenance server blocked, status history |
| Conflict control | `btree_gist` exclusion constraint `ex_booking_no_approved_overlap` |
| Attachments | Optional file, `.pdf .txt .csv .png .jpg`, 5 MiB limit, storage adapter (local or S3) |
| Migration | Alembic revision `2b0258b11c6b` (initial schema, 6 tables) |

The exclusion constraint is the important design point. Two administrators can press *approve* at the same moment; PostgreSQL still accepts exactly one overlapping approved booking, because the rule lives in the data layer and not in Python code. The checkpoint proved the rule with raw SQL and with a threaded test, not with a claim.

Startup transcript (`evidence/compose_startup_and_seed.txt`):

```text
Running upgrade  -> 2b0258b11c6b, initial schema
Seeded: admin admin@example.edu, student alice@…, student bob@…, student carla@…,
        server lab-cpu-01 … lab-arm-01
{"status":"ok"}      # /healthz from the host
200                  # /login
```

Seeding was idempotent: a second run reported "nothing new (already present)".

## 5. Dockerfile and Docker Compose

**`Dockerfile` (student-authored, two stages).** Stage 1 installs `requirements.txt` into a virtual environment on `python:3.12-slim`. Stage 2 copies only that environment, adds `curl` for the health check, creates `portal` (`uid=10001`), copies the code with `--chown`, drops to `USER portal`, and starts Gunicorn on port 80.

**`Dockerfile.baseline`.** A single-stage image that runs as root with the Flask development server. It exists only to make the comparison measured instead of asserted.

**`compose.yaml`.** Two services on bridge network `portal-net`:

| Setting | `web` | `db` |
|---|---|---|
| Image | built from `Dockerfile` | `postgres:16-alpine` |
| Port | `${WEB_PORT:-80}:80` | `5432/tcp`, **not published** |
| Health check | `curl -fsS http://localhost/healthz` | `pg_isready -U portal` |
| Start order | waits for `db` `service_healthy` | first |
| Restart | `unless-stopped` | `unless-stopped` |
| Data | — | named volume `portal-db-data` |

**`.dockerignore`** keeps state and secrets out of the build context: `.git/`, `.env`, `.aws/`, `*.pem`, `*.key`, `*.tfstate*`, `*.tfvars*`, `.terraform/`, `__pycache__/`, `tests/`, `docs/`.

**`.env.example`** lists every variable with a placeholder. No real value is in the repository.

## 6. Two cooperating containers — measured evidence

Transcript `evidence/t2_container_cooperation.txt`, 3 December 2026:

```text
cloud-portal-db-1    postgres:16-alpine         Up (healthy)   5432/tcp
cloud-portal-web-1   cloud-portal-web:latest    Up (healthy)   0.0.0.0:8080->80/tcp
web: healthy  db: healthy
ALLOWED PATH 1: web -> db:5432 over compose network   reachable: ('172.20.0.2', 5432)
BLOCKED PATH 1: db port NOT published
BLOCKED PATH 2: anonymous -> /admin/dashboard   -> 302 /login
ALLOWED PATH 2: browser -> app on published port   GET /login -> 200
```

The same transcript shows both Gunicorn workers starting (`pid: 8`, `pid: 9`). Cooperation, health state, one allowed network path and two blocked paths are therefore proven locally, without AWS.

**Persistence after recreation** (`evidence/t3_persistence_recreation.txt`): a sentinel row was written, both containers were stopped and removed, Compose recreated them, and the sentinel row was still present in the database. The named volume `cloud-portal_portal-db-data` was the only storage used.

## 7. Main workflow and vertical slice

The checkpoint slice was a full student request that reaches the database and comes back as a decision:

1. Student logs in and opens `/student/servers`.
2. Student submits a UTC window for `lab-cpu-01`.
3. The request row is created with status `pending`, plus one status-history event.
4. Administrator opens `/admin/bookings` and approves it.
5. The row becomes `approved`, a `usage_logs` row is written, and the student sees the new status.
6. An overlapping second request is refused by PostgreSQL (error `23P01`), not by the interface.

The slice is recorded in three local transcripts: `evidence/t1_http_workflow.txt` (HTTP status codes per step), `evidence/t1_booking_and_approval.txt` (booking and approval actions) and `evidence/t1_db_state.txt` (row state after each step). Raw SQL probes against the same schema are in `evidence/db_schema_psql.txt`.

**The `xargs` error in `t1_booking_and_approval.txt`.** Steps 3 and 6 of that transcript print `xargs: unmatched double quote`. Only the text-extraction step failed: the script piped an HTML page into `xargs` to print a status label, and a double quote inside the page broke the `xargs` quoting. The booking workflow itself succeeded: step 2 shows `POST booking -> 302`, step 5 shows `POST approve -> 302`, and `evidence/t1_db_state.txt` shows the committed `approved` row with its two status events. `evidence/t1_http_workflow.txt` independently reports `E2E CHECK: ALL STEPS PASSED`. The original transcript is kept unchanged, and this report does not claim that the failed display command succeeded.

## 8. EC2 and VPC setup evidence available at the checkpoint

The network and the instance existed before the checkpoint report was assembled. The evidence is read-only AWS CLI output:

| Item | Recorded value | File |
|---|---|---|
| Instance | `i-0bc74fff2cdfe0f17`, `t3.medium`, `us-east-1a`, state `running` | `evidence/aws/r1_ec2_instance.txt` |
| Image | Amazon Linux 2023. **The checkpoint transcript does not record an AMI ID.** A later read of the same instance (14 December 2026) reports `ami-03131b864b200af53`, `al2023-ami-2023.12.20261204.0`. That later read is not checkpoint evidence, so the checkpoint AMI ID is marked **not verified** | `evidence/aws/r1_ec2_instance.txt`; later read only |
| Private IP | `10.0.1.203` | same |
| Public IP | `35.171.191.160` (ephemeral, 7 December 2026) | same |
| Instance profile | `LabInstanceProfile` | same |
| IMDS | `HttpTokens=required`, `HopLimit=2` | same |
| Subnet | `subnet-001a90f152e47de76` (`10.0.1.0/24`) | same |
| Security group | `sg-0e0be26c2d2df33f1` (`portal-web`), inbound TCP 80 only, no 22, no 5432 | `evidence/aws/r2_security_group.json` |
| Route tables | three records: public `0.0.0.0/0 -> igw`; private `10.0.0.0/16 -> local` only; main table `10.0.0.0/16 -> local` only | `evidence/aws/r2_route_tables.json` |
| Instance status | `SystemStatus=ok`, `InstanceStatus=ok` | `evidence/aws/r8_ec2_status.json` |

**Route-table count.** The saved JSON holds **three** route-table records. Two are the designed tables, each associated with one subnet: the public table `rtb-0445063f4cd58684b` (local route plus `0.0.0.0/0` to `igw-0a1e2d18ee146a25a`) and the private table `rtb-053626ae3d2d124b9` (local route only). The third is the VPC **main route table** `rtb-0d2775c1e0f2101ee`, created automatically with the VPC: it carries the `10.0.0.0/16 -> local` route only, has no name tag, and its `Main` association belongs to the VPC rather than to a designed subnet. No NAT route exists in any table.

**Deviation from the proposal.** The Milestone A proposal (5 December 2026) allowed SSH (TCP 22, team IP only). The deployed security group allows TCP 80 only; administration is through SSM Session Manager. Terraform is an optional extension that was not in the proposal; instructor approval is not recorded in this package.

**Historical sequence.** Proposal → application development → Docker and Compose → local testing → AWS network and compute → application deployment on EC2 → validation. The AWS infrastructure was created before the application ran on EC2, and the Docker deployment **on** EC2 came later (see the Milestone C report, section 6). This report does not claim that the live deployment existed at checkpoint time.

## 9. Local tests and actual results

| Test | Result | Evidence |
|---|---|---|
| Docker image comparison, two builds from one code base | baseline `306 MB` (root, dev server) vs optimized `330 MB` (non-root, Gunicorn, `curl`); build context `160.28 kB` baseline and `4.95 kB` optimized | `evidence/docker_measured_comparison.txt` |
| Non-root runtime user | `uid=10001(portal)` | `evidence/docker_quality_and_observability.txt` |
| Compose configuration | `config --quiet` exit 0; the EC2 override fails on purpose when `PGDATA_HOST_BIND` is unset | `evidence/static_checks.md` |
| Container cooperation | both `healthy`, `web -> db:5432` reachable, `5432` unpublished | `evidence/t2_container_cooperation.txt` |
| Persistence after container deletion | sentinel row survived | `evidence/t3_persistence_recreation.txt` |
| Booking workflow and approval | passed, with 403 for a student on admin URLs | `evidence/t1_http_workflow.txt` |
| pytest suite at the checkpoint | **64 passed, 0 failed, 0 skipped** in 44.82 s (5 December 2026) | `evidence/local_tests_2026-12-05.md` |

The image comparison is reported as measured: **the optimized image is 24 MB larger than the baseline**, and its clean build was slower on 3 December 2026 (48.9 s against 39.8 s). The team accepted that cost for two real improvements: non-root execution and Gunicorn instead of the Flask development server. Both images use the same `python:3.12-slim` base. The report does not claim a size win that was not observed.

The 64-test figure is **REPORTED** from the 5 December transcript summary. The raw transcript file was later overwritten by the Phase 2 run of 85 tests, which is kept in the Milestone C package. The later suite is not evidence for the checkpoint.

### 9.1 T1–T8 checkpoint test records

This section lists each test in the T1–T8 set. A field with no recorded evidence for the checkpoint window (3–8 December 2026) is marked **NOT VERIFIED**. Later Milestone C records are not included in this checkpoint report.

**T1 — Reachability and workflow**

- **Goal:** reach the local application and complete a student-to-admin booking workflow.
- **Steps:** check `/healthz`; student login; student creates a booking; admin login and approves; student calls an admin URL; a second student reads the first student's booking; query the database rows.
- **Expected result:** `/healthz` returns `{"status":"ok"}`; login, booking and approval return HTTP 302; student admin access returns 403; other student access returns 404; an approved booking row and its status events are stored.
- **Actual result:** `/healthz` returned `{"status":"ok"}`; login, booking POST and approval POST returned 302; student `GET /admin/dashboard` returned 403; other student `GET /student/bookings/1` returned 404; the database held one approved row with two status events. Steps 3 and 6 of `t1_booking_and_approval.txt` showed an `xargs` display error, not a workflow failure (see §7).
- **Status:** PASS.
- **Date:** 3 December 2026.
- **Evidence reference:** `evidence/t1_http_workflow.txt`, `evidence/t1_booking_and_approval.txt`, `evidence/t1_db_state.txt`.

**T2 — Container cooperation**

- **Goal:** show that the two Compose services cooperate over the internal network.
- **Steps:** run `docker compose ps`; read the web logs; test `web → db:5432`; confirm the database port is not published; request `/admin/dashboard` anonymously; request `/login`.
- **Expected result:** both containers healthy; web reaches `db:5432`; port 5432 has no host mapping; anonymous admin request redirects to login; `/login` returns 200.
- **Actual result:** both containers were `Up (healthy)`; Gunicorn started two workers; `web → db:5432` was reachable at `('172.20.0.2', 5432)`; `5432/tcp` had no published mapping; anonymous `/admin/dashboard` returned 302 to login; `GET /login` returned 200.
- **Status:** PASS.
- **Date:** 3 December 2026.
- **Evidence reference:** `evidence/t2_container_cooperation.txt`.

**T3 — Persistence after container recreation**

- **Goal:** show that data survives container removal and recreation.
- **Steps:** insert a sentinel row; stop and remove both containers while keeping the named volume; recreate the containers; query the sentinel row.
- **Expected result:** the sentinel row is still present after recreation.
- **Actual result:** the sentinel row `persistence-sentinel` with status `available` was present after recreation; the named volume `cloud-portal_portal-db-data` was the storage used.
- **Status:** PASS.
- **Date:** 3 December 2026.
- **Evidence reference:** `evidence/t3_persistence_recreation.txt`.

**T4 — S3 storage protection**

- **Goal:** NOT VERIFIED — no T4 record exists in the checkpoint evidence window.
- **Steps:** NOT VERIFIED.
- **Expected result:** NOT VERIFIED.
- **Actual result:** NOT VERIFIED.
- **Status:** NOT VERIFIED.
- **Date:** NOT VERIFIED.
- **Evidence reference:** none in this package; T4 is recorded later in the Milestone C package, not in this checkpoint report.

**T5 — EBS snapshot and restore**

- **Goal:** NOT VERIFIED — no T5 record exists in the checkpoint evidence window.
- **Steps:** NOT VERIFIED.
- **Expected result:** NOT VERIFIED.
- **Actual result:** NOT VERIFIED.
- **Status:** NOT VERIFIED.
- **Date:** NOT VERIFIED.
- **Evidence reference:** none in this package; T5 is recorded later in the Milestone C package, not in this checkpoint report.

**T6 — Network and IAM security**

- **Goal:** NOT VERIFIED — no T6 test record exists in the checkpoint evidence window. Read-only security-group and route-table JSON files exist in `evidence/aws/`, but they are not a test result.
- **Steps:** NOT VERIFIED.
- **Expected result:** NOT VERIFIED.
- **Actual result:** NOT VERIFIED.
- **Status:** NOT VERIFIED.
- **Date:** NOT VERIFIED.
- **Evidence reference:** none for T6; `evidence/aws/r2_security_group.json` and `evidence/aws/r2_route_tables.json` are configuration records only.

**T7 — AWS CLI automation**

- **Goal:** NOT VERIFIED — no T7 record exists in the checkpoint evidence window.
- **Steps:** NOT VERIFIED.
- **Expected result:** NOT VERIFIED.
- **Actual result:** NOT VERIFIED.
- **Status:** NOT VERIFIED.
- **Date:** NOT VERIFIED.
- **Evidence reference:** none in this package; T7 is recorded later in the Milestone C package, not in this checkpoint report.

**T8 — Operational failure and recovery**

- **Goal:** NOT VERIFIED — no T8 record exists in the checkpoint evidence window.
- **Steps:** NOT VERIFIED.
- **Expected result:** NOT VERIFIED.
- **Actual result:** NOT VERIFIED.
- **Status:** NOT VERIFIED.
- **Date:** NOT VERIFIED.
- **Evidence reference:** none in this package; T8 is recorded later in the Milestone C package, not in this checkpoint report.

## 10. Known risks and Learner Lab restrictions

| Risk or restriction | Effect at the checkpoint | Mitigation |
|---|---|---|
| AWS Academy Learner Lab refuses IAM user, role and policy creation (`iam:CreateUser` → `AccessDenied`) | No custom least-privilege role | Use the pre-provisioned `LabInstanceProfile` / `LabRole`, and document the alternative |
| The JSON of the lab's own managed policies cannot be read (explicit deny; recorded in Milestone C, 14 December 2026) | The exact grants of `LabRole` stay unproven | Record only calls that a transcript proves; ask the instructor in writing |
| EC2 public IPv4 is ephemeral | The demo address changes after every stop and start | Re-read the address before each demonstration |
| HTTP only (`:80`), no TLS certificate | Credentials travel in clear text inside the lab network | Stated as a limitation; TLS is a future task |
| Single EC2 host, single Availability Zone | An instance failure stops the portal | EBS snapshots plus a `pg_dump` file, both proven later |
| Docker Desktop on Windows for local work | Sizes and timings differ from Linux on EC2 | Every EC2 number is reported separately |
| Phase 2 work was not part of this checkpoint | Later features could be mistaken for checkpoint scope | Phase 2 is excluded from this report and kept in Milestone C |

## 11. Checkpoint position

At the end of the checkpoint the project could show:

- a working two-container application on one laptop;
- a measured Docker comparison, with the honest result;
- one complete student-to-admin workflow with database proof;
- a correct VPC, security group and running EC2 instance;
- a documented IAM alternative for the lab;
- a short, date-stamped list of what remained.

What remained after the checkpoint: deploy the containers to EC2, move the database to EBS, harden and use S3 for attachments, add administrator student management, and run the T1–T8 validation set. All of that is recorded in the Milestone C package. No formal acceptance of this checkpoint is claimed.

---

## Appendix — files in this package

| Path | Purpose |
|---|---|
| `MILESTONE_B_REPORT.md` / `.pdf` | This report (one authoritative copy) |
| `README.md` | Package index, status and rebuild steps |
| `../..//` | Application, migrations and Docker files as they are in the repository |
| `evidence/` | 11 local transcripts (Docker, tests, workflow) |
| `evidence/aws/` | 4 read-only AWS output files (EC2, route tables, security group, status) |

**Evidence count.** The package holds **15 evidence files**: 11 in `evidence/` and 4 in `evidence/aws/`. That is the counting rule: every stored output file in the two evidence folders counts once. An earlier draft said 13; the recounted inventory is 15.
