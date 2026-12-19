# Final verification run — claim status, 16 December 2026

**Status words:** **FILE-VERIFIED** — a saved file in this folder shows the result. **OWNER-REPORTED** — stated in the owner's notes, with no saved file in today's evidence. **PARTIAL** — part of the claim is shown by a file and part is owner-reported.

All files in this folder are redacted copies; see `REDACTION_NOTE.md`.

## 1. Local checks

| Claim from the owner's notes | Status | What the saved file shows |
|---|---|---|
| Docker 29.9.3, Compose v5.7.0 | FILE-VERIFIED | `docker --version` → 29.9.3; `docker compose version` → v5.7.0 (local machine). The EC2 host reports Docker 25.0.14 and Compose v5.8.1 in `session_manager_2026-12-16_redacted.txt`. |
| Clean clone from GitHub | FILE-VERIFIED | `git clone` into a new folder; repository files present. Clone URL owner name is redacted in the copy. |
| Web and db healthy; db not published | FILE-VERIFIED | `docker compose ps`: both `Up (healthy)`; db shows `5432/tcp` with no host mapping; web on host port 8082. |
| Migrations and seed OK | FILE-VERIFIED | `flask db upgrade` applied `2b0258b11c6b` then `9c4d1e7a3b2f`; `flask portal seed` created 4 users and 6 servers. |
| 89 tests passed (69.97 s) | FILE-VERIFIED | `89 passed in 69.97s (0:01:09)` against a disposable `cloud_portal_test` database. |
| Booking, approval, rejection, overlap conflict and attachment OK | OWNER-REPORTED | The saved file shows the final `booking_requests` rows (1 approved, 2 rejected, 3 approved), but not the booking, approval, rejection, overlap-conflict or attachment actions. Earlier package runs cover these actions on other dates. |
| Student on admin page 403; other student's booking 404; admin on student page 403; anonymous redirected to login | OWNER-REPORTED | No file in today's evidence shows these browser checks. Earlier package runs cover the same controls on other dates. |
| Persistence after `compose down` (no `-v`) and `up`: bookings 1 approved, 2 rejected, 3 approved | FILE-VERIFIED | `docker compose down`, then `up -d`, then `select id, status from booking_requests` returned the same three rows. |
| db stopped → `/healthz` 503; db started → 200 | FILE-VERIFIED | `{"status":"database unavailable"}` HTTP 503; after `start db`, `{"status":"ok"}` HTTP 200. |
| After `docker kill` the web container did not restart by itself | FILE-VERIFIED | After `docker kill` and 15 s, `docker compose ps` showed only db and `/healthz` returned nothing; `docker compose up -d` started web again and `/healthz` returned 200. `compose.yaml` declares `restart: unless-stopped`; the observed behaviour is recorded as a limitation. |
| A connection-aborted page appeared during the oversized-upload test | OWNER-REPORTED | No file in today's evidence. |

## 2. AWS checks (read-only)

| Claim from the owner's notes | Status | What the saved file shows |
|---|---|---|
| `t3.medium`, `us-east-1a`, IMDSv2 required, `LabInstanceProfile` attached | FILE-VERIFIED | Describe-instances table: `t3.medium`, `us-east-1a`, `required`, `running`, public IP `18.209.106.111`; instance profile ARN ends in `LabInstanceProfile`. `LaunchTime` is `2026-12-16T11:00:33+00:00`; earlier records conflict, so the launch date stays unresolved. |
| Subnets `10.0.1.0/24` public and `10.0.2.0/24` private; route tables as designed | FILE-VERIFIED | Describe-subnets returns both CIDRs in `us-east-1a`; describe-route-tables returns the public table (local + Internet Gateway) and the private table (local only). The automatic main table is not returned by the name filter. |
| Security group TCP 80 only; from outside 80 open, 22 and 5432 closed | FILE-VERIFIED | Security group table: TCP 80 from `0.0.0.0/0` only; `Test-NetConnection` port 80 `True`, port 22 `False`, port 5432 `False`. |
| EBS 8 GiB and 10 GiB gp3, encrypted; data volume `DeleteOnTermination=false`; mounted ext4 at `/mnt/ebs-pgdata` with fstab entry | FILE-VERIFIED | Describe-volumes: 8 GiB gp3 encrypted `/dev/xvda` delete-on-termination true; 10 GiB gp3 encrypted `/dev/sdf` delete-on-termination false. Session Manager: `findmnt` `/mnt/ebs-pgdata` `/dev/nvme1n1` ext4; `df -h` 9.8G; `/etc/fstab` UUID entry. |
| S3 public access block all true, versioning enabled, AES256, anonymous request 403 | FILE-VERIFIED | `get-public-access-block` all four true; `get-bucket-versioning` Enabled; `get-bucket-encryption` AES256; anonymous bucket URL HTTP 403. |
| Live workflow: booking with a PDF, object stored under `attachments/`, approved, opened by presigned URL; after expiry AccessDenied "Request has expired" (expires 12:41:51Z) | PARTIAL / OWNER-REPORTED | The S3 listing shows `attachments/df6c975cfc064bc29610b42afd87427e.pdf`, 228,849 bytes, LastModified `2026-12-16 14:33:46` (local time in the CLI output). No saved file shows the approval, the presigned URL, the expiry time `12:41:51Z` or the `Request has expired` response. |
| Two completed snapshots (7 and 12 Dec); only one carries the project tag | FILE-VERIFIED (filter result) / tag value not shown | PowerShell `describe-snapshots` shows two completed 10 GiB snapshots: `snap-0dc4ff5953475a71d` (2026-12-12T20:36:13Z) and `snap-0a90528735b7dc78b` (2026-12-07T22:51:27Z). `aws_checks_2026-12-16_redacted.txt` shows the `tag:Project=CSE363` filter returned one completed snapshot, `snap-0a90528735b7dc78b`; it does not show tag values and does not prove only one snapshot exists overall. Earlier `evidence/aws/r8_final_snapshots.json` records `Project=CSE363` on `snap-0a90528735b7dc78b`. |
| `scripts/aws_checks.sh`: 7 checks succeeded | FILE-VERIFIED | `aws_checks_2026-12-16_redacted.txt`: AWS CLI v2.43.3, region `us-east-1`, caller identity is the local operator's `voclabs` assumed-role session (not the EC2 `LabRole`); `Summary: executed_checks=7, skipped_sections=0, services_checked=3 (EC2 S3 EBS)`; `aws_checks: all executed commands succeeded`. See §2.1 for limits. |
| `docker stats` and EC2 CPU metrics captured | FILE-VERIFIED | Session Manager: `docker stats --no-stream` and `free -h`; PowerShell: `get-metric-statistics` CPUUtilization datapoints. |
| `describe-alarms` returned nothing | FILE-VERIFIED | Two `aws cloudwatch describe-alarms` calls returned no output (no metric alarms listed). |
| Not repeated today: snapshot restore, S3 versioning demo, database failure on EC2 | FILE-VERIFIED (no new files) | Original evidence dates are kept: T5 snapshot restore 7 Dec 2026; T4 S3 versioning 7 Dec 2026; live T8 database failure 7 Dec 2026 (project evidence index; the transcript itself has no date). |

### 2.1 AWS CLI automation check (`scripts/aws_checks.sh`, 16 December 2026)

Source: `aws_checks_2026-12-16_redacted.txt` (redacted copy of `aws_checks_2026-12-16_owner-provided.txt`). The output contains no execution timestamp; the date comes from the owner-provided file name. The transcript also contains an earlier command line with a typo (`Git Bascd`) that failed because the script was not found; the next command changed to the project folder and ran the script successfully.

| Check | Result |
|---|---|
| Tool and region | AWS CLI `aws-cli/2.43.3`; region `us-east-1`. |
| Caller identity | `arn:aws:sts::<AWS_ACCOUNT_ID>:assumed-role/voclabs/<LAB_USER>=<PERSONAL_NAME>`. This is the **local operator's `voclabs` session**, not the EC2 `LabRole`. |
| EC2 instance | `i-0bc74fff2cdfe0f17` `running`, `t3.medium`, `us-east-1a`, security group `portal-web`, `LabInstanceProfile` attached; public IPv4 present (redacted). |
| EC2 status checks | Instance `ok`, state `running`, system `ok`. |
| EBS volumes | Two attached `gp3` volumes: `/dev/xvda` `vol-0daae1de79e5263a8` 8 GiB `in-use`; `/dev/sdf` `vol-003dc4ec99ae8426f` 10 GiB `in-use`. |
| EBS snapshots | The `tag:Project=CSE363` filter returned one completed snapshot: `snap-0a90528735b7dc78b` from `vol-003dc4ec99ae8426f`, `completed`, start `2026-12-07T22:51:27.013000+00:00`, description `cloud-portal db backup 20261207-2251`. This does not prove that only one snapshot exists overall. |
| S3 object listing | Completed successfully; one object listed: `deployment/university-cloud-resource-portal.zip`, 150,691,987 bytes (about 150.7 MB), timestamp `2026-12-06 22:47:11` as printed by the CLI (time zone not stated). The contents of the archive were not checked. |
| S3 versioning | `Enabled`. |
| S3 Block Public Access | All four settings `true`. |
| Summary | `executed_checks=7, skipped_sections=0, services_checked=3 (EC2 S3 EBS)`; `aws_checks: all executed commands succeeded`. |

**Limits of this output.** It does not show that the EC2 `LabRole` ran the commands. It does not prove that only one snapshot exists overall (the 15 December audit found two; the other carries a different `Project` tag value). It does not test ports 22 and 5432; the separate network evidence covers those claims. It does not show the contents of the 150.7 MB archive. It does not show an attachment upload or download. It does not test snapshot restore. The object listing shows one object; a later part of the PowerShell transcript lists the attachment object `attachments/df6c975cfc064bc29610b42afd87427e.pdf` (228,849 bytes, `2026-12-16 14:33:46` local time) as well as the deployment ZIP. The new output has no timestamp, so it does not prove the bucket has only one object overall.

## 3. IAM checks from the EC2 instance

| Claim from the owner's notes | Status | What the saved file shows |
|---|---|---|
| S3 list, EC2 describe, IAM list-users, list-roles and list-attached-role-policies ALLOWED | FILE-VERIFIED | Session Manager transcript and screenshots: each command printed `ALLOWED`; `aws sts get-caller-identity` shows `assumed-role/LabRole/<instance-id>`. |
| `organizations describe-organization` AccessDenied | FILE-VERIFIED | `FAILED` with `AccessDeniedException` for `DescribeOrganization`. |
| `iam create-user` AccessDenied at 13:07:55 UTC | FILE-VERIFIED | `date -u` → `Wed Dec 16 13:07:55 UTC 2026`; `AccessDenied` for `iam:CreateUser` ("no identity-based policy allows the iam:CreateUser action"). |
| `LabRole` has 7 attached policies and no inline policies, including EKS and ECR policies the app does not use | FILE-VERIFIED | Table lists 3 `VocLabPolicy*` and 4 AWS-managed policies (`AmazonSSMManagedInstanceCore`, `AmazonEKSClusterPolicy`, `AmazonEC2ContainerRegistryReadOnly`, `AmazonEKSWorkerNodePolicy`); `ListRolePolicies` table is empty. |

## 4. Points where the notes and the files differ or need a label

1. **`aws_checks.sh` today:** the new file `aws_checks_2026-12-16_redacted.txt` now shows the 16 December 2026 run: 7 executed checks, 0 skipped, 3 services (EC2, S3, EBS), all succeeded. The caller identity is the local operator's `voclabs` session, not the EC2 `LabRole`. The earlier transcript `evidence/aws/r7_aws_checks_live_pass.txt` remains the stored proof of the 7 December 2026 run with the EC2 `LabRole` identity.
2. **Snapshot tag:** the PowerShell file shows two completed snapshots but no tags. The new `aws_checks` file shows one snapshot returned by the `tag:Project=CSE363` filter (`snap-0a90528735b7dc78b`), which matches earlier evidence. It does not prove that only one snapshot exists overall; the 15 December audit found two, and the other snapshot has a different `Project` tag value.
3. **S3 object listing:** the new `aws_checks` file lists one object (`deployment/university-cloud-resource-portal.zip`, 150,691,987 bytes). The later part of the PowerShell transcript lists the attachment object too (`attachments/df6c975cfc064bc29610b42afd87427e.pdf`, 228,849 bytes, `2026-12-16 14:33:46` local time). The new output has no timestamp, so the order is not proven; it does not prove the bucket has only one object overall.
4. **Presigned expiry:** today's file shows the uploaded PDF object under `attachments/`, but no file shows the presigned URL, the expiry time `12:41:51Z` or the `Request has expired` response. That part is **owner-reported**.
5. **Local workflow and browser role checks:** today's file shows the final booking rows and health checks, but not the booking/approval/rejection/overlap/attachment actions or the 403/404/redirect browser checks. Those parts are **owner-reported** for today.
6. **Oversized upload:** the connection-aborted page is **owner-reported**; no file.
7. **Docker versions:** 29.9.3 / v5.7.0 are the local machine versions. The EC2 host reports Docker 25.0.14 / Compose v5.8.1.
8. **`docker kill` observation:** the file confirms the web container did not restart by itself after `docker kill`; `docker compose up -d` restored it. This is recorded as an observed limitation.
9. **LaunchTime:** today's file reports `2026-12-16T11:00:33+00:00` and public IP `18.209.106.111`. Earlier records conflict; the launch date remains unresolved.
