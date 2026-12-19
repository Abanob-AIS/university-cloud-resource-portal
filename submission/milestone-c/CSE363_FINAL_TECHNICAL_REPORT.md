# University Cloud Resource Management Portal — Final Technical Report

**Course:** CSE363 Cloud Computing · **Institution:** Alamein International University
**Team:** 7 students (revised team list, Milestone A proposal, 5 December 2026)
**AWS region:** `us-east-1` · AWS Academy Learner Lab
**Document version:** `Milestone C report, revision 8 — 16 December 2026`
**Companion files:** `CONTRIBUTION_LOG.md`, `AI_ASSISTANCE_DECLARATION.md`, `COST_ESTIMATE.md`, `FINAL_CHECKLIST.md`, `MANUAL_VERIFICATION_GUIDE.md`

> **Status: `TECHNICAL CONTENT COMPLETE — SIGNATURES AND SUBMISSION DETAILS NOT YET COMPLETED`.**
>
> | Item | State |
> |---|---|
> | Technical implementation | complete and deployed (Phase 1 and Phase 2) |
> | Stored evidence | complete for T1–T8; final verification run added 16 December 2026 (Appendix B) |
> | Future-start booking validation | implemented and tested (14 December 2026) |
> | R3 (IAM) | **met through the brief alternative** — pre-provisioned `LabRole`, keyless IMDSv2, denied `iam:CreateUser`; limitation: role broader than least privilege (Appendix C) |
> | Operator screenshot, `GetPolicy` / `ListPolicyVersions` denied | supplied by the owner, sanitised, included |
> | EC2 `LabRole` denial transcript | recorded as text in `evidence/aws/r3_labrole_policy.txt` |
> | Final verification run (16 December 2026) | clean-clone local run, HTTP/DB checks and read-only AWS checks; `scripts/aws_checks.sh` run (7 checks, 3 services, all succeeded; caller identity local operator `voclabs` session); redacted copies in `evidence/final_2026-12-16/` (Appendix B) |
> | Team signatures | **pending** — each member signs the printed contribution log by hand |
> | Written instructor confirmation on the R3 role-breadth limitation | **pending** (R3 is met through the brief alternative) |
> | Written instructor confirmation of the seven-member roster (the instructor added the seventh member) | **pending — written confirmation: to be attached** |
> | Actual submission date | blank until submission |
>
> No new implementation phase is needed. The open items are human sign-off, not technical work.

---

## Executive summary

The portal is a containerised web application for simulated university laboratory bookings. Students see a list of lab servers, ask for a future UTC time window, attach an optional file, and follow the decision. Administrators manage servers, approve or reject requests without double booking, create student accounts, force a password change on first login, and read student activity statistics.

The stack is Python 3.12, Flask 3, Gunicorn, SQLAlchemy 2, Alembic and PostgreSQL 16 in two Docker Compose services. It runs on one Amazon EC2 `t3.medium` instance in a custom VPC in `us-east-1`. PostgreSQL data lives on an encrypted 10 GiB `gp3` EBS volume. Attachments live in a private, versioned S3 bucket and are read through 300-second presigned URLs. The instance uses the pre-provisioned `LabInstanceProfile` / `LabRole`, so no access key is stored in code, environment files or images.

Work was done in two phases. Phase 1 built the portal, the containers, the AWS network, EBS persistence and S3 attachments, and proved the base requirements. Phase 2 added administrator student management, the first-login password change and student activity reporting, and deployed it live.

**Verification state.** The local suite passes 89 tests with 0 failures and 0 skips (14 December 2026; the 13 December run passed 85). A clean clone re-ran the suite on 16 December 2026: 89 passed in 69.97 s (`evidence/final_2026-12-16/`). The Compose end-to-end script passed 7/7, the Phase 2 management-flow script passed 10/10, and the earlier Compose end-to-end run of 10 December 2026 passed 9/9. Live T1–T8 validation is recorded. R3 (IAM) is **met through the alternative written in the brief**: the pre-provisioned `LabInstanceProfile`/`LabRole` is used, and `iam:CreateUser` is denied. The limitation is that `LabRole` has seven managed policies, including EKS and ECR policies the application does not use, so it is broader than least privilege; the JSON of its three customer-managed policies remains unreadable.

---

## 1. Introduction and problem statement

### 1.1 The problem

A university laboratory has a small, shared pool of machines: CPU nodes, a GPU node, a memory-heavy node, an ARM node and one maintenance node. Students ask for them by message, by paper list or by spreadsheet. Three failures follow: two students receive the same machine for the same hour, maintenance state is unknown at booking time, and nobody can say which student accounts are actually used.

### 1.2 Scope of this project

The project delivers a booking and inventory system, not a cloud provisioning system. The machine records in the database (`lab-cpu-01`, `lab-cpu-02`, `lab-gpu-01`, `lab-mem-01`, `lab-legacy-01`, `lab-arm-01`) are **simulated inventory rows**. The portal does not start, stop or create EC2 instances for students. The AWS work is the hosting platform for the portal itself: network, compute, storage, identity and automation.

### 1.3 Objectives

1. Model users, servers, bookings, status history, usage logs and attachments in PostgreSQL.
2. Prevent overlapping approved bookings at the data layer, not in the browser.
3. Package the application in a student-authored Docker image and a Compose stack.
4. Deploy to EC2 in a custom VPC with a minimal inbound rule set.
5. Keep database files on EBS and attachments in private S3.
6. Automate the checks with the AWS CLI so they repeat.
7. Validate with tests T1–T8 and keep the transcripts.

---

## 2. Users and system workflows

### 2.1 Users

| Actor | Role source | What the actor can do |
|---|---|---|
| Anonymous | none | Landing page, login page, `/healthz`. Everything else redirects to `/login` with 302 |
| Student | `users.role = 'student'` | Browse servers, create a request, attach a file, read status history, cancel a request |
| Administrator | `users.role = 'admin'` | Server CRUD, booking queue with filters, approve or reject, create and deactivate students, activity reports |

The application roles are rows in a database table, enforced by `@admin_required` and `@student_required` on the server side, plus ownership checks in `app/student/routes.py`. A student who calls an admin URL receives 403, even with a valid session. These roles have no relation to AWS IAM.

### 2.2 Student workflow

1. Log in. An admin-created account has `must_change_password = true`; a global `before_request` guard sends it to `/change-password` and blocks every other portal URL.
2. Choose a server. The maintenance node shows a maintenance state and refuses the request form.
3. Enter a start and an end in UTC. The service rejects a start earlier than the current UTC time, an end that is not later than the start, an empty purpose, a maintenance server, and a window that collides with an approved booking. The comparison is timezone-aware UTC; a start equal to the current UTC instant is accepted. The rule is implemented in `app/services/booking_service.py` and covered by `tests/test_booking.py`.
4. Optionally attach one file: `.pdf`, `.txt`, `.csv`, `.png` or `.jpg`, maximum 5 MiB.
5. Read the status history. Cancel while the request is pending or approved.

### 2.3 Administrator workflow

1. Read the dashboard: system counts and eight SQL-aggregated student activity metrics (total, active, inactive, who booked, never booked, with pending, with approved, with rejected).
2. Filter the queue by status, student, server and UTC date range.
3. Approve or reject. Approval writes a status event and a usage log. An overlapping approval fails with a friendly message, because PostgreSQL raises an exclusion violation.
4. Create a student on `/admin/users`. The server forces `role='student'`, normalises the e-mail for duplicate checks, and shows a random 16-character temporary password exactly once. Only the PBKDF2-SHA256 hash is stored.
5. Deactivate or reactivate. An inactive account gets 403 at login, loses its active sessions, and keeps its bookings, usage logs and attachments.

---

## 3. Actual AWS architecture and data flow

![Deployed AWS architecture](architecture/aws_deployed_architecture.png)

*Editable Mermaid source: `architecture/aws_deployed_architecture.mmd` · vector: `architecture/aws_deployed_architecture.svg` · text: `architecture/ARCHITECTURE_OVERVIEW.md`. The figure shows the two designed route tables. The VPC also has one automatically created main table, so the recorded evidence holds three route-table records in total (section 6.1).*

### 3.1 Components, as deployed

| Layer | Component | Configuration |
|---|---|---|
| Network | VPC `10.0.0.0/16` | DNS support and hostnames enabled |
| Network | Public subnet `10.0.1.0/24`, `us-east-1a` | Auto-assign public IPv4; associated with the public route table `rtb-0445063f4cd58684b`; route `0.0.0.0/0 → Internet Gateway` |
| Network | Private subnet `10.0.2.0/24`, `us-east-1a` | Associated with the private route table `rtb-053626ae3d2d124b9`; route `10.0.0.0/16 → local` only; **intentionally empty**; no NAT Gateway |
| Network | Main route table `rtb-0d2775c1e0f2101ee` | Created automatically with the VPC; `10.0.0.0/16 → local` only; no name tag; not associated with either designed subnet |
| Security | Security group `portal-web` | One inbound rule: TCP 80 from `0.0.0.0/0`. Egress: all |
| Compute | EC2 `t3.medium` | Amazon Linux 2023, 2 vCPU, 3835 MiB RAM, IMDSv2 required, hop limit 2 |
| Identity | `LabInstanceProfile` → `LabRole` | Keyless temporary credentials through IMDSv2 |
| Storage | Root EBS `8 GiB gp3` | Encrypted, delete on termination |
| Storage | Data EBS `10 GiB gp3` | Encrypted, `DeleteOnTermination=false`, mount `/mnt/ebs-pgdata` |
| Storage | S3 bucket | Private, versioning on, AES256 default, Public Access Block 4/4 |
| Operations | AWS Systems Manager | Session Manager and Run Command over HTTPS 443; no SSH |

### 3.2 Data paths

1. **Inbound HTTP.** Browser → Internet Gateway → public route table `rtb-0445063f4cd58684b` → security group (TCP 80) → `cloud-portal-web-1` on host port 80.
2. **Application to database.** `cloud-portal-web-1` → `db:5432` over the Compose bridge `portal-net`. Port 5432 is not published on the host and has no security group rule. An external probe returns `False`.
3. **Database to disk.** `cloud-portal-db-1` writes to `/var/lib/postgresql/data`, which is a bind mount of `/mnt/ebs-pgdata/pgdata` on the EBS volume.
4. **Attachments.** `boto3` (no credential argument) → IMDSv2 → `LabRole` → `PutObject` to the private bucket. A download is a locally signed 300-second presigned GET; anonymous URL access returns 403.
5. **Administration.** Operator → SSM Session Manager or Run Command → instance. TCP 22 is closed at the security group, and an external probe returns `False`.
6. **Backup.** EBS snapshot of the data volume, plus a logical `pg_dump` file written to the same volume under `/mnt/ebs-pgdata/backups/`.

### 3.3 Deliberate design limits

The private subnet exists and is correct, but it hosts nothing. A database tier inside it would need a NAT Gateway or VPC endpoints for image pulls and SSM, at roughly USD 32 per month for the gateway alone. The single-EC2 MVP keeps both containers on one host and keeps the cost near zero. The report states this as a choice, not as an omission.

---

## 4. Flask and PostgreSQL implementation

### 4.1 Code layout

```text
app/__init__.py        app factory, extensions, request guards, error handlers
app/models/            user, server, booking, status_event, usage_log, attachment
app/services/          booking_service, server_service, user_service, s3_service
app/auth/              login, logout, change-password
app/student/           server list, booking form, booking detail, cancel
app/admin/             dashboard, bookings, servers, users, user detail
migrations/versions/   2b0258b11c6b (initial schema), 9c4d1e7a3b2f (Phase 2 flags)
tests/                 89 pytest tests
```

### 4.2 Schema

Six tables: `users`, `servers`, `booking_requests`, `booking_status_events`, `usage_logs`, `attachments`. Alembic revision `2b0258b11c6b` created them. Revision `9c4d1e7a3b2f` added `users.is_active` and `users.must_change_password`. The live database reports version `9c4d1e7a3b2f`, which matches the expected head.

PostgreSQL 16.16 runs with extension `btree_gist` 1.7 and this constraint:

```sql
ALTER TABLE booking_requests
  ADD CONSTRAINT ex_booking_no_approved_overlap
  EXCLUDE USING gist (
    server_id WITH =,
    tstzrange(start_time, end_time, '[)') WITH &&
  ) WHERE (status = 'approved');
```

`[)` makes adjacent windows legal: 09:00–12:00 and 12:00–15:00 do not collide. Raw SQL probes in `evidence/db_schema_psql.txt` show an overlapping insert rejected with `23P01`, two overlapping pending rows accepted, an update to `approved` onto a taken window rejected, and the same window on a different server accepted.

### 4.3 Security inside the application

- Passwords: PBKDF2-SHA256 with per-user salt, verified through Werkzeug helpers.
- Sessions: Flask-Login, signed cookie, `SESSION_COOKIE_SECURE=0` because the endpoint is HTTP only.
- CSRF: Flask-WTF on every form; a missing token returns 400.
- Uploads: extension allow-list, 5 MiB limit, random UUID object name, metadata row committed after the object is stored, object deleted if the commit fails.
- Templates: auto-escaping on; no raw HTML from user input.
- Booking start time: a new request is rejected when `start_time` is earlier than the current UTC time; the comparison is timezone-aware and the boundary is `start_time >= now`.

### 4.4 Phase 2 additions

| Feature | Route | Note |
|---|---|---|
| Student list and detail | `/admin/users`, `/admin/users/<id>` | Admin only; eight activity metrics per row |
| Create student | `POST /admin/users` | Random 16-character temporary password, shown once, hash stored |
| Forced password change | `/change-password` | Global guard; minimum 8 characters with a letter and a digit |
| Activate / deactivate | `POST /admin/users/<id>/status` | 403 at login, session eviction, history preserved |
| Activity reporting | `/admin/users?filter=…` | One SQL query per classification |

---

## 5. Docker and Compose

### 5.1 Image design

`Dockerfile` has two stages on `python:3.12-slim`. The builder installs `requirements.txt` into `/opt/venv`. The runtime stage installs `curl` for the health check, creates `portal` with `uid=10001`, copies the code with `--chown`, sets `USER portal`, and starts:

```text
gunicorn --bind 0.0.0.0:${PORT:-80} --workers 2 --timeout 60 run:app
```

The two improvements over the baseline are non-root execution (`uid=10001`) and Gunicorn instead of the Flask development server. `Dockerfile.baseline` is the single-stage root image with the Flask development server, kept only for the measured comparison.

### 5.2 Compose stack

`compose.yaml` defines `web` and `db` on bridge network `portal-net`:

| Setting | `web` | `db` |
|---|---|---|
| Image | `cloud-portal-web:latest` (built) | `postgres:16-alpine` |
| Ports | `${WEB_PORT:-80}:80` | none published |
| Health check | `curl -fsS http://localhost/healthz` (15 s, 5 retries, 20 s start) | `pg_isready` (10 s, 5 retries) |
| Depends on | `db: condition: service_healthy` | — |
| Restart | `unless-stopped` | `unless-stopped` |
| Storage | — | `portal-db-data` volume, or EBS bind mount on EC2 |

`compose.ec2.yaml` replaces the named volume with `${PGDATA_HOST_BIND}:/var/lib/postgresql/data`, so production uses EBS and a laptop uses a Docker volume with the same images.

`scripts/check_ebs_mount.sh` runs before any start on EC2 and refuses to continue when the EBS volume is not mounted, so PostgreSQL cannot silently create a new database on the root disk.

### 5.3 Measured results

| Measurement | Date | Value |
|---|---|---|
| Baseline image (root, dev server) | 3 Dec 2026 | **306 MB** |
| Optimized image (non-root, Gunicorn, `curl`) | 3 Dec 2026 | **330 MB** (+24 MB) |
| Clean build time | 3 Dec 2026 | baseline 39.8 s, optimized **48.9 s** |
| Build context before `.dockerignore` hardening | 10 Dec 2026 | 719.34 MB |
| Build context after hardening | 10 Dec 2026 | **16.05 kB** |
| Rebuild after a one-line code change, median of 3 runs | 14 Dec 2026 | baseline **3.19 s**, optimized **2.99 s** |
| Phase 2 image on EC2 | 12 Dec 2026 | **215 MB** |
| Phase 1 image on EC2 | 7 Dec 2026 | 934 MB |

The optimized image is **larger** than the baseline (330 MB against 306 MB, +24 MB) and its clean build was **slower** on 3 December 2026 (48.9 s against 39.8 s; `evidence/docker_measured_comparison.txt`). The team kept it for non-root execution (`uid=10001`) and Gunicorn instead of the Flask development server. The hardened `.dockerignore` cut the build context from 719.34 MB to 16.05 kB on 10 December 2026 by keeping Terraform state and provider binaries out (`evidence/phase2_docker_e2e.txt`); the earlier checkpoint build of 3 December transferred 160.28 kB for the baseline and 4.95 kB for the optimized image (`evidence/docker_measured_comparison.txt` in Milestone B). On 14 December 2026 one comment line in `run.py` was changed and each image was rebuilt three times on a warm cache: median 3.19 s for the baseline and 2.99 s for the optimized image (`evidence/docker_rebuild_timing_2026-12-14.txt`). The report states these trade-offs instead of claiming a size reduction that was not measured.

---

## 6. EC2, VPC, IAM, EBS, S3 and the AWS CLI

### 6.1 EC2 and the network (R1, R2)

`i-0bc74fff2cdfe0f17` is `running` in `us-east-1a` on `t3.medium`, private address `10.0.1.203`, root volume `vol-0daae1de79e5263a8`. Status checks are `ok/ok/ok`. IMDSv2 is required with hop limit 2, and an unauthenticated IMDSv1 request returns 401.

Read-only inspection on 14 December 2026 confirmed: one VPC, both subnets, the Internet Gateway, and no NAT Gateway, no VPC endpoint and no Elastic IP. The security group has exactly one inbound rule, TCP 80. External probes returned 200 on port 80, and failed on 22 and 5432.

**Route tables: three records.** The saved evidence (`evidence/aws/r2_route_tables.json`, re-read on 14 December 2026) holds three route-table records:

| Record | Route table | Routes | Association |
|---|---|---|---|
| Custom public table | `rtb-0445063f4cd58684b` | `10.0.0.0/16 → local`, `0.0.0.0/0 → igw-0a1e2d18ee146a25a` | `subnet-001a90f152e47de76` (public) |
| Custom private table | `rtb-053626ae3d2d124b9` | `10.0.0.0/16 → local` only | `subnet-074f5bef179373bbb` (private) |
| VPC main table | `rtb-0d2775c1e0f2101ee` | `10.0.0.0/16 → local` only | `Main: true`, at VPC level, no subnet of its own |

So two tables are explicitly associated with the two designed subnets, and the third is the automatic main table that AWS creates with every VPC. The main table has no name tag and no routes beyond the local route. No table has a NAT route, because no NAT Gateway exists.

The public IPv4 is ephemeral. It was `35.171.191.160` on 7 December, `54.89.0.214` on 12 December, `54.198.188.120` on 14 December and `18.209.106.111` on 16 December 2026. Every demonstration must re-read it.

A read-only AWS CLI check on 16 December 2026 (`evidence/final_2026-12-16/aws_checks_2026-12-16_redacted.txt`) returned the instance as `running`, `t3.medium`, `us-east-1a`, with `LabInstanceProfile` attached and status checks `ok`/`ok`. The caller identity in that output is the local operator's `voclabs` assumed-role session, not the EC2 `LabRole`.

**Launch date: unresolved.** The audit of 14 December 2026 records `LaunchTime = 2026-12-14T11:20:34Z` for `i-0bc74fff2cdfe0f17`, with `uptime` of about 21 minutes at 11:41Z. Other records place the deployment on 7 December 2026 (snapshot `snap-0a90528735b7dc78b` started that day, and the Terraform refresh output shows the same instance already existing). An EC2 stop and start does not change `LaunchTime`, so the two records conflict. This report therefore keeps the recorded field value above and **marks the exact launch date as unresolved**; it asserts neither date as the launch date. A read-only check on 16 December 2026 reported public IP `18.209.106.111` and `LaunchTime = 2026-12-16T11:00:33Z` (`evidence/final_2026-12-16/powershell_2026-12-16_redacted.txt`); the launch date stays unresolved.

### 6.2 IAM (R3)

Two identity layers exist and they are different things:

| Layer | What it is | Evidence |
|---|---|---|
| AWS IAM | `LabInstanceProfile` attached to the instance; it contains `LabRole` | `iam:GetInstanceProfile` output, `evidence/aws/r3_labrole_policy.txt` |
| Application roles | `admin` and `student` rows in `users.role`, enforced by Flask decorators | `tests/test_authorization.py`, `tests/test_student_management.py` |

The AWS identity facts, captured read-only on 14 December 2026:

- `LabRole` exists with a trust policy for `sts:AssumeRole` and 52 service principals including `ec2.amazonaws.com`.
- `iam:ListRolePolicies` returns an empty list: **zero inline policies**.
- `iam:ListAttachedRolePolicies` returns **seven** managed policies: three customer-managed `VocLabPolicy1/2/3` and four AWS-managed policies (`AmazonSSMManagedInstanceCore`, `AmazonEKSClusterPolicy`, `AmazonEC2ContainerRegistryReadOnly`, `AmazonEKSWorkerNodePolicy`).
- `iam:CreateUser` is refused with `AccessDenied`, so no custom least-privilege role can be built.
- `iam:GetPolicy` and `iam:ListPolicyVersions` on the VocLab policies are refused with an **explicit deny**, from two different principals (below).
- The same call on the AWS-managed `AmazonSSMManagedInstanceCore` policy **succeeds**. The refusal is therefore specific to the lab's customer-managed policies, not a broken credential or a broken CLI.

**IAM permission matrix.** The matrix separates the three principals. A code reference proves that an action is required by the application; it does not by itself prove that AWS allowed it. `Allowed` appears only where a stored transcript shows the call succeeding and identifies the principal. The bucket name is shown as `<S3_BUCKET_NAME>`; the actual value is in the private evidence.

| Principal | Required action | Resource scope | Purpose | Observed result | Evidence |
|---|---|---|---|---|---|
| **A. EC2 workload** (`LabInstanceProfile` → `LabRole`, IMDSv2) | `s3:PutObject` | `arn:aws:s3:::<S3_BUCKET_NAME>/attachments/*` | Store a booking attachment | Live upload succeeded in the T1 end-to-end run. The transcript does not print the caller ARN, so this row is not marked `Allowed`; role attribution comes from the EC2 deployment context. | `evidence/aws/t1_live_e2e_and_s3_upload.txt`; role identity in `evidence/aws/r3_labrole_policy.txt` §7 |
| A | `s3:GetObject` | `arn:aws:s3:::<S3_BUCKET_NAME>/attachments/*` | Stream an attachment and serve a presigned GET | Live download and presigned GET returned 200 in T1/T4. The T4 transcript does not print the caller ARN, so this row is not marked `Allowed`. | `evidence/aws/t1_live_e2e_and_s3_upload.txt`, `evidence/aws/t4_live_s3_presign_expiry.txt` |
| A | `s3:DeleteObject` | `arn:aws:s3:::<S3_BUCKET_NAME>/attachments/*` | Best-effort cleanup when the database commit fails | Required by application; direct permission result not independently captured. The unit test uses a mocked `boto3` client. | `app/services/s3_service.py`; `tests/test_storage_s3.py` |
| A | `s3:ListBucket` | `arn:aws:s3:::<S3_BUCKET_NAME>` | Bucket-level listing | Not required by the running application. Listing is performed only by the read-only operations script under principal B. On 16 December 2026 `aws s3 ls` from the instance was ALLOWED. | `app/services/s3_service.py`; `scripts/aws_checks.sh`; `evidence/final_2026-12-16/session_manager_2026-12-16_redacted.txt` |
| A | `iam:ListUsers`, `iam:ListRoles`, `iam:ListAttachedRolePolicies` | `arn:aws:iam::<AWS_ACCOUNT_ID>:user/*`, `role/*` | Inspect the pre-provisioned role and IAM state from the instance | **Allowed** (16 December 2026). | `evidence/final_2026-12-16/session_manager_2026-12-16_redacted.txt`; `screenshot_151002_redacted.png`; `screenshot_151014_redacted.png` |
| A | `organizations:DescribeOrganization` | `*` | Attempt an organization read | **Denied** — `AccessDeniedException` (16 December 2026). | `evidence/final_2026-12-16/session_manager_2026-12-16_redacted.txt` |
| A | `iam:CreateUser` | `arn:aws:iam::<AWS_ACCOUNT_ID>:user/*` | Attempt to create a custom least-privilege identity | **Denied** — no identity-based policy allows the action (14 December 2026; denied again at 13:07:55 UTC on 16 December 2026). | `evidence/aws/r3_iam_and_system_stats.txt`; `evidence/final_2026-12-16/session_manager_2026-12-16_redacted.txt`; `screenshot_151022_redacted.png` |
| **B. AWS operations scripts** (`scripts/aws_checks.sh`; recorded identity `assumed-role/LabRole/<EC2_INSTANCE_ID>`) | `sts:GetCallerIdentity` | `*` | Resolve the execution identity | Allowed. This is an identity-resolution call, not proof of a broad IAM Allow policy. | `evidence/aws/r7_aws_checks_live_pass.txt` (caller identity header) |
| B | `ec2:DescribeInstances` | `*` (account/Region-scoped describe) | Read instance state and type | Allowed. | `evidence/aws/r7_aws_checks_live_pass.txt` |
| B | `ec2:DescribeInstanceStatus` | `*` (account/Region-scoped describe) | Read system and instance status checks | Allowed. | `evidence/aws/r7_aws_checks_live_pass.txt` |
| B | `ec2:DescribeVolumes` | `*` (account/Region-scoped describe) | Read attached EBS volumes | Allowed. | `evidence/aws/r7_aws_checks_live_pass.txt` |
| B | `ec2:DescribeSnapshots` | `*` (account/Region-scoped describe) | Read project snapshots | Allowed. The filtered result was empty, but the call succeeded. | `evidence/aws/r7_aws_checks_live_pass.txt` |
| B | `s3:ListBucket` (via `aws s3 ls`) | `arn:aws:s3:::<S3_BUCKET_NAME>` | List bucket objects | Allowed. | `evidence/aws/r7_aws_checks_live_pass.txt` |
| B | `s3:GetBucketVersioning` | `arn:aws:s3:::<S3_BUCKET_NAME>` | Read versioning state | Allowed. | `evidence/aws/r7_aws_checks_live_pass.txt` |
| B | `s3:GetPublicAccessBlock` | `arn:aws:s3:::<S3_BUCKET_NAME>` | Read Block Public Access state | Allowed. | `evidence/aws/r7_aws_checks_live_pass.txt` |
| B (backup script, separate from `aws_checks.sh`) | `ec2:CreateSnapshot` | `arn:aws:ec2:<AWS_REGION>:<AWS_ACCOUNT_ID>:volume/<DATA_VOLUME_ID>` | Create the EBS restore point | Snapshot `snap-...` reached `completed` at 100%. The transcript does not print the caller ARN; the script ran on the EC2 host under the `LabRole` execution context. Not marked `Allowed` on principal evidence alone. | `evidence/aws/t5_live_ebs_snapshot_and_restore.txt`; `scripts/backup.sh` |
| **C. Operator AWS CLI** (`--profile default`, `voclabs`) | `sts:GetCallerIdentity` | `*` | Resolve the operator identity | Allowed. Identity-resolution call only. | `evidence/aws/r3_labrole_policy.txt` §1 |
| C | `iam:GetInstanceProfile`, `iam:GetRole`, `iam:ListRolePolicies`, `iam:ListAttachedRolePolicies` | `arn:aws:iam::<AWS_ACCOUNT_ID>:instance-profile/LabInstanceProfile`, `arn:aws:iam::<AWS_ACCOUNT_ID>:role/LabRole` | Inspect the pre-provisioned role | Allowed. | `evidence/aws/r3_labrole_policy.txt` §2–§5 |
| C | `iam:GetPolicy`, `iam:ListPolicyVersions` | `arn:aws:iam::<AWS_ACCOUNT_ID>:policy/<VocLabPolicy1-ARN>` | Read the customer-managed policy document | **Denied** — explicit deny in `Pvoclabs1`. | `evidence/aws/r3_operator_policy_read_denied.png`; `evidence/aws/r3_labrole_policy.txt` §6 |
| C | `iam:GetPolicy` / `iam:GetPolicyVersion` on an AWS-managed policy | `arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore` | Control test | Allowed. The denial is specific to the lab's customer-managed policies. | `evidence/aws/r3_labrole_policy.txt` §8 |
| C | `ec2:DescribeInstances`, `ec2:DescribeInstanceStatus`, `ec2:DescribeVolumes`, `ec2:DescribeSnapshots`, `s3:ListBucket`, `s3:GetBucketVersioning`, `s3:GetPublicAccessBlock` | account / `arn:aws:s3:::<S3_BUCKET_NAME>` | Read-only `scripts/aws_checks.sh` run from the local Git Bash as the `voclabs` operator session (not the EC2 `LabRole`) | **Allowed** (16 Dec 2026). | `evidence/final_2026-12-16/aws_checks_2026-12-16_redacted.txt` |

**Matrix conclusion.** The matrix records required actions and observed results for the three principals. The 16 December 2026 `scripts/aws_checks.sh` run used the local operator's `voclabs` session (principal C), not the EC2 `LabRole` (principal B); it does not prove that the EC2 role executed those calls. On 16 December 2026, from the EC2 instance through `LabRole`, `aws s3 ls`, `aws ec2 describe-instances`, `aws iam list-users`, `aws iam list-roles` and `aws iam list-attached-role-policies` were ALLOWED; `aws organizations describe-organization` returned `AccessDeniedException`, and `aws iam create-user` returned `AccessDenied` at 13:07:55 UTC. The instance can therefore read IAM list metadata. The earlier policy-document read denial stored as the operator screenshot was for the operator account; a 14 December text transcript also records a policy-document denial for the EC2 role. The pre-provisioned role has seven attached policies (three `VocLabPolicy*`, plus SSM, EKS cluster, ECR read-only and EKS worker-node policies) and no inline policies. Its three customer-managed policy documents remain unreadable by explicit deny, so exhaustive least-privilege verification is not claimed.

**Two distinct denied-action evidence sources.** They are different identities, different commands and different files. They are not combined.

**Source A — operator CLI screenshot.** The owner supplied a terminal screenshot of one local session with profile `default`. It shows two commands and two errors:

1. `aws iam get-policy --policy-arn .../VocLabPolicy1...` → `AccessDenied` for `iam:GetPolicy`.
2. `aws iam list-policy-versions --policy-arn .../VocLabPolicy1...` → `AccessDenied` for `iam:ListPolicyVersions`.

Both errors name the assumed-role path `voclabs` (the operator identity) and state an **explicit deny in an identity-based policy**: `Pvoclabs1`. The file is `evidence/aws/r3_operator_policy_read_denied.png`. It is a sanitised copy: the AWS account number, the personal user ARN suffix and both authorization request IDs are hidden; the operation names, `AccessDenied`, the explicit-deny statement and the policy names `VocLabPolicy1` and `Pvoclabs1` stay readable. This is **not** an EC2 `LabRole` session.

**Source B — EC2 `LabRole` text transcript.** The same two calls were run on the instance through Systems Manager, with `LabRole` credentials from IMDSv2. Both returned `AccessDenied` with an explicit deny from the role's own `VocLabPolicy2`. This is recorded only as text in `evidence/aws/r3_labrole_policy.txt`; no screenshot exists for this identity, and none is claimed.

**Consequence.** The matrix above is the permission claim. It marks `Allowed` where a stored transcript shows the call succeeding and identifies the principal. `s3:PutObject` and `s3:GetObject` succeeded in live runs, but those transcripts do not print the caller ARN, so they are not marked `Allowed`; `s3:DeleteObject` was only unit-tested with a mocked client. The JSON of the three VocLab policies was **not** reviewed, and this report does not claim it was. The deny was not bypassed and will not be retried. R3 is **met through the alternative written in the brief**: keyless pre-provisioned `LabInstanceProfile`/`LabRole`, an IAM permission matrix, and a proven denied action (`iam:CreateUser`). The limitation is that the role is broader than least privilege.

**Instructor guidance and what was done.** The project owner reports that the instructor asked the team to retry the alternative written in the project record, and, if the deny persists, to capture it as a screenshot and explain it in the discussion (the written guidance is not stored in this package). The brief permits the pre-provisioned `LabRole`, keyless through IMDSv2, plus a proven denied action. The retry produced the same explicit policy-document deny from both identities. The owner then captured the operator session as a screenshot, which is Source A above. The screenshot is a visual record of the operator denial; it does not expose the unavailable policy JSON. R3 is considered met through the brief alternative, with the recorded limitation that `LabRole` is broader than least privilege. A written instructor confirmation on that limitation is still pending.

### 6.3 EBS (R4)

`vol-003dc4ec99ae8426f` is a 10 GiB encrypted `gp3` volume in `us-east-1a`, attached as `/dev/sdf` and seen by the guest as `/dev/nvme1n1` with an `ext4` file system. `/etc/fstab` mounts it by UUID `b3169249-bced-4bf9-90cd-2ee24d6cbe1a` at `/mnt/ebs-pgdata`. Compose binds `/mnt/ebs-pgdata/pgdata` to `/var/lib/postgresql/data`, and the directory is owned by `70:70`, the `postgres` user inside the container.

The volume survives an instance stop and start, and it survives the deletion and recreation of the containers. Two snapshots are retained: `snap-0dc4ff5953475a71d` (12 December 2026, clean pre-Phase-2 baseline) and `snap-0a90528735b7dc78b` (7 December 2026), both `completed` at 100%.

The read-only AWS CLI check on 16 December 2026 listed the two attached `gp3` volumes (`/dev/xvda` 8 GiB `vol-0daae1de79e5263a8`; `/dev/sdf` 10 GiB `vol-003dc4ec99ae8426f`). Its `tag:Project=CSE363` snapshot filter returned one completed snapshot, `snap-0a90528735b7dc78b` (7 December 2026). The filter does not return the 12 December snapshot, which carries a different `Project` tag value. The output does not show tags and does not prove that only one snapshot exists overall (`evidence/final_2026-12-16/aws_checks_2026-12-16_redacted.txt`).

### 6.4 S3 (R5)

The bucket is private: Public Access Block is `true` on all four settings, versioning is `Enabled`, default encryption is `SSE-AES256`, and there is no bucket policy and no lifecycle rule. Objects are stored under `attachments/<uuid4>.<ext>`. Upload uses `ServerSideEncryption="AES256"`. Download uses a presigned GET with a 300-second lifetime; the application streams the object and checks ownership before it sends bytes.

Live Phase 1 checks: an object with two versions kept both, version 1 was retrievable after version 2 was written, a presigned URL returned 200 at T=0 s and 403 at T=308 s, and an anonymous request returned 403. Phase 2 changed only user-facing routes; the S3 adapter was covered by unit tests with a mocked `boto3` client, and no new live upload was made in Phase 2. The report does not claim one.

The read-only AWS CLI check on 16 December 2026 completed the bucket object listing, returned versioning `Enabled` and Block Public Access all four settings `true`. The listing showed one object, `deployment/university-cloud-resource-portal.zip`, 150,691,987 bytes (about 150.7 MB), with the CLI timestamp `2026-12-06 22:47:11` (time zone not stated). This output does not show the contents of the archive, does not show an attachment upload or download, and does not prove that the bucket has only one object overall; a later part of the 16 December PowerShell transcript also lists the attachment object `attachments/df6c975cfc064bc29610b42afd87427e.pdf` (228,849 bytes).

### 6.5 AWS CLI automation (R7)

`scripts/aws_checks.sh` runs seven commented read-only checks across three services (EC2, EBS, S3) and exits 0. The stored transcript of 7 December 2026 records 7 executed checks, 0 skipped, 3 services and exit 0 (`evidence/aws/r7_aws_checks_live_pass.txt`). A second transcript of 16 December 2026 (`evidence/final_2026-12-16/aws_checks_2026-12-16_redacted.txt`) records AWS CLI v2.43.3, region `us-east-1`, `executed_checks=7, skipped_sections=0, services_checked=3 (EC2 S3 EBS)` and `aws_checks: all executed commands succeeded`. The caller identity in the 16 December output is the local operator's `voclabs` assumed-role session, not the EC2 `LabRole`. The 16 December output does not test ports 22 and 5432, does not show the contents of the S3 archive, does not show an attachment upload or download, and does not test snapshot restore. `scripts/backup.sh` creates a snapshot and waits for completion. `scripts/restore_snapshot.sh` clones a snapshot to a temporary volume. `scripts/cleanup_checklist.sh` inventories EC2, EBS, snapshots and S3 and prints manual teardown steps without deleting anything.

The CLI wins where the work must repeat or where the output must be stored: the same query runs in a script, the result lands in a transcript, and `wait snapshot-completed` needs one line. The console still wins for a quick visual check of routes and subnets, because it needs no session refresh every few hours.

### 6.6 Terraform configuration and what its output proves

`../../infrastructure/terraform/` holds the Terraform **configuration definitions** for the VPC, both subnets, both route tables and their associations, the Internet Gateway, the security group, the EC2 instance, the EBS volume and its attachment, and the S3 bucket. The files describe the intended topology; they do not by themselves prove who created each resource.

`evidence/aws/k_terraform_plan.txt` records `terraform fmt -check -recursive`, `terraform validate` (`Success! The configuration is valid.`) and `terraform plan -no-color -lock=false`. In that output every resource line starts with **Refreshing state**, which means the saved state already held those resources at plan time. The plan then reports only output changes, and it also prints `Objects have changed outside of Terraform` for the public IP (`3.86.47.153` → `35.171.191.160`).

Three conclusions follow. First, the saved output is a **plan and refresh of existing infrastructure**, not a record of a first `apply`. Second, the saved plan therefore is **not proof that Terraform originally created all existing infrastructure**; some resources may have been created in the console and later imported or allowed to drift. Third, both IP addresses in that saved output are **historical**.

The Terraform state file and plan binaries are excluded from this package on purpose. No `terraform apply`, `terraform destroy` or other infrastructure change was run for this report.

---

## 7. Three engineering decisions

**Evidence labels.** **[Measured]** = observed in a stored test or AWS transcript in this package. **[Estimated]** = calculated from public list prices or a stated assumption, not a bill. **[Opinion]** = engineering judgment from the team.

### Decision 1 — PostgreSQL exclusion constraint instead of application-only conflict checks

| Item | Content |
|---|---|
| **Question** | How do we stop two administrators from approving overlapping bookings on the same server at the same moment? |
| **Alternatives** | (a) SQLite file database with a Python conflict query; (b) `SELECT ... FOR UPDATE` row locking on the `servers` row in a transaction, followed by an application overlap check, with no database exclusion constraint; (c) PostgreSQL 16 with `btree_gist` and an `EXCLUDE USING gist` constraint |
| **Criteria** | Correctness under concurrency, half-open interval accuracy, multi-writer behaviour, transactional migrations |
| **Source** | PostgreSQL 16 documentation, *Exclusion Constraints* and *Range Types*: <https://www.postgresql.org/docs/16/ddl-constraints.html#DDL-CONSTRAINTS-EXCLUSION>; PostgreSQL 16 documentation, *Explicit Locking*: <https://www.postgresql.org/docs/16/explicit-locking.html> |
| **Evidence** | **[Measured]** threaded test `test_concurrent_approvals_exactly_one_wins`: one commit, one `IntegrityError`. **[Measured]** live AWS overlapping request rejected. **[Measured]** raw SQL probes in `evidence/db_schema_psql.txt` |
| **Why row locking alone was not chosen** | **[Opinion]** A lock on the `servers` row serialises approvals only for code paths that take the same lock. A direct SQL insert or a new write path can still create an overlapping approved row. The exclusion constraint applies to every writer at the data layer. The approval path also takes `SELECT ... FOR UPDATE` on the server row in `app/services/booking_service.py` to give a friendly error on the common case; the constraint remains the guarantee. |
| **Choice** | PostgreSQL 16. The rule lives in the data layer, so it holds for any number of Gunicorn workers |
| **Limitation** | Tests need a real PostgreSQL instance; SQLite would suit a single-user prototype only |

### Decision 2 — multi-stage non-root image instead of a simpler baseline

| Item | Content |
|---|---|
| **Question** | Does a multi-stage, non-root, Gunicorn image justify its extra complexity? |
| **Alternatives** | (a) single-stage root image with the Flask development server; (b) two-stage image on `python:3.12-slim`, `uid=10001`, Gunicorn |
| **Criteria** | Process privilege, WSGI server, image size, maintenance complexity |
| **Source** | Docker *Building best practices*: <https://docs.docker.com/build/building/best-practices/> |
| **Evidence** | **[Measured]** local image size: 306 MB baseline against 330 MB optimized; non-root `uid=10001` and Gunicorn in the optimized image; **[Measured]** clean build time: baseline 39.8 s, optimized 48.9 s on 3 December 2026 (`evidence/docker_measured_comparison.txt`) |
| **Choice** | The two-stage non-root image. Root and the Flask development server are gone; the 24 MB local size increase is accepted for non-root execution and Gunicorn **[Opinion]** |
| **Limitation** | The upload directory must be created and owned before `USER portal`; a single stage is simpler for a throw-away sandbox |

### Decision 3 — EBS for the database and S3 for attachments, not one for both

| Item | Content |
|---|---|
| **Question** | Should database files and user attachments share one storage service? |
| **Alternatives** | (a) everything on EBS; (b) PostgreSQL on EBS `gp3` and attachments in private versioned S3 with presigned URLs |
| **Criteria** | POSIX random writes and WAL, block-level snapshot recovery, object versioning, time-limited sharing without keys, host disk pressure, cost, durability |
| **Source** | EBS *Restoring volumes from snapshots*: <https://docs.aws.amazon.com/ebs/latest/userguide/ebs-restoring-volume.html>; EBS *What is Amazon EBS?* (durability): <https://docs.aws.amazon.com/ebs/latest/userguide/what-is-ebs.html>; EBS pricing: <https://aws.amazon.com/ebs/pricing/>; S3 *Presigned URLs*: <https://docs.aws.amazon.com/AmazonS3/latest/userguide/using-presigned-url.html>; S3 *Block Public Access*: <https://docs.aws.amazon.com/AmazonS3/latest/userguide/access-control-block-public-access.html>; S3 storage classes (durability): <https://docs.aws.amazon.com/AmazonS3/latest/userguide/storage-class-intro.html>; S3 pricing: <https://aws.amazon.com/s3/pricing/> |
| **Evidence** | **[Measured]** EBS survived stop/start and container recreation; snapshot cloned and verified in an isolated container. **[Measured]** S3 kept two versions, presigned URL 200 → 403 after 308 s, anonymous 403. **[Estimated]** Public list prices checked 15 December 2026, taxes excluded (`COST_ESTIMATE.md`): 8 GiB root `gp3` USD 0.64 plus 10 GiB data `gp3` USD 0.80 = USD 1.44 per month; two retained snapshots USD 0.50–1.00 per month; S3 storage for the measured 150.7 MB object about USD 0.0035 per month (about USD 0.018 with the illustrative request estimate); fixed storage while stopped USD 1.96–2.46 per month. **[Opinion]** The split fits the trade-off: the database needs POSIX writes and block snapshots on EBS, and attachments benefit from S3 versioning and presigned sharing. The cited AWS docs state gp3 volume durability of 99.8–99.9% (annual failure rate 0.1–0.2%) and S3 Standard durability of 99.999999999% across at least three Availability Zones. |
| **Choice** | The split design |
| **Limitation** | A local storage adapter is still needed for offline tests; S3 adds a network dependency to the upload path |

---

## 8. Verification results, T1–T8

| Test | What it proves | Evidence | Status |
|---|---|---|---|
| **T1** | The app is reachable and a real student/admin workflow works | Live Phase 1 end-to-end 28/28; local 89/89 pytest (14 Dec; 85/85 on 13 Dec; clean-clone re-run 89/89 on 16 Dec); Compose 7/7 and Phase 2 flow 10/10 on 13 Dec; earlier Compose 9/9 on 10 Dec; Phase 2 live smoke 6/6 | **VERIFIED** |
| **T2** | Two Compose services cooperate, with health checks and logs | Local `web → db:5432` reachable, both `healthy`, 5432 unpublished; live `docker ps` on EC2 | **VERIFIED** |
| **T3** | Data survives container recreation and instance stop/start | Sentinel row after delete/recreate; EC2 stop/start; Phase 2 `web`-only recreate kept 4 users and 6 servers | **VERIFIED** |
| **T4** | S3 is private, versioned and presigned downloads expire | BPA 4/4, two versions kept, 200 → 403 after 308 s, anonymous 403 | **VERIFIED** |
| **T5** | EBS snapshot can be restored | Snapshot cloned to a temporary volume, mounted read-only, verified in an isolated PostgreSQL container | **VERIFIED** |
| **T6** | Network boundaries and IAM allow/deny both behave as designed | 80 → 200; 22 and 5432 → refused; anonymous S3 → 403; IMDSv1 → 401; STS identity works; IAM list calls allowed from the instance and `iam:CreateUser` → AccessDenied (16 Dec 2026) | **VERIFIED** |
| **T7** | CLI automation repeats across services | `aws_checks.sh`: 7 checks, 3 services, exit 0 (7 Dec 2026 transcript; 16 Dec 2026 transcript also 7 checks, 3 services, all succeeded; caller identity local operator `voclabs` session) | **VERIFIED** |
| **T8** | A failure can be diagnosed and recovered | Database container stopped → `/healthz` 503 → started → 200 in 13.45 s, data intact | **VERIFIED** |

Local suite detail: `85 passed, 0 failed, 0 skipped` in 69.63 s on 10 December 2026; `85 passed` in 79.75 s on 13 December 2026; and `89 passed` in 63.53 s on 14 December 2026 after the future-start validation and its tests were added. On 16 December 2026 a clean clone ran `89 passed` in 69.97 s (`evidence/final_2026-12-16/powershell_2026-12-16_redacted.txt`). The 13 December run also exercised `alembic upgrade → downgrade base → upgrade`, `compose config` on both files, a clean image scan (0 matches for state and secret patterns), and `git diff --check`. The 14 December run is recorded in `evidence/pytest_final_2026-12-14.txt`.

Live deployment check of 12 December 2026: migration `9c4d1e7a3b2f` applied, only the `web` service replaced, database untouched, baseline preserved at `users=4 servers=6 bookings=0 attachments=0`, `/healthz` 200.

---

## 9. Backup, recovery, reliability and limitations

### 9.1 Backup

Two independent paths exist. First, an EBS snapshot of the data volume, created by `scripts/backup.sh`, which waits for `completed` before it returns. Second, a logical dump: `pg_dump` to `/mnt/ebs-pgdata/backups/pre-phase2-20261212T203543Z/cloud_portal_pre_phase2.dump`, with 79 lines in `pg_restore --list`. The pre-Phase-2 code was also kept as image tag `cloud-portal-web:phase1-backup-20261212` and as a file copy on the host, so a rollback does not depend on the database alone.

### 9.2 Recovery

The restore drill is recorded: clone a snapshot to a new volume, attach it to nothing but a temporary mount, start a separate PostgreSQL container on it, and check row counts. The Phase 1 drill recovered `users=6, servers=6, bookings=3` from `snap-0a90528735b7dc78b`. A container-level failure is simpler: restart the `db` service, and the web service recovers on its own in 13.45 s because of the health check and the restart policy.

### 9.3 Reliability observations

A bounded load test with 10 concurrent clients over 20.88 s produced 535 requests at 25.63 req/s: 530 answers of 200, no 4xx or 5xx, and 5 client socket errors (0.93%) from two sync workers. Peak web CPU was 9.41%, memory 208 MiB of 3.746 GiB. The result shows the single host is comfortable for a classroom demo, not that it scales.

### 9.4 Limitations

1. HTTP only, no TLS certificate, so the session cookie is not marked secure.
2. No high availability: one instance, one Availability Zone, one database container. A host failure interrupts service until the snapshot restore path is used.
3. R3 is met through the brief alternative (pre-provisioned `LabRole` plus denied `iam:CreateUser`). The limitation is that `LabRole` has seven managed policies, including EKS and ECR policies the application does not use, so it is broader than least privilege. The JSON of the three customer-managed policies cannot be read (explicit deny).
4. Billing detail is not available in the Learner Lab; cost figures are estimates.
5. The public IPv4 changes when the instance stops.
6. The application roles are simple: two roles, no per-server delegation, no audit of administrator logins beyond the usage log.
7. Booking rules cover one resource at a time; there is no multi-server reservation and no recurring booking.
8. `scripts/check_ebs_mount.sh` prints a warning and continues when `PGDATA_HOST_BIND` is unset, which is the local named-volume mode. It is correct locally but would be safer if it failed closed on EC2 only.
9. **Past-start rule is application-level.** A new request is rejected when its start is earlier than the current UTC time. The rule is not a database constraint, so a direct SQL insert can still create a past-dated pending row; the database constraint remains focused on approved overlaps. Existing historical rows are not changed.
10. **Exact EC2 launch date unresolved.** The recorded `LaunchTime` field read `2026-12-14T11:20:34Z` on 14 December and `2026-12-16T11:00:33Z` on 16 December 2026, which conflicts with the 7 December 2026 deployment records for the same instance. Section 6.1 states the records and asserts no launch date.
11. **Manual `docker kill` did not auto-restart the web container (16 December 2026).** In the local check, after `docker kill` the web container did not restart by itself; `docker compose up -d` restored it and `/healthz` returned 200. The recorded restart policy is `unless-stopped`; the observed behaviour is kept in Appendix B.

---

## 10. Cost analysis and cleanup

The team pays USD 0.00 out of pocket: the work runs inside an AWS Academy Learner Lab with a USD 50 credit budget. The lab console showed `Used $0 of $50`, and `aws ce get-cost-and-usage` returned `0` with `"Estimated": true` for every day from 1 to 14 December 2026. That value is delayed and estimated, so it is **not** proof of zero consumption and it is **not** an invoice. All list-price estimates exclude taxes. The Learner Lab credit balance is separate from the USD list-price estimate and from the unavailable invoice.

The following three scenarios use only the **actual deployed configuration**: one `t3.medium` instance, one ephemeral public IPv4, 8 GiB root `gp3`, 10 GiB data `gp3`, two retained snapshots, and the measured S3 object. They exclude taxes and are not the Learner Lab bill.

| Scenario (actual configuration) | Running hours | Estimated cost per month, taxes excluded |
|---|---:|---:|
| Demo only | about 20 h | **USD 2.89–3.39** |
| Active month | about 80 h | **USD 5.69–6.19** |
| Continuous use | 730 h | **USD 35.98–36.48** (USD 431.71–437.71 per year) |

The range covers the unknown stored snapshot data (bounded at USD 0.50–1.00 per month for two retained snapshots). Fixed storage while the instance is stopped is **USD 1.96–2.46 per month**. Compute plus public IPv4 is **USD 0.0466 per running hour**. S3 storage for the measured 150.7 MB object is about USD 0.0035 per month plus an illustrative small request estimate of about USD 0.014 per month; no exact request count is claimed.

The Milestone A Pricing Calculator export of 5 December 2026 is kept only as a **hypothetical reference**, not the deployed cost: **USD 42.67 per month** (`USD 512.04 per year`). It assumes 40 GB S3, daily snapshots, and a CloudWatch line that includes an alarm. No CloudWatch dashboard, metric filter or alarm exists; `aws cloudwatch describe-alarms` returned no output on 16 December 2026, so the actual CloudWatch cost is USD 0.00. NAT Gateway is not deployed (about USD 32.85 per month avoided) and no Elastic IP is allocated (USD 0.00).

Cost-control choices that shaped the architecture: no NAT Gateway, no Elastic IP, one Availability Zone, ephemeral public IPv4, no CloudWatch alarm, and a teardown checklist that only reads and then prints manual steps.

`scripts/cleanup_checklist.sh` lists running instances, attached volumes, snapshots, Elastic IPs and bucket contents, and prints the commands the human operator must run after grading, so storage does not keep charging by accident.

---

## 11. Conclusion and future bonus extension

The portal meets its stated scope. A student can request a lab server, attach a file and follow the decision. An administrator can manage servers, approve without double booking, create and disable accounts, force a password change, and read activity statistics. The work is verified by a local suite of 89 tests, three separate Compose and flow runs, T1–T8 live checks, and a live deployment that preserved the existing database.

Three things are stated plainly rather than hidden. The optimized image is larger than the baseline, and the team explains why it kept it. R3 (IAM) is met through the brief's alternative: the pre-provisioned `LabRole` is used keyless through IMDSv2, and `iam:CreateUser` is denied with its exact error text recorded; the limitation is that `LabRole` is broader than least privilege because it has seven managed policies, including EKS and ECR policies the application does not use, and its customer-managed policy documents cannot be read (explicit deny). The private subnet is empty on purpose, and no NAT Gateway is deployed.

**Future extension (bonus scope).** The next step that adds real value is a small internal tier: move the PostgreSQL container to the existing private subnet, add a NAT Gateway or the three needed VPC endpoints (SSM, ECR, S3), and use an Application Load Balancer with an ACM certificate in front of two instances. That gives TLS, a second Availability Zone and a private database. The application code and the Compose images need no change for this step; only the deployment topology and the security groups change. Beyond that: per-faculty role delegation, recurring bookings, and CloudWatch alarms in place of the current shell-based monitoring.

The future-start rule is now part of the delivered scope: a new student request is rejected when its start is earlier than the current UTC time, with a friendly message and automated tests. It is an application-level rule, not a database constraint; a database-level check for direct SQL inserts remains a possible future improvement.

---

## 12. Deviations from Milestone A

| Item | Milestone A proposal, 5 December 2026 | As delivered | Justification |
|---|---|---|---|
| SSH | TCP 22 open to the team IP only | TCP 80 only; administration through SSM Session Manager | SSM removes the open SSH port and the key management that goes with it |
| Terraform | Not in the proposal | Used for infrastructure definitions; an optional extension. Instructor approval: not recorded in this package | Declarative definitions make the topology readable and repeatable |
| Local test count | 64 tests (5 December 2026) | 85 (13 December 2026) → 89 (14 December 2026) | The suite grew with Phase 2 and with the future-start validation and its tests |
| CloudWatch | CloudWatch metrics, logs, dashboard and one alarm assumed in the Pricing Calculator cost estimate | No CloudWatch dashboard or alarm deployed; `aws cloudwatch describe-alarms` returned no metric alarms on 16 December 2026 (`evidence/final_2026-12-16/powershell_2026-12-16_redacted.txt`) | Learner Lab metrics are limited; the brief's alternative monitoring was used (`/healthz`, `docker stats`, `docker ps`, container logs) |

---

## References

1. Amazon EC2 IAM roles for Amazon EC2 — <https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/iam-roles-for-amazon-ec2.html>
2. Amazon EBS — Restoring volumes from snapshots — <https://docs.aws.amazon.com/ebs/latest/userguide/ebs-restoring-volume.html>
3. Amazon S3 — Sharing objects with presigned URLs — <https://docs.aws.amazon.com/AmazonS3/latest/userguide/using-presigned-url.html>
4. Amazon S3 — Blocking public access — <https://docs.aws.amazon.com/AmazonS3/latest/userguide/access-control-block-public-access.html>
5. Docker — Building best practices — <https://docs.docker.com/build/building/best-practices/>
6. Docker Compose — Getting started — <https://docs.docker.com/compose/gettingstarted/>
7. PostgreSQL 16 — Exclusion constraints — <https://www.postgresql.org/docs/16/ddl-constraints.html#DDL-CONSTRAINTS-EXCLUSION>
8. PostgreSQL 16 — Range types — <https://www.postgresql.org/docs/16/rangetypes.html>
9. AWS Systems Manager Session Manager — <https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager.html>
10. AWS Academy Learner Lab — course documentation supplied by the instructor

## Appendix A — evidence index

| Requirement | Main evidence files in `evidence/` |
|---|---|
| R1 compute | `aws/r1_ec2_instance.txt`, `aws/r1_final_ec2_health.txt`, `aws/r8_ec2_status.json`, `aws/t6_http_allowed.txt` |
| R2 network | `aws/r2_route_tables.json`, `aws/r2_security_group.json`, `aws/t6_ssh_blocked.txt`, `aws/t6_port5432_blocked.txt`, `aws/aws_audit_2026-12-14.txt` |
| R3 identity | `aws/r3_iam_and_system_stats.txt`, `aws/r3_labrole_policy.txt` (EC2 `LabRole` text), `aws/r3_operator_policy_read_denied.png` (operator CLI screenshot, sanitised), `final_2026-12-16/session_manager_2026-12-16_redacted.txt`, `final_2026-12-16/screenshot_151002_redacted.png`, `screenshot_151014_redacted.png`, `screenshot_151022_redacted.png` |
| R4 EBS | `aws/r4_ebs_volumes.txt`, `aws/r4_ebs_persistence_and_containers.txt`, `aws/r4_final_volumes.json`, `aws/t5_live_ebs_snapshot_and_restore.txt`, `aws/r8_final_snapshots.json` |
| R5 S3 | `aws/r5_s3_config.txt`, `aws/r5_final_s3_objects.txt`, `aws/t4_live_s3_versioning.txt`, `aws/t4_live_s3_presign_expiry.txt`, `aws/t6_s3_public_blocked.txt` |
| R6 Docker | `docker_measured_comparison.txt`, `docker_rebuild_timing_2026-12-14.txt`, `docker_quality_and_observability.txt`, `compose_startup_and_seed.txt`, `phase2_docker_e2e.txt`, `aws/phase2_live_deployment_smoke.txt` |
| R7 CLI | `aws/r7_aws_checks_live_pass.txt`, `aws/r7_aws_checks_and_cleanup.txt`, `aws/k_terraform_plan.txt`, `final_2026-12-16/aws_checks_2026-12-16_redacted.txt` |
| R8 operations and cost | `aws/r8_live_light_load_test.txt`, `aws/t8_live_ec2_failure_recovery.txt`, `aws/j_cost_explorer.json` |
| T1 workflow | `t1_http_workflow.txt`, `t1_booking_and_approval.txt`, `t1_db_state.txt`, `aws/t1_live_e2e_and_s3_upload.txt`, `pytest_full_run.txt`, `pytest_final_2026-12-14.txt`, `closure_validation_2026-12-13.txt`, `final_2026-12-16/powershell_2026-12-16_redacted.txt` |
| Final verification run (16 December 2026) | `final_2026-12-16/powershell_2026-12-16_redacted.txt`, `session_manager_2026-12-16_redacted.txt`, `aws_checks_2026-12-16_redacted.txt`, `screenshot_151002_redacted.png`, `screenshot_151014_redacted.png`, `screenshot_151022_redacted.png`, `REDACTION_NOTE.md`, `VERIFICATION_SUMMARY_2026-12-16.md` |
| T2, T3 containers and persistence | `t2_container_cooperation.txt`, `t3_persistence_recreation.txt` |
| T8 failure and recovery | `t8_failure_recovery.txt`, `aws/t8_live_ec2_failure_recovery.txt` |
| Schema and decisions | `db_schema_psql.txt`, `static_checks.md`, `closure_phase2_flow_check.sh` |

## Appendix B — Final verification run, 16 December 2026

The owner supplied six files from the 16 December 2026 run, including the read-only AWS CLI transcript `aws_checks_2026-12-16_owner-provided.txt`. Redacted copies are stored in `evidence/final_2026-12-16/`; the originals in `deliverables/evidence_2026-12-16/` were not changed. `REDACTION_NOTE.md` lists the redactions. `VERIFICATION_SUMMARY_2026-12-16.md` lists every claim with its status: **file-verified** or **owner-reported**.

### B.1 Local checks (clean clone)

| Check | Result | Source |
|---|---|---|
| Tool versions | Docker 29.9.3, Compose v5.7.0 on the local machine. The EC2 host reports Docker 25.0.14, Compose v5.8.1. | `powershell_2026-12-16_redacted.txt`; `session_manager_2026-12-16_redacted.txt` |
| Clean clone | `git clone` into a new folder; files present. | `powershell_2026-12-16_redacted.txt` |
| Containers | Web and db `Up (healthy)`; db `5432/tcp` not published; web on host port 8082. | same |
| Migrations and seed | `flask db upgrade` applied `2b0258b11c6b` then `9c4d1e7a3b2f`; seed created 4 users and 6 servers. | same |
| Test suite | `89 passed in 69.97s (0:01:09)` against disposable `cloud_portal_test`. | same |
| Persistence | `docker compose down` (no `-v`) then `up -d`; `booking_requests` rows stayed 1 approved, 2 rejected, 3 approved. | same |
| Database failure | `docker compose stop db` → `/healthz` 503 `{"status":"database unavailable"}`; `start db` → 200 `{"status":"ok"}`. | same |
| `docker kill` of web | After 15 s the web container was absent from `docker compose ps`; `docker compose up -d` started it; `/healthz` returned 200 after 20 s. The container did not restart by itself. | same |
| Booking, approval, rejection, overlap conflict, attachment; browser role checks (403/404/redirect) | **Owner-reported** for today. The saved file shows the final booking rows only. Earlier package runs cover these actions on other dates. | `VERIFICATION_SUMMARY_2026-12-16.md` |
| Oversized-upload connection-aborted page | **Owner-reported**; no file. | `VERIFICATION_SUMMARY_2026-12-16.md` |

### B.2 Read-only AWS checks

| Check | Result | Source |
|---|---|---|
| Instance | `i-0bc74fff2cdfe0f17` `running`, `t3.medium`, `us-east-1a`, IMDSv2 `required`, `LabInstanceProfile` attached; public IP `18.209.106.111`; `LaunchTime 2026-12-16T11:00:33+00:00`. | `powershell_2026-12-16_redacted.txt` |
| Network | Subnets `10.0.1.0/24` public and `10.0.2.0/24` private in `us-east-1a`; public route table has local + Internet Gateway, private route table has local only. | same |
| Security group and probes | Inbound TCP 80 from `0.0.0.0/0` only; external port 80 `True`, port 22 `False`, port 5432 `False`. | same |
| EBS | 8 GiB gp3 encrypted root (`DeleteOnTermination=true`); 10 GiB gp3 encrypted data (`DeleteOnTermination=false`); ext4 mounted at `/mnt/ebs-pgdata` with `/etc/fstab` UUID entry. | `powershell_2026-12-16_redacted.txt`; `session_manager_2026-12-16_redacted.txt` |
| S3 | Public Access Block 4/4 true; versioning Enabled; default encryption AES256; anonymous bucket URL 403. Bucket listing shows `attachments/df6c975cfc064bc29610b42afd87427e.pdf` (228,849 bytes, 2026-12-16 14:33:46 local time) and the earlier deployment ZIP. | `powershell_2026-12-16_redacted.txt` |
| Snapshots | Two completed 10 GiB snapshots: `snap-0dc4ff5953475a71d` (2026-12-12T20:36:13Z) and `snap-0a90528735b7dc78b` (2026-12-07T22:51:27Z). Tags are not shown in today's file. | same |
| Monitoring | `docker stats --no-stream` and `free -h` captured; EC2 `CPUUtilization` datapoints captured; `aws cloudwatch describe-alarms` returned no metric alarms. | `session_manager_2026-12-16_redacted.txt`; `powershell_2026-12-16_redacted.txt` |
| IAM from the instance | `aws s3 ls`, `aws ec2 describe-instances`, `aws iam list-users`, `aws iam list-roles`, `aws iam list-attached-role-policies` ALLOWED; `aws organizations describe-organization` AccessDeniedException; `aws iam create-user` AccessDenied at 13:07:55 UTC. `LabRole` has 7 attached policies and no inline policies. | `session_manager_2026-12-16_redacted.txt`; `screenshot_151002_redacted.png`; `screenshot_151014_redacted.png`; `screenshot_151022_redacted.png` |
| Live workflow with PDF and presigned expiry | **Partially owner-reported.** The uploaded PDF object is in the bucket listing. No saved file shows the approval, the presigned URL, the expiry time `12:41:51Z` or the `Request has expired` response. | `VERIFICATION_SUMMARY_2026-12-16.md` |
| `scripts/aws_checks.sh` | AWS CLI v2.43.3, region `us-east-1`, caller identity local operator `voclabs` assumed-role session (not the EC2 `LabRole`); 7 executed checks, 0 skipped, 3 services (EC2, S3, EBS); all executed commands succeeded. Earlier transcript `evidence/aws/r7_aws_checks_live_pass.txt` records the 7 December 2026 run. | `aws_checks_2026-12-16_redacted.txt` |
| Not repeated today | Snapshot restore (T5, 7 Dec 2026), S3 versioning demo (T4, 7 Dec 2026) and database failure on EC2 (T8 live, 7 Dec 2026 per project evidence index) keep their original dates. | `evidence/aws/t5_*`, `t4_*`, `t8_*` |

### B.3 AWS CLI automation check, 16 December 2026

| Check | Result | Source |
|---|---|---|
| Tool and region | AWS CLI `aws-cli/2.43.3`; region `us-east-1`. | `aws_checks_2026-12-16_redacted.txt` |
| Caller identity | `arn:aws:sts::<AWS_ACCOUNT_ID>:assumed-role/voclabs/<LAB_USER>=<PERSONAL_NAME>` — the local operator's `voclabs` session, **not** the EC2 `LabRole`. | same |
| EC2 | `i-0bc74fff2cdfe0f17` `running`, `t3.medium`, `us-east-1a`, security group `portal-web`, `LabInstanceProfile` attached; status checks instance `ok`, system `ok`. | same |
| EBS volumes | Two attached `gp3` volumes: `/dev/xvda` `vol-0daae1de79e5263a8` 8 GiB; `/dev/sdf` `vol-003dc4ec99ae8426f` 10 GiB. | same |
| EBS snapshots | The `tag:Project=CSE363` filter returned one completed snapshot: `snap-0a90528735b7dc78b` (7 December 2026). This does not prove that only one snapshot exists overall; the 15 December audit found two, and the other has a different `Project` tag value. | same |
| S3 listing | Completed successfully; one object listed: `deployment/university-cloud-resource-portal.zip`, 150,691,987 bytes (about 150.7 MB), CLI timestamp `2026-12-06 22:47:11` (time zone not stated). Contents not checked. | same |
| S3 versioning and Block Public Access | Versioning `Enabled`; all four Block Public Access settings `true`. | same |
| Summary | `executed_checks=7, skipped_sections=0, services_checked=3 (EC2 S3 EBS)`; `aws_checks: all executed commands succeeded`. | same |

**Limits.** The output does not show that the EC2 `LabRole` ran the commands. It does not prove that only one snapshot exists overall. It does not test ports 22 and 5432; the separate network evidence covers those claims. It does not show the contents of the 150.7 MB archive. It does not show an attachment upload or download. It does not test snapshot restore. The object listing shows one object; a later part of the PowerShell transcript lists the attachment object `attachments/df6c975cfc064bc29610b42afd87427e.pdf` (228,849 bytes) as well as the deployment ZIP. The new output has no timestamp, so it does not prove the bucket has only one object overall. The transcript also contains an earlier command line with a typo (`Git Bascd`) that failed because the script was not found; the next command changed to the project folder and ran the script successfully.

**Notes.** `LaunchTime` on 16 December differs from earlier records; the launch date remains unresolved. The owner's note that only one snapshot carries the project tag is not shown in today's PowerShell file; earlier evidence records `Project=CSE363` on `snap-0a90528735b7dc78b`, and the 16 December `aws_checks` filter returns that snapshot.

## Appendix C — IAM permission matrix and proposed least-privilege S3 policy

### C.1 IAM permission matrix (team, EC2 workload, S3 access)

| Layer / principal | Action | Resource | Observed result | Evidence |
|---|---|---|---|---|
| Team / operator CLI (`voclabs`) | `sts:GetCallerIdentity`, `ec2:Describe*`, `s3:ListBucket`, `s3:GetBucket*`, `ec2:DescribeVolumes/Snapshots` | account / bucket | Allowed in the 14–16 December read-only checks. | `evidence/aws/r3_labrole_policy.txt`; `r7_aws_checks_live_pass.txt`; `final_2026-12-16/powershell_2026-12-16_redacted.txt` |
| Team / operator CLI | `iam:GetInstanceProfile`, `GetRole`, `ListRolePolicies`, `ListAttachedRolePolicies` | `LabInstanceProfile`, `LabRole` | Allowed. | `evidence/aws/r3_labrole_policy.txt` §2–§5 |
| Team / operator CLI | `iam:GetPolicy`, `iam:ListPolicyVersions` on the three `VocLabPolicy*` policies | customer-managed policies | **Denied** — explicit deny in `Pvoclabs1` (operator account; screenshot). | `evidence/aws/r3_operator_policy_read_denied.png`; `evidence/aws/r3_labrole_policy.txt` §6 |
| EC2 workload (`LabInstanceProfile` → `LabRole`, IMDSv2) | `iam:ListUsers`, `iam:ListRoles`, `iam:ListAttachedRolePolicies` | IAM read | **Allowed** (16 Dec 2026). | `final_2026-12-16/session_manager_2026-12-16_redacted.txt`; `screenshot_151002_redacted.png`; `screenshot_151014_redacted.png` |
| EC2 workload | `s3:ListBucket` (`aws s3 ls`), `ec2:DescribeInstances` | bucket / account | **Allowed** (16 Dec 2026). | `final_2026-12-16/session_manager_2026-12-16_redacted.txt` |
| EC2 workload | `organizations:DescribeOrganization` | organization | **Denied** — `AccessDeniedException` (16 Dec 2026). | same |
| EC2 workload | `iam:CreateUser` | IAM users | **Denied** — no identity-based policy allows the action (16 Dec 2026, 13:07:55 UTC). | same; `screenshot_151022_redacted.png` |
| EC2 workload | `iam:GetPolicy`, `iam:ListPolicyVersions` on `VocLabPolicy*` | customer-managed policies | **Denied** — explicit deny in `VocLabPolicy2` (14 Dec 2026 text transcript). | `evidence/aws/r3_labrole_policy.txt` §7 |
| EC2 workload | `s3:PutObject`, `s3:GetObject` | `attachments/*` | Live upload/download succeeded in T1/T4; those transcripts do not print the caller ARN, so not marked `Allowed` on principal evidence alone. | `evidence/aws/t1_live_e2e_and_s3_upload.txt`; `t4_live_s3_presign_expiry.txt` |
| EC2 workload | `s3:DeleteObject` | `attachments/*` | Required by `S3Storage.delete()`; unit-tested with mocked `boto3` only. | `app/services/s3_service.py`; `tests/test_storage_s3.py` |
| S3 access (application) | `s3:PutObject`, `s3:GetObject`, `s3:DeleteObject` | `arn:aws:s3:::<S3_BUCKET_NAME>/attachments/*` | Required actions checked against `app/services/s3_service.py`. No `s3:ListBucket` needed by the application. | `app/services/s3_service.py`; `PROPOSED_LEAST_PRIVILEGE_S3_POLICY.md` |
| S3 access (operator setup) | `s3:PutBucketVersioning`, `PutBucketEncryption`, `PutPublicAccessBlock` | bucket | Performed once by the operator; bucket configuration verified 16 Dec 2026. | `evidence/aws/r5_s3_config.txt`; `final_2026-12-16/powershell_2026-12-16_redacted.txt` |

**R3 status.** R3 is **met through the alternative written in the brief**: the pre-provisioned `LabInstanceProfile`/`LabRole` is attached, credentials are keyless through IMDSv2, and `iam:CreateUser` is denied. The limitation is that `LabRole` has seven attached policies (three `VocLabPolicy*` plus SSM, EKS cluster, ECR read-only and EKS worker-node policies) and no inline policies, so it is broader than least privilege. The JSON of the three customer-managed policies remains unreadable by explicit deny.

### C.2 Proposed least-privilege S3 policy — PROPOSED, NOT APPLIED

**Status: proposed, not applied.** The Learner Lab denies IAM policy creation; this policy was not attached to any role or applied to the bucket. The actions were checked against `app/services/s3_service.py`: `store()` calls `put_object(..., ServerSideEncryption="AES256")`; `retrieve_stream()` calls `get_object()`; `download_url()` calls `generate_presigned_url("get_object", ...)`; `delete()` calls `delete_object()`. The application does not list the bucket, so `s3:ListBucket` is not included.

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "ProposedAttachmentObjectAccess",
      "Effect": "Allow",
      "Action": [
        "s3:PutObject",
        "s3:GetObject",
        "s3:DeleteObject"
      ],
      "Resource": "arn:aws:s3:::<S3_BUCKET_NAME>/attachments/*"
    }
  ]
}
```

The same policy is stored in `PROPOSED_LEAST_PRIVILEGE_S3_POLICY.md`.

## Appendix D — T1–T8 test records

Each record gives the goal, input/steps, expected result, actual result, outcome, date and evidence reference.

### D.1 T1 — Reachability and workflow

- **Goal:** a user reaches the deployed EC2 application and completes a meaningful workflow.
- **Input / steps:** GET `/healthz`; student login; create a booking with a future UTC window and an attachment; admin login and approve; create an overlapping request and try to approve it; check 403/404 isolation; query database rows.
- **Expected:** HTTP 200 `/healthz`; login, booking and approval redirects 302; overlapping approval refused; approved row with status events and usage log; student blocked from admin 403; other student's booking 404.
- **Actual:** Live Phase 1 transcript 28/28 PASS (including S3 upload, presigned GET 200, conflicting approval rejected, student 403, admin 403). Local pytest 89/89 on 14 Dec (63.53 s), 85/85 on 13 Dec; Compose end-to-end 7/7 and Phase 2 flow 10/10 on 13 Dec; earlier Compose 9/9 on 10 Dec; Phase 2 live smoke 6/6. Clean-clone re-run 89/89 in 69.97 s on 16 Dec. Today's browser workflow actions are owner-reported; the saved file shows final rows 1 approved, 2 rejected, 3 approved.
- **Outcome:** PASS.
- **Date:** 7 Dec 2026 (live); 10–14 Dec 2026 (local); 16 Dec 2026 (clean-clone re-run).
- **Evidence:** `evidence/aws/t1_live_e2e_and_s3_upload.txt`, `t1_http_workflow.txt`, `t1_booking_and_approval.txt`, `t1_db_state.txt`, `pytest_final_2026-12-14.txt`, `closure_validation_2026-12-13.txt`, `phase2_docker_e2e.txt`, `aws/phase2_live_deployment_smoke.txt`, `final_2026-12-16/powershell_2026-12-16_redacted.txt`.

### D.2 T2 — Container cooperation

- **Goal:** two Compose services communicate; status, logs and a health check are shown.
- **Input / steps:** `docker compose ps`; web logs; test web → db:5432; check 5432 is not published; anonymous `/admin/dashboard`; `/login`.
- **Expected:** both services healthy; web reaches db:5432 over the Compose network; 5432 not published; anonymous admin request 302 to login; `/login` 200.
- **Actual:** 3 Dec transcript: both healthy, Gunicorn workers, `172.20.0.2:5432` reachable, `5432/tcp` with no host mapping, anonymous admin 302 to login, `/login` 200. 16 Dec clean clone: both healthy, db `5432/tcp` not published.
- **Outcome:** PASS.
- **Date:** 3 Dec 2026; 16 Dec 2026.
- **Evidence:** `evidence/t2_container_cooperation.txt`; `evidence/final_2026-12-16/powershell_2026-12-16_redacted.txt`.

### D.3 T3 — Persistence

- **Goal:** a saved record remains available after a container is recreated.
- **Input / steps:** insert a sentinel row; stop and remove both containers while keeping the volume; recreate; query the sentinel; Phase 2 web-only recreate; 16 Dec `docker compose down` without `-v` then `up -d` and query bookings.
- **Expected:** the sentinel row and existing rows remain.
- **Actual:** 3 Dec sentinel `persistence-sentinel` remained; Phase 2 web-only recreate kept 4 users and 6 servers; 16 Dec rows 1 approved, 2 rejected, 3 approved remained. EBS persistence is covered in section 6.3.
- **Outcome:** PASS.
- **Date:** 3 Dec 2026; 12 Dec 2026; 16 Dec 2026.
- **Evidence:** `evidence/t3_persistence_recreation.txt`; `evidence/aws/phase2_live_deployment_smoke.txt`; `evidence/final_2026-12-16/powershell_2026-12-16_redacted.txt`; `evidence/aws/r4_ebs_persistence_and_containers.txt`.

### D.4 T4 — Storage protection

- **Goal:** S3 version history and a controlled object-access method are demonstrated.
- **Input / steps:** upload version 1, overwrite with version 2, list versions, retrieve version 1; presigned GET at T=0 and after expiry; anonymous bucket request; 16 Dec re-read bucket configuration.
- **Expected:** two versions kept; version 1 readable; presigned URL 200 before expiry and 403 after; anonymous 403; Block Public Access 4/4, versioning Enabled, AES256.
- **Actual:** 7 Dec: `versions_count=2`, version 1 and 2 bodies matched, SSE AES256, anonymous 403; presigned GET 200 at T=0 s and 403 at T=308 s (`expired_marker=True`). 16 Dec: Block Public Access 4/4 true, versioning Enabled, AES256, anonymous 403; object `attachments/df6c975cfc064bc29610b42afd87427e.pdf` present. Today's presigned expiry claim is owner-reported.
- **Outcome:** PASS.
- **Date:** 7 Dec 2026; 16 Dec 2026 (configuration).
- **Evidence:** `evidence/aws/t4_live_s3_versioning.txt`, `t4_live_s3_presign_expiry.txt`, `t6_s3_public_blocked.txt`, `r5_s3_config.txt`, `final_2026-12-16/powershell_2026-12-16_redacted.txt`.

### D.5 T5 — Recovery

- **Goal:** EBS snapshot and successful restore evidence.
- **Input / steps:** checkpoint and `backup.sh` snapshot of the data volume; clone the snapshot to a temporary volume; mount read-only; start an isolated PostgreSQL container; query row counts; detach and delete the temporary volume.
- **Expected:** snapshot completed; restored volume readable with the expected data.
- **Actual:** snapshot `snap-0a90528735b7dc78b` completed 100%; restored volume mounted read-only; isolated PostgreSQL returned `users=6`, `servers=6`, `bookings=3`; `ISOLATED_RESTORE_VERIFY_OK`; temporary volume deleted. Not repeated on 16 Dec; today's listing shows two completed snapshots.
- **Outcome:** PASS.
- **Date:** 7 Dec 2026.
- **Evidence:** `evidence/aws/t5_live_ebs_snapshot_and_restore.txt`; `evidence/aws/r8_final_snapshots.json`; `evidence/final_2026-12-16/powershell_2026-12-16_redacted.txt`.

### D.6 T6 — Security

- **Goal:** network boundary tests (one allowed and two blocked paths) and IAM permission/denial evidence where allowed.
- **Input / steps:** external HTTP `/healthz`; external TCP 22 and 5432 probes; anonymous S3 request; IMDSv1 request; STS identity; from the EC2 instance run S3 list, EC2 describe, IAM list calls, organizations describe and IAM create-user.
- **Expected:** port 80 returns 200; 22 and 5432 blocked; anonymous S3 403; IMDSv1 401; allowed identity/list calls succeed; denied actions return AccessDenied.
- **Actual:** 7 Dec: HTTP 200, 5432 `False`, 22 `False`, S3 403; 14 Dec audit: IMDSv1 401, STS identity works; 16 Dec: security group TCP 80 only, external probes 80 `True`, 22 `False`, 5432 `False`; from the instance `s3 ls`, `ec2 describe-instances`, `iam list-users`, `iam list-roles`, `iam list-attached-role-policies` ALLOWED; `organizations describe-organization` AccessDeniedException; `iam create-user` AccessDenied at 13:07:55 UTC.
- **Outcome:** PASS.
- **Date:** 7 Dec 2026; 14 Dec 2026; 16 Dec 2026.
- **Evidence:** `evidence/aws/t6_http_allowed.txt`, `t6_ssh_blocked.txt`, `t6_port5432_blocked.txt`, `t6_s3_public_blocked.txt`, `r2_security_group.json`, `aws_audit_2026-12-14.txt`, `final_2026-12-16/session_manager_2026-12-16_redacted.txt`, `screenshot_151002_redacted.png`, `screenshot_151014_redacted.png`, `screenshot_151022_redacted.png`.

### D.7 T7 — Automation

- **Goal:** AWS CLI commands and a reusable script execute or produce verifiable results.
- **Input / steps:** run `INSTANCE_ID=... S3_BUCKET=... bash scripts/aws_checks.sh`.
- **Expected:** at least 3 operations across at least 2 services; all executed checks succeed; exit 0.
- **Actual:** 7 Dec transcript shows 7 executed checks, 0 skipped, 3 services (EC2, S3, EBS), all succeeded, exit 0. 16 Dec transcript shows AWS CLI v2.43.3, region `us-east-1`, caller identity local operator `voclabs` assumed-role session (not the EC2 `LabRole`), 7 executed checks, 0 skipped, 3 services (EC2, S3, EBS), all succeeded. The 16 Dec snapshot filter returned one snapshot; it does not prove only one snapshot exists overall.
- **Outcome:** PASS.
- **Date:** 7 Dec 2026 (stored transcript); 16 Dec 2026 (stored transcript).
- **Evidence:** `evidence/aws/r7_aws_checks_live_pass.txt`; `evidence/final_2026-12-16/aws_checks_2026-12-16_redacted.txt`.

### D.8 T8 — Operational failure

- **Goal:** diagnose a stopped or unhealthy container and bring the system back.
- **Input / steps:** stop the db container; observe `/healthz` 503, logs and container state; start db; observe 200 and row counts; live EC2 same; 16 Dec local repeat; `docker kill` web observation.
- **Expected:** `/healthz` 503 while db is down, 200 after recovery, data intact.
- **Actual:** 3 Dec local: 503 → 200, data intact; live EC2: 503 → 200 in 13.45 s, `users=4`, `servers=6` intact; 16 Dec local: 503 → 200; after `docker kill` web did not restart by itself, `docker compose up -d` restored it and `/healthz` returned 200.
- **Outcome:** PASS (recovery succeeded; the `docker kill` observation is recorded as a limitation).
- **Date:** 3 Dec 2026 (local); 7 Dec 2026 (live, per project evidence index; the transcript has no date); 16 Dec 2026 (local).
- **Evidence:** `evidence/t8_failure_recovery.txt`; `evidence/aws/t8_live_ec2_failure_recovery.txt`; `evidence/final_2026-12-16/powershell_2026-12-16_redacted.txt`.
