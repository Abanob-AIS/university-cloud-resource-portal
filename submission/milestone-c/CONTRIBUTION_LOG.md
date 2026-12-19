# Individual Contribution Log — CSE363 University Cloud Resource Management Portal

**Roster source:** Milestone A proposal, 5 December 2026, revised seven-member team list. The instructor added the seventh member (written confirmation: to be attached).
**Work period:** 1 December 2026 – 16 December 2026.
**Log preparation date:** 16 December 2026.
**Actual submission date:** blank until submission.
**Status:** planned responsibilities from the Milestone A proposal · one actual contribution confirmed · six actual-contribution blocks `To be completed by the member` · signatures `BLANK — HANDWRITTEN AT SUBMISSION`.

---

## How to complete this log

1. Each member fills only their own "ACTUAL contribution" block: Tasks done / Date(s) / Commit hash or evidence file / How I can demonstrate it in the discussion. Put work in only where you did it.
2. Each member also runs the verification steps of their own area (see `MANUAL_VERIFICATION_GUIDE.md`), saves the command output as a file named `evidence/member_<name>_<area>_<date>.txt`, and commits it under their own git identity.
3. The planned responsibilities below are copied from the Milestone A proposal (5 December 2026). A planned allocation is not proof that the named person did the work, so the two are kept apart.

---

## 1. Ahmed Tariq (University ID 23101354)

**Lead area:** Solution architect / researcher
**Planned responsibilities (Milestone A proposal):** problem framing, three researched design decisions, alternatives, sources, justification, architecture diagram, trade-off analysis, integration review, and proposal preparation.
**Package artifacts for this area:** `architecture/aws_deployed_architecture.mmd`, `.svg`, `.png`, `architecture/ARCHITECTURE_OVERVIEW.md`; report §3 and §7 (three engineering decisions) and the reference list.

**ACTUAL contribution — To be completed by the member**

| Field | Entry |
|---|---|
| Tasks done | |
| Date(s) | |
| Commit hash or evidence file | |
| How I can demonstrate it in the discussion | |

## 2. Abanob Yousry Fahmy (University ID 23101861)

**Lead area:** AWS compute & EBS
**Planned responsibilities (Milestone A proposal):** EC2 launch/configuration, AMI, instance type, server bootstrap, application deployment, EBS creation, attachment, mounting, snapshots, restoration, and persistence testing.
**Package artifacts for this area:** `evidence/aws/r1_*`, `evidence/aws/r4_*`, `evidence/t3_persistence_recreation.txt`, `evidence/aws/t5_live_ebs_snapshot_and_restore.txt`, `evidence/aws/r8_final_snapshots.json`; `../../scripts/mount_ebs.sh`, `backup.sh`, `restore_snapshot.sh`; report §6.1 and §6.3.

**ACTUAL contribution — confirmed by the project owner**

| Field | Entry |
|---|---|
| Tasks done | Carried out the technical implementation during the two-week period: AWS compute and EBS work, VPC/security-group work, S3 and IAM evidence capture, the Docker and Compose build, deployment of the containers to EC2, the Phase 2 application work and integration, the test and evidence runs, and the assembly of the packages. |
| Date(s) | 1 December 2026 – 14 December 2026 |
| Commit hash or evidence file | Git history records a single author name (`Abanob`); all live AWS runs were executed from his Learner Lab session. |
| How I can demonstrate it in the discussion | To be completed by the member |

## 3. Peter Moawad Mgdalla (University ID 23101374)

**Lead area:** AWS networking & security
**Planned responsibilities (Milestone A proposal):** custom VPC, public/private subnets, route tables, Internet Gateway, Security Group rules, with Mostafa testing network paths (T6).
**Package artifacts for this area:** `evidence/aws/r2_route_tables.json`, `evidence/aws/r2_security_group.json`, `evidence/aws/t6_*`, `evidence/aws/aws_audit_2026-12-14.txt`; report §6.1.

**ACTUAL contribution — To be completed by the member**

| Field | Entry |
|---|---|
| Tasks done | |
| Date(s) | |
| Commit hash or evidence file | |
| How I can demonstrate it in the discussion | |

## 4. Samira Saed Antar (University ID 23101395)

**Lead area:** Identity & S3
**Planned responsibilities (Milestone A proposal):** LabInstanceProfile/LabRole verification, IAM permission matrix, denied-action test, S3 bucket, versioning, Block Public Access, and presigned URLs.
**Package artifacts for this area:** `evidence/aws/r3_iam_and_system_stats.txt`, `evidence/aws/r3_labrole_policy.txt`, `evidence/aws/r3_operator_policy_read_denied.png`, `evidence/aws/r5_*`, `evidence/aws/t4_*`; `../../app/services/s3_service.py`; report §6.2 and §6.4.

**ACTUAL contribution — To be completed by the member**

| Field | Entry |
|---|---|
| Tasks done | |
| Date(s) | |
| Commit hash or evidence file | |
| How I can demonstrate it in the discussion | |

## 5. Ahmed Yehia Salem (University ID 21100913)

**Lead area:** Docker & deployment
**Planned responsibilities (Milestone A proposal):** Dockerfile, Docker Compose, Flask/PostgreSQL integration, environment configuration, health checks, and image quality improvements.
**Package artifacts for this area:** `../../Dockerfile`, `../../Dockerfile.baseline`, `../../compose.yaml`, `../../compose.ec2.yaml`, `../../.dockerignore`, `../../scripts/deploy.sh`; `evidence/docker_measured_comparison.txt`, `evidence/phase2_docker_e2e.txt`, `evidence/aws/phase2_live_deployment_smoke.txt`; report §5.

**ACTUAL contribution — To be completed by the member**

| Field | Entry |
|---|---|
| Tasks done | |
| Date(s) | |
| Commit hash or evidence file | |
| How I can demonstrate it in the discussion | |

## 6. Hana Hany (University ID 23100211)

**Lead area:** Automation & cost
**Planned responsibilities (Milestone A proposal):** AWS CLI scripts, monitoring, CloudWatch/docker stats/logs, AWS Pricing Calculator estimate, credit tracking, and cleanup checklist.
**Package artifacts for this area:** `../../scripts/aws_checks.sh`, `../../scripts/cleanup_checklist.sh`; `evidence/aws/r7_*`, `evidence/aws/r8_live_light_load_test.txt`, `evidence/aws/j_cost_explorer.json`; `COST_ESTIMATE.md`; report §6.5 and §10.

**ACTUAL contribution — To be completed by the member**

| Field | Entry |
|---|---|
| Tasks done | |
| Date(s) | |
| Commit hash or evidence file | |
| How I can demonstrate it in the discussion | |

## 7. Mostafa Ibrahem Hasona (University ID 20100257)

**Lead area:** Testing & documentation (owns T1–T8, README, report)
**Planned responsibilities (Milestone A proposal):** T1–T8 test cases, execution, results, evidence, network testing support, README, report, and contribution log.
**Package artifacts for this area:** `../../tests/`; `evidence/pytest_full_run.txt`, `evidence/pytest_final_2026-12-14.txt`, `evidence/closure_validation_2026-12-13.txt`, `evidence/phase2_docker_e2e.txt`, and the T1–T8 transcripts in `evidence/` and `evidence/aws/`; `README.md`, `MANUAL_VERIFICATION_GUIDE.md`, `FINAL_CHECKLIST.md`, the report, and this log.

**ACTUAL contribution — To be completed by the member**

| Field | Entry |
|---|---|
| Tasks done | |
| Date(s) | |
| Commit hash or evidence file | |
| How I can demonstrate it in the discussion | |

---

## 8. What the evidence can and cannot prove

**Can prove.** Every artifact cited in this log exists in this package, is date-stamped, and supports the statement in the report.

**Cannot prove.** The repository history in this workspace records a **single author name** (`Abanob`) across its commits. Git therefore cannot separate one member's work from another's. All live AWS runs came from **one Learner Lab account and session**, owned by one member.

**Therefore.** Only one actual contribution is confirmed at the time of writing: the technical implementation and integration by Abanob Yousry Fahmy, as stated by the project owner. The other six blocks stay `To be completed by the member`. This log does not invent tasks, dates, commits or signatures, and it does not claim that the six other members implemented technical components.

**Ownership of the whole project stays with the team.** The seven members remain the authors of the submission. A single confirmed implementer does not reduce the roster, and no member is removed.

## 9. Verification statement

Each member confirms by signature that they:

1. took part in the work listed against their name;
2. reviewed the deliverables assigned to them;
3. can explain and defend those deliverables in the discussion and demonstration;
4. have read `AI_ASSISTANCE_DECLARATION.md` and agree with it.

Each member also corrects their own block in §1–§7 at signature if the planned responsibility differs from the work they actually did.

**Signatures.** The log preparation date is written above. The submission date field stays **blank** until the paper is submitted. Each member signs the printed page by hand.

| # | Name | University ID | Signature | Submission date |
|---|---|---|---|---|
| 1 | Ahmed Tariq | 23101354 | | |
| 2 | Abanob Yousry Fahmy | 23101861 | | |
| 3 | Peter Moawad Mgdalla | 23101374 | | |
| 4 | Samira Saed Antar | 23101395 | | |
| 5 | Ahmed Yehia Salem | 21100913 | | |
| 6 | Hana Hany | 23100211 | | |
| 7 | Mostafa Ibrahem Hasona | 20100257 | | |

No member signs for another member, and no agent signs for a member. This log does not claim that all seven members have already reviewed or accepted it.

**Roster follow-up.** The project owner states that the instructor added the seventh member (written confirmation: to be attached). If the written instructor confirmation of that roster is not in hand, obtain it before submission. This log does not claim that a written record is already stored.

## 10. Student identification fields

University IDs belong in the private submission only. The seven IDs above are copied from the Milestone A proposal (5 December 2026) and are filled in. They stay out of any public copy.
