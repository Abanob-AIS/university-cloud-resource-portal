# Manual Verification Guide — CSE363 University Cloud Resource Management Portal

**Purpose:** check every requirement by hand, once, before the discussion and the live demo.
**Owner of the run:** one member drives. One other member watches and writes the result.
**Total time:** about 90 minutes on a prepared laptop. Allow 150 minutes for the first run, because of the image build and the AWS session start.

**Safety rules for the whole run**

1. Use synthetic accounts and synthetic data only.
2. Do not show `.env`, a real password or an access key on screen.
3. Write the result of each step in the last column: pass or fail, with the time.
4. If a step fails, stop and fix it. Do not skip to the next step.
5. **Never run a write operation on AWS during this run.** No `create-*`, no `delete-*`, no `attach-volume`, no `modify-*`, no `terraform apply`, no snapshot creation and no EBS detach.
6. Do not stop, start or replace the live database container or the live EBS data volume. Database failure and recovery are exercised on the **local** stack only, and the production run is reviewed from its stored transcript.

| Category | Steps | Time | Needs AWS session |
|---|---|---|---|
| A. Local and reversible | 1–7 | 45 min | no |
| B. AWS read-only | 8–12 | 25 min | yes |
| C. Historical evidence review — do not rerun on production | 13–16 | 15 min | no |
| D. Human-only pending evidence | 17–18 | 5 min | no |

---

## A. Local and reversible

### Step 1 — Start the local stack (12 min, first time 20)

```bash
# Run from the repository root.
cp .env.example .env      # fill SECRET_KEY, POSTGRES_PASSWORD, seed passwords
docker compose up -d --build
docker compose exec -T web flask db upgrade
docker compose exec -T web flask portal seed
```

**Expected:** the build ends with no error; `flask db upgrade` reports head `9c4d1e7a3b2f`; the seed prints the number of rows it created. Everything here is local Docker and can be undone.

### Step 2 — Two containers, one network, no published database port (4 min)

```bash
docker compose ps
docker compose port web 80
docker compose port db 5432
```

**Expected:** `web` and `db` both `Up (healthy)`. Port 80 is published. The `db` port command prints nothing, because 5432 is not published to the host. Requirement R6, test T2.

### Step 3 — One real workflow, end to end (10 min)

1. Open `http://127.0.0.1/` and log in as the seeded administrator.
2. On `/admin/servers`, note one server and its state.
3. Log in as the seeded student. Create a request on that server with a future UTC window and attach one small file.
4. Log out and back in as the administrator. Approve the request on `/admin/bookings`.
5. Create a second request that overlaps the approved window, then approve it.

**Expected:** the first request becomes `Approved`. The overlapping approval is refused with a clear message, and the database keeps one approved row. That refusal is the exclusion constraint, not a browser check. Test T1.

The form rejects a start time earlier than the current UTC time with a clear message. A start equal to the current UTC instant is accepted. The service also rejects an end that is not later than the start, an empty purpose, a maintenance server, and an approved overlap.

### Step 4 — Persistence after container recreation (4 min)

```bash
docker compose rm -sf web
docker compose up -d web
docker compose exec -T db psql -U portal -d cloud_portal -c "select count(*) from booking_requests;"
```

**Expected:** the count is the same as before the removal. The data lives in the volume, not in the container. Test T3.

### Step 5 — Full test suite (5 min)

```bash
# Start a disposable PostgreSQL container (Compose does not publish port 5432).
docker run -d --name cse363-test-db \
  -e POSTGRES_USER=portal -e POSTGRES_PASSWORD=devtest -e POSTGRES_DB=cloud_portal_test \
  -p 127.0.0.1:5439:5432 postgres:16-alpine
docker exec cse363-test-db pg_isready -U portal -d cloud_portal_test

# Run from the repository root.
TEST_DATABASE_URL=postgresql+psycopg2://portal:devtest@127.0.0.1:5439/cloud_portal_test \
  pytest -q

# Remove the disposable test container when finished.
docker rm -f cse363-test-db
```

**Expected:** `89 passed`. The database name must end in `_test`, or a guard stops the run.

### Step 6 — Measured image comparison (8 min)

```bash
docker compose build web
docker images | grep -E "portal|web"
docker build -f Dockerfile . 2>&1 | grep -i "transferring context"
```

**Expected:** the optimized image is about 330 MB and the baseline about 306 MB; the build context is about 16 kB. **The optimized image is larger.** Say this out loud in the demo; the report states it too. Requirement R6, test T1.

### Step 7 — Local database failure and recovery (4 min)

Local Docker only. This does **not** touch the EC2 host or the production container.

```bash
docker compose stop db
for i in $(seq 1 12); do
  code=$(curl -s -o /dev/null -w "%{http_code}" http://127.0.0.1/healthz)
  echo "$i $code"; [ "$code" = "503" ] && break; sleep 2
done

docker compose start db
for i in $(seq 1 30); do
  code=$(curl -s -o /dev/null -w "%{http_code}" http://127.0.0.1/healthz)
  echo "$i $code"; [ "$code" = "200" ] && break; sleep 2
done
```

**Expected:** `503` while the database is down, then `200` after the restart. The loop waits up to 60 seconds, because the measured production recovery was **13.45 seconds** and a fixed 8-second sleep is not enough. Test T8, on the local stack.

---

## B. AWS read-only

Start the Learner Lab session first. Expect about 4 minutes before the credentials are usable. **Every command below is read-only.**

### Step 8 — Identity and resources (5 min)

```bash
aws sts get-caller-identity
aws ec2 describe-instances --query "Reservations[].Instances[].[InstanceId,InstanceType,State.Name,PublicIpAddress]" --output table
aws ec2 describe-volumes --query "Volumes[].[VolumeId,Size,VolumeType,Encrypted]" --output table
aws ec2 describe-route-tables --query "RouteTables[].[RouteTableId,VpcId]" --output table
```

**Expected:** one `t3.medium` in state `running`; the 10 GiB `gp3` data volume with `Encrypted` true; **three** route tables (public, private, main). Requirements R1, R4, R2.

### Step 9 — Network boundaries, one allowed and two blocked (6 min)

```bash
curl -sSI http://<PUBLIC_IP>/healthz | head -n 1
curl -sS --connect-timeout 5 telnet://<PUBLIC_IP>:5432
curl -sS --connect-timeout 5 telnet://<PUBLIC_IP>:22
```

**Expected:** `HTTP/1.1 200`. Both other attempts fail or time out. These are the three paths that R2 and T6 require. Record the three lines of output.

### Step 10 — The allowed application path with real data (6 min)

Open `http://<PUBLIC_IP>/` in a browser. Log in with a synthetic account. Create one request and read it back from the list.

**Expected:** the page answers on port 80 and the new row appears. This is T1 on EC2, not on localhost.

### Step 11 — R3: the denied read, read-only (5 min)

```bash
aws iam get-policy --policy-arn arn:aws:iam::<ACCOUNT>:policy/<VocLabPolicy1-ARN>
aws iam list-policy-versions --policy-arn arn:aws:iam::<ACCOUNT>:policy/<VocLabPolicy1-ARN>
```

**Expected:** `AccessDenied` on both calls, with `explicit deny in an identity-based policy: .../Pvoclabs1`. These are read operations only. **Do not run `aws iam create-user`** and do not create or delete any IAM identity.

R3 is met through the brief alternative: the pre-provisioned `LabInstanceProfile`/`LabRole` is attached, credentials are keyless through IMDSv2, and `iam:CreateUser` is denied. The limitation is that `LabRole` has seven managed policies, including EKS and ECR policies the application does not use, so it is broader than least privilege. The 16 December 2026 run is stored in `evidence/final_2026-12-16/`: from the instance, S3 list, EC2 describe and IAM list-users/list-roles/list-attached-role-policies were allowed; organizations describe-organization and iam create-user were denied (create-user at 13:07:55 UTC).

The screenshots needed for the discussion are already supplied and stored (sanitised) as `evidence/aws/r3_operator_policy_read_denied.png` and in `evidence/final_2026-12-16/`. Show those files; do not take a new picture of a write attempt.

### Step 12 — S3 configuration, read-only (3 min)

```bash
aws s3 ls s3://<BUCKET>/ --recursive | head
aws s3api get-bucket-versioning --bucket <BUCKET>
aws s3api get-public-access-block --bucket <BUCKET>
```

**Expected:** objects listed, versioning `Enabled`, all four Block Public Access flags `true`. Do not upload, overwrite or delete an object. Test T4.

---

## C. Historical evidence review — do not rerun on production

Open each transcript and read it with the team. Do not repeat these actions on the live system.

### Step 13 — IAM denial, both identities (5 min)

- Operator CLI screenshot: `evidence/aws/r3_operator_policy_read_denied.png` — `GetPolicy` and `ListPolicyVersions` both denied for `VocLabPolicy1` by `Pvoclabs1`. This is the operator profile, not the EC2 role.
- EC2 `LabRole`: `evidence/aws/r3_labrole_policy.txt` §7 — the same calls denied on the instance by `VocLabPolicy2`.
- Control: §8 of the same file shows an AWS-managed policy read that **succeeded**.

Requirement R3 is met through the brief alternative. Limitation: `LabRole` is broader than least privilege (seven managed policies, including EKS and ECR policies the application does not use). The policy JSON remains blocked.

### Step 14 — EBS snapshot and restore (4 min)

Read `evidence/aws/t5_live_ebs_snapshot_and_restore.txt` and `evidence/aws/r8_final_snapshots.json`.

**Expected:** a snapshot cloned to a temporary volume, mounted read-only, and checked in an isolated PostgreSQL container; two snapshots at `completed` 100%.

**Do not** run `scripts/restore_snapshot.sh` on the live host, and do not create a new billable snapshot or volume. All of that was already done and recorded.

### Step 15 — Production database failure and recovery (3 min)

Read `evidence/aws/t8_live_ec2_failure_recovery.txt`.

**Expected:** `/healthz` 503 while the database container was stopped, 200 after the restart, data intact, recovery in 13.45 seconds.

**Do not** stop the live database container to repeat this. The local exercise in step 7 covers the same logic safely.

### Step 16 — S3 versioning and presigned expiry (3 min)

Read `evidence/aws/t4_live_s3_versioning.txt` and `evidence/aws/t4_live_s3_presign_expiry.txt`.

**Expected:** two versions kept, version 1 still readable, presigned link 200 at T=0 and 403 at T=308 s, anonymous 403. No new object is needed to show this.

---

## D. Human-only pending evidence

### Step 17 — Signatures (3 min)

Print `CONTRIBUTION_LOG.md` §9 and collect the seven handwritten signatures. The IDs are filled in; the submission date stays blank until submission.

### Step 18 — Instructor confirmation and final read (2 min)

Ask the instructor in writing for confirmation on the R3 role-breadth limitation (R3 is met through the brief alternative; the policy JSON is blocked) and on the seven-member roster (the generic brief states six students). Then read the report once as a team. Every member must be able to defend the section assigned to them.

---

## Result sheet

| Step | Requirement or test | Result | Time |
|---|---|---|---|
| 1–2 | R6, T2 | | |
| 3 | R6, T1 | | |
| 4 | R4, T3 | | |
| 5 | test suite | | |
| 6 | R6 measured comparison | | |
| 7 | T8 on the local stack | | |
| 8 | R1, R2, R4 | | |
| 9 | R2, T6 | | |
| 10 | T1 on EC2 | | |
| 11 | R3 (brief alternative; limitation recorded) | | |
| 12 | R5, T4 | | |
| 13 | R3 historical evidence | | |
| 14 | R4, T5 historical | | |
| 15 | R8, T8 historical | | |
| 16 | R5, T4 historical | | |
| 17–18 | human sign-off | | |

## If time is short

Run steps 2, 3, 7, 9 and 11. That is about 30 minutes and covers the two containers, one workflow, a local failure and recovery, the network boundary and the IAM deny. Steps 5, 12 and 14–16 have stored transcripts, so they can be shown from the package.

## Cleanup after the run

```bash
docker compose down            # local stack only
```

Nothing on AWS is deleted by this guide. `scripts/cleanup_checklist.sh` only lists resources and prints manual steps; it never deletes. The human operator decides on any teardown after grading.
