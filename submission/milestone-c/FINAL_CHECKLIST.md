# Final Checklist — CSE363 University Cloud Resource Management Portal

**Status: `TECHNICAL CONTENT COMPLETE — SIGNATURES AND SUBMISSION DETAILS NOT YET COMPLETED`.** Technical work is complete and deployed. The roster, the University IDs and the AI declaration are filled in. Human items remain: the handwritten signature of each member on the printed contribution log; a written instructor confirmation on the R3 role-breadth limitation (R3 is met through the brief alternative); written instructor confirmation of the seven-member roster if no record is in hand; and the actual submission date.

**Status words used below:**
- **VERIFIED** — supported by an artifact inside this package.
- **REPORTED** — stated in a recorded run whose raw output is no longer the primary file.
- **PARTIAL** — partly supported, with a named gap.
- **BLOCKED** — prevented by a documented Learner Lab restriction.
- **MISSING** — no record exists yet.

---

## 1. Required package items

| Requirement | File in this package | Status |
|---|---|---|
| Complete source code and dependencies | `../../` (`app/`, `migrations/`, `tests/`, `scripts/`, `infrastructure/`, `requirements.txt`, `config.py`, `run.py`) | **VERIFIED** |
| Dockerfile and baseline | `../../Dockerfile`, `../../Dockerfile.baseline` | **VERIFIED** |
| `compose.yaml` and EC2 override | `../../compose.yaml`, `../../compose.ec2.yaml` | **VERIFIED** |
| `.dockerignore` | `../../.dockerignore` | **VERIFIED** |
| `.env.example` | `../../.env.example` | **VERIFIED** |
| Organised README | `README.md` | **VERIFIED** |
| Actual AWS architecture diagram | `architecture/aws_deployed_architecture.mmd`, `.svg`, `.png`, `ARCHITECTURE_OVERVIEW.md` | **VERIFIED** |
| Cloud configuration evidence | `evidence/aws/r1_*`, `r2_*`, `r3_*`, `r4_*`, `r5_*`, `aws_audit_2026-12-14.txt` | **VERIFIED** |
| Representative logs | `evidence/aws/phase2_live_deployment_smoke.txt`, `evidence/t2_container_cooperation.txt`, `evidence/t8_failure_recovery.txt` | **VERIFIED** |
| Scripts | `../../scripts/` (8 scripts) | **VERIFIED** |
| Backup and restore evidence | `evidence/aws/t5_live_ebs_snapshot_and_restore.txt`, `evidence/aws/r8_final_snapshots.json` | **VERIFIED** |
| Technical report, 5–10 body pages | `CSE363_FINAL_TECHNICAL_REPORT.md` and `.pdf` | **VERIFIED** — cover, body, references and appendix are separated |
| Test-case evidence | `evidence/pytest_full_run.txt`, `evidence/pytest_final_2026-12-14.txt`, `evidence/closure_validation_2026-12-13.txt`, `evidence/phase2_docker_e2e.txt`, `evidence/aws/t1_*` | **VERIFIED** |
| Cost analysis | `COST_ESTIMATE.md` | **VERIFIED** (all figures labelled estimates) |
| Research references | Report §7 and References | **VERIFIED** |
| Individual contributions | `CONTRIBUTION_LOG.md` | **PARTIAL** — one section per member in proposal order; University IDs filled; planned responsibilities from the proposal; one actual contribution confirmed; six blocks `To be completed by the member`; signatures by hand only |
| AI assistance declaration | `AI_ASSISTANCE_DECLARATION.md` | **VERIFIED** — one page; tools named; agent-run AWS commands stated; status `pending member signatures` |
| Manual test plan | `MANUAL_VERIFICATION_GUIDE.md` | **VERIFIED** — 18 steps in four safety categories, commands, expected results, timing |
| R3 operator screenshot (sanitised) | `evidence/aws/r3_operator_policy_read_denied.png` | **VERIFIED** — account number, user ARN suffix and request IDs hidden; operations and deny text readable |

## 2. Core requirements R1–R8

| ID | Requirement | Status | Note |
|---|---|---|---|
| R1 | Linux EC2 runs the app, correct type and image, reachable, restricted inbound | **VERIFIED** | `t3.medium`, Amazon Linux 2023, `us-east-1a`; public IPv4 is ephemeral |
| R2 | Custom VPC, public and empty private subnet, route tables, Internet Gateway, security group, one allowed and two blocked paths | **VERIFIED** | Single inbound rule TCP 80; 22 and 5432 refused; no NAT Gateway |
| R3 | IAM matrix, keyless role, allowed and denied actions, application RBAC | **MET (brief alternative)** — limitation recorded | Role, trust policy, zero inline policies and seven attachments verified; `iam:CreateUser` denied (16 Dec 2026, 13:07:55 UTC); from the instance, S3 list, EC2 describe and IAM list-users/list-roles/list-attached-role-policies were allowed, and organizations describe-organization was denied. The three `VocLabPolicy*` documents are refused by an explicit deny from `Pvoclabs1` (operator CLI, screenshot) and from `VocLabPolicy2` (EC2 role, text). Limitation: `LabRole` has seven managed policies, including EKS and ECR policies the application does not use, so it is broader than least privilege. No policy JSON is claimed as reviewed |
| R4 | Separate EBS volume, PostgreSQL on it, persistence across recreation and stop/start, snapshot and restore | **VERIFIED** | 10 GiB `gp3` encrypted at `/mnt/ebs-pgdata/pgdata` |
| R5 | Private S3, BPA 4/4, versioning, AES256, upload and retrieve, previous version, 300 s presigned URL | **VERIFIED** | Live in Phase 1; Phase 2 used mocked `boto3` unit tests only |
| R6 | Student Dockerfile, two Compose services, internal network, unpublished 5432, `.env.example`, health checks, two improvements with measurement | **VERIFIED** | Improvements: non-root `uid=10001` and Gunicorn; optimized image is 24 MB larger (330 MB against 306 MB) and its clean build was slower (48.9 s against 39.8 s); stated openly |
| R7 | Three or more CLI operations across two or more services, reusable script, CLI compared with console | **VERIFIED** | `aws_checks.sh`: 7 executed checks, 0 skipped, 3 services (EC2, S3, EBS), all succeeded (stored transcripts 7 Dec 2026 and 16 Dec 2026; `evidence/aws/r7_aws_checks_live_pass.txt`, `evidence/final_2026-12-16/aws_checks_2026-12-16_redacted.txt`). The 16 Dec caller identity is the local operator `voclabs` session, not the EC2 `LabRole`; the 16 Dec snapshot filter returned one snapshot (`snap-0a90528735b7dc78b`) and does not prove only one snapshot exists overall |
| R8 | Metrics and logs, failure diagnosis and recovery, cost estimate, safe cleanup | **VERIFIED** | Billing view is **REPORTED**; Cost Explorer is `Estimated: true` |

## 3. Verification tests T1–T8

| Test | Status |
|---|---|
| T1 reachability and real workflow | **VERIFIED** |
| T2 two containers cooperate | **VERIFIED** |
| T3 persistence | **VERIFIED** |
| T4 S3 privacy, versioning, presigned expiry | **VERIFIED** |
| T5 EBS snapshot and restore | **VERIFIED** |
| T6 network boundaries and IAM allow/deny | **VERIFIED** |
| T7 CLI automation | **VERIFIED** |
| T8 failure and recovery | **VERIFIED (with limitation)** |

T8 limitation: recovery of a stopped database is verified (503 → 200 in 13.45 s, data intact). In the 16 December 2026 local check, `docker kill` of the web container did not auto-restart it; `docker compose up -d` restored it. The cause was not captured with `docker inspect`.

## 4. Numbers used in the report, and their source

| Claim | Value | Source |
|---|---|---|
| Alembic revision | `9c4d1e7a3b2f` | Live `alembic_version` row, 14 Dec 2026 |
| Latest local suite | 89 passed, 0 failed, 0 skipped, 14 Dec 2026 | `evidence/pytest_final_2026-12-14.txt` |
| Clean-clone local suite | 89 passed in 69.97 s, 16 Dec 2026 | `evidence/final_2026-12-16/powershell_2026-12-16_redacted.txt` |
| Earlier local suite | 85 passed, 0 failed, 0 skipped, 13 Dec 2026 | `evidence/closure_validation_2026-12-13.txt` |
| Compose end-to-end, latest | 7/7 | same file |
| Phase 2 flow checks | 10/10 | same file |
| Earlier Compose end-to-end | 9/9, 10 Dec 2026 | `evidence/phase2_docker_e2e.txt` |
| Baseline image | 306 MB | `evidence/docker_measured_comparison.txt` |
| Optimized image, local | 330 MB | same file |
| Clean build time | baseline 39.8 s, optimized 48.9 s | same file |
| Rebuild after a one-line code change (median of 3 runs, 14 Dec 2026) | baseline 3.19 s, optimized 2.99 s | `evidence/docker_rebuild_timing_2026-12-14.txt` |
| Phase 2 image on EC2 | 215 MB | `evidence/aws/phase2_live_deployment_smoke.txt` |
| Build context | 719.34 MB → 16.05 kB (10 Dec 2026); earlier checkpoint 160.28 kB → 4.95 kB (3 Dec 2026) | `evidence/phase2_docker_e2e.txt`; Milestone B `evidence/docker_measured_comparison.txt` |
| Baseline database counts | `users=4 servers=6 bookings=0 attachments=0` | `evidence/aws/aws_audit_2026-12-14.txt` |
| Route tables | 3 records: public, private, automatic main | `evidence/aws/r2_route_tables.json` |
| Cost, actual configuration (taxes excluded) | 20 h: USD 2.89–3.39; 80 h: USD 5.69–6.19; 730 h: USD 35.98–36.48 per month; Milestone A hypothetical reference: USD 42.67 per month | `COST_ESTIMATE.md` |
| CloudWatch alarms | None found on 16 Dec 2026 (`describe-alarms` returned no output) | `evidence/final_2026-12-16/powershell_2026-12-16_redacted.txt` |
| AWS CLI automation, 16 Dec 2026 | AWS CLI v2.43.3; region `us-east-1`; caller identity local operator `voclabs` assumed-role session (not EC2 `LabRole`); 7 executed checks, 0 skipped, 3 services (EC2, S3, EBS); all succeeded | `evidence/final_2026-12-16/aws_checks_2026-12-16_redacted.txt` |
| Snapshot filter result, 16 Dec 2026 | One completed snapshot returned by `tag:Project=CSE363`: `snap-0a90528735b7dc78b` (7 Dec 2026). Does not prove only one snapshot exists overall | same |
| S3 listing, 16 Dec 2026 | One object: `deployment/university-cloud-resource-portal.zip`, 150,691,987 bytes (about 150.7 MB); versioning Enabled; Block Public Access all four `true`; contents not checked | same |

## 5. Human actions before upload

1. Print `CONTRIBUTION_LOG.md` §9 and collect the seven handwritten signatures. The IDs and the log preparation date are written; the submission date stays blank until submission. Keep IDs out of any public copy.
2. The R3 screenshots are supplied: `evidence/aws/r3_operator_policy_read_denied.png` and the redacted 16 December 2026 copies in `evidence/final_2026-12-16/`. Check that the account number, names, tokens and request IDs are hidden. Do not take a new picture, and never run `aws iam create-user`.
3. Ask the instructor in writing to confirm the R3 role-breadth limitation: R3 is met through the brief alternative (pre-provisioned role plus a proven denied `iam:CreateUser`), and `LabRole` is broader than least privilege.
4. Read the report once as a team. Every member must be able to defend the section assigned to them.
5. Re-read the public IP before any live demonstration. It changed on every stop and start.
6. The instructor added the seventh member; written confirmation: to be attached. If the written instructor confirmation of the seven-member roster is not in hand, request it before submission. This package does not claim that a written record is already stored.
7. Run `MANUAL_VERIFICATION_GUIDE.md` from step 1 to step 18 once, on the day before the demo.

## 6. What this package deliberately does not claim

- No formal Milestone B acceptance or grade record.
- No reviewed IAM policy JSON for `LabRole`, and no claim that `LabRole` is least privilege; it has seven managed policies, including EKS and ECR policies the application does not use.
- No claim that the CloudWatch alarm in the reference estimate was deployed; `describe-alarms` returned no metric alarms on 16 December 2026.
- No claim that owner-reported 16 December 2026 items have saved files; they are labelled owner-reported in `evidence/final_2026-12-16/VERIFICATION_SUMMARY_2026-12-16.md`.
- No claim that the oversized-upload browser response is verified by a file: the 16 December 2026 connection-aborted page is owner-reported, and the automated test accepts either HTTP 413 or the message `exceeds the maximum size`.
- No claim that the 16 December 2026 `aws_checks.sh` output proves the EC2 `LabRole` ran the commands (it is the local operator `voclabs` session), that only one snapshot exists overall, that ports 22 and 5432 are blocked (separate network evidence covers that), that the 150.7 MB S3 archive contents were checked, that an attachment was uploaded or downloaded, or that snapshot restore was tested on 16 December 2026.
- No invoice, and no proof that consumption is zero.
- No live S3 upload during Phase 2.
- No image size reduction. The optimized image is larger.
- No claim that Terraform originally created all existing infrastructure; the saved plan is a refresh of existing resources.
- No fixed EC2 launch date; the recorded `LaunchTime` conflicts with the 7 December records.
- No claim that the past-start rule is a database constraint. It is an application-level check; a direct SQL insert can still create a past-dated pending row.
- No student names, IDs, tasks, dates or signatures that the evidence does not support.
- No record of instructor approval for the deviations from the Milestone A proposal (SSH closed, Terraform extension).
