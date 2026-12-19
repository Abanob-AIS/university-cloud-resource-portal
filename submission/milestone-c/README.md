# Milestone C — Final Submission Package

**University Cloud Resource Management Portal** · CSE363 Cloud Computing · Alamein International University
**Team:** seven members (Milestone A proposal, 5 December 2026)
**Package date:** 16 December 2026

> **Status: `TECHNICAL CONTENT COMPLETE — SIGNATURES AND SUBMISSION DETAILS NOT YET COMPLETED`.**
> Technical work, tests and live AWS checks are complete and recorded. The seven-member roster, the University IDs and the AI-assistance declaration are filled in; the AI declaration is `pending member signatures`. Human items remain: the handwritten signature of each member on the printed contribution log; a written instructor confirmation on the R3 role-breadth limitation (R3 is met through the brief alternative); written instructor confirmation of the seven-member roster if no record is in hand; and the actual submission date.

---

## Package contents

| Path | Content |
|---|---|
| `CSE363_FINAL_TECHNICAL_REPORT.md` | The single final technical report |
| `CSE363_FINAL_TECHNICAL_REPORT.pdf` | The same report as PDF |
| `README.md` | This document: package index and the complete project README |
| `../../` | Complete application code, migrations, tests, scripts and Terraform definitions |
| `architecture/` | Deployed-architecture diagram (Mermaid source, SVG, PNG) and a text overview |
| `evidence/` | Selected transcripts: local runs in `evidence/`, live AWS output in `evidence/aws/`, and redacted 16 December 2026 verification copies in `evidence/final_2026-12-16/` |
| `PROPOSED_LEAST_PRIVILEGE_S3_POLICY.md` | Proposed least-privilege S3 policy, labelled **proposed, not applied** |
| `CONTRIBUTION_LOG.md` | One section per member in proposal order; planned responsibilities; actual-contribution fields; signature table |
| `AI_ASSISTANCE_DECLARATION.md` | One-page declaration: tools used, what each was used for, `pending member signatures` |
| `COST_ESTIMATE.md` | Cost analysis; every figure labelled an estimate |
| `FINAL_CHECKLIST.md` | Requirement status R1–R8, T1–T8, and the human actions left |
| `MANUAL_VERIFICATION_GUIDE.md` | How to check every requirement by hand: local and reversible, AWS read-only, historical review, human-only items |

---

## 1. Project Overview

The University Cloud Resource Management Portal is a containerised web application for simulated university laboratory bookings. Students see a list of lab servers, request a future UTC time window, attach an optional file, and follow the decision. Administrators manage servers, approve or reject requests without double booking, create student accounts, force a password change on first login, and read student activity statistics.

The six lab servers in the database (`lab-cpu-01`, `lab-cpu-02`, `lab-gpu-01`, `lab-mem-01`, `lab-legacy-01`, `lab-arm-01`) are **simulated inventory rows**. The portal does not start, stop or create EC2 instances for students. The AWS work is the hosting platform for the portal itself: network, compute, storage, identity and automation.

The project was delivered in two phases. Phase 1 built the portal, the containers, the AWS network, EBS persistence and S3 attachments, and proved the base requirements. Phase 2 added administrator student management, the first-login password change and student activity reporting, and deployed it live.

**Technology stack:** Python 3.12, Flask 3, Gunicorn, SQLAlchemy 2, Alembic, PostgreSQL 16, Docker and Docker Compose, boto3, AWS EC2, EBS, S3, VPC, IAM (pre-provisioned Learner Lab role), Systems Manager, Terraform configuration definitions, pytest.

---

## 2. Features and User Workflows

### 2.1 Student workflow

1. Log in. An admin-created account has `must_change_password = true`; a global `before_request` guard sends it to `/change-password` and blocks every other portal URL.
2. Choose a server. The maintenance node shows a maintenance state and refuses the request form.
3. Enter a start and an end in UTC. The service rejects a start earlier than the current UTC time, an end that is not later than the start, an empty purpose, a maintenance server, and a window that collides with an approved booking. The comparison is timezone-aware UTC; a start equal to the current UTC instant is accepted.
4. Optionally attach one file: `.pdf`, `.txt`, `.csv`, `.png` or `.jpg`, maximum 5 MiB.
5. Read the status history. Cancel while the request is pending or approved.

### 2.2 Administrator workflow

1. Read the dashboard: system counts and eight SQL-aggregated student activity metrics (total, active, inactive, who booked, never booked, with pending, with approved, with rejected).
2. Filter the queue by status, student, server and UTC date range.
3. Approve or reject. Approval writes a status event and a usage log. An overlapping approval fails with a friendly message, because PostgreSQL raises an exclusion violation.
4. Create a student on `/admin/users`. The server forces `role='student'`, normalises the e-mail for duplicate checks, and shows a random 16-character temporary password exactly once. Only the PBKDF2-SHA256 hash is stored.
5. Deactivate or reactivate. An inactive account gets 403 at login, loses its active sessions, and keeps its bookings, usage logs and attachments.

### 2.3 Application roles

The application roles are rows in `users.role`, enforced by `@admin_required` and `@student_required` on the server side, plus ownership checks in `app/student/routes.py`. A student who calls an admin URL receives 403, even with a valid session. These roles have no relation to AWS IAM.

---

## 3. Architecture Overview

The deployed MVP uses one EC2 instance and two Docker Compose services:

```text
Browser
  │ HTTP :80
  ▼
Internet Gateway
  ▼
Public subnet 10.0.1.0/24 (us-east-1a)
  ▼
Security group portal-web: TCP 80 only
  ▼
EC2 t3.medium, Amazon Linux 2023
  ├── web container: Flask 3 + Gunicorn, uid 10001, port 80
  └── db container: PostgreSQL 16, port 5432 internal only
        └── bind mount /mnt/ebs-pgdata/pgdata → /var/lib/postgresql/data
              └── encrypted 10 GiB gp3 EBS data volume
  └── boto3 → private, versioned, encrypted S3 bucket (300-second presigned GET)
  └── SSM Session Manager for administration (no SSH)
```

The private subnet `10.0.2.0/24` exists and is correct, but it hosts nothing. PostgreSQL is **not** in the private subnet; it runs as a container on the single EC2 instance. Port 5432 is not published on the host and has no security-group ingress. The design keeps the MVP small and avoids a NAT Gateway.

The editable diagram source is `architecture/aws_deployed_architecture.mmd`; the SVG and PNG are renderable copies. The text overview is `architecture/ARCHITECTURE_OVERVIEW.md`.

---

## 4. Prerequisites

| Tool or access | Version or range used | Why it is needed |
|---|---|---|
| Docker Desktop or Docker Engine | Docker 29.9.3 was used locally; Docker Engine 24+ is a practical minimum | Build and run the two containers |
| Docker Compose | v2.24+ (v5.7.0 was used locally) | The EC2 override uses the `!override` merge tag |
| Python | 3.12 (the image is `python:3.12-slim`; tests ran on Python 3.12.16) | Application runtime and tests |
| Python dependencies | Pinned in `requirements.txt`: Flask 3.0.3, Flask-SQLAlchemy 3.1.1, Flask-Login 0.6.3, Flask-WTF 1.2.1, Flask-Migrate 4.0.7, SQLAlchemy 2.0.32, psycopg2-binary 2.9.9, WTForms 3.1.2, email-validator 2.2.0, Werkzeug 3.0.3, boto3 1.34.144, gunicorn 22.0.0, pytest 8.3.2 | Application, database access, S3, tests |
| PostgreSQL | 16 (the `postgres:16-alpine` image) | Application database and test database |
| AWS CLI | v2 (the 7 Dec 2026 EC2 run used aws-cli/2.38.0; the 16 Dec 2026 local run used aws-cli/2.43.3) | Read-only AWS checks and deployment operations |
| AWS Academy Learner Lab | Active lab session with the pre-provisioned `LabInstanceProfile` / `LabRole` | AWS deployment and evidence capture |
| Terminal | Bash-compatible shell (Linux, macOS, WSL or Git Bash) | Scripts and commands in this document |
| Local environment file | A `.env` generated by the developer from `.env.example` | Local secrets and configuration; never committed |

No credential value is stored in this package. The `.env` file is created locally and is excluded by `.gitignore` and `.dockerignore`.

---

## 5. Environment Configuration

Copy `.env.example` to `.env` and replace every placeholder. The important variables are:

| Variable | Purpose | Safe example or note |
|---|---|---|
| `SECRET_KEY` | Flask session signing key | Long random string; never reuse a public value |
| `FLASK_DEBUG` | Development debug flag | `0` outside local debugging |
| `POSTGRES_USER` | Database user | `portal` |
| `POSTGRES_PASSWORD` | Database password | Set locally; never commit |
| `POSTGRES_DB` | Database name | `cloud_portal` |
| `POSTGRES_HOST` | Database host | `db` inside Compose; `localhost` outside Docker |
| `PORT` | Port inside the web container | `80` |
| `WEB_PORT` | Host port for the web service | `80`, or `8080` if port 80 is busy |
| `STORAGE_BACKEND` | Attachment storage adapter | `local` for development, `s3` on EC2 |
| `S3_BUCKET` | Private attachment bucket | `<S3_BUCKET_NAME>` |
| `S3_REGION` | S3 region | `<AWS_REGION>` (the project uses `us-east-1`) |
| `PRESIGNED_URL_TTL_SECONDS` | Presigned GET lifetime | `300` |
| `MAX_UPLOAD_BYTES` | Upload limit | `5242880` (5 MiB) |
| `PGDATA_HOST_BIND` | EBS bind mount for PostgreSQL data | `/mnt/ebs-pgdata/pgdata` on EC2; leave unset locally |
| `SEED_ADMIN_EMAIL` | Seed administrator e-mail | Synthetic value only |
| `SEED_ADMIN_PASSWORD` | Seed administrator password | Set temporarily for seeding; never commit |
| `SEED_STUDENT_PASSWORD` | Seed student password | Set temporarily for seeding; never commit |

Rules:

- Never commit `.env`, `.env.*` (except `.env.example`), `.aws/`, access keys, session tokens, private keys or `.pem` files.
- On EC2, restrict the file: `chmod 600 .env`.
- The application refuses to start outside debug/test mode when `SECRET_KEY` is missing or still a known development placeholder.
- `STORAGE_BACKEND=s3` requires `S3_BUCKET`; the application fails at startup if it is empty.

---

## 6. Local Development Setup

```bash
# Run from the repository root.
cp .env.example .env
# Edit .env: set SECRET_KEY, POSTGRES_PASSWORD, SEED_ADMIN_PASSWORD,
# SEED_STUDENT_PASSWORD. Keep STORAGE_BACKEND=local for a laptop.
docker compose up -d --build
docker compose exec -T web flask db upgrade
docker compose exec -T web flask portal seed
curl -fsS http://127.0.0.1/healthz
```

Expected result: two containers are `Up (healthy)`, port 5432 is not published, and `/healthz` returns `{"status":"ok"}`. Open `http://127.0.0.1/` and log in with the seeded synthetic accounts.

If port 80 is busy, set `WEB_PORT=8080` in `.env` and open `http://127.0.0.1:8080/`.

To stop the local stack without deleting the database volume:

```bash
docker compose down
```

Do **not** add `-v` unless you intend to erase the local database.

---

## 7. Docker and Docker Compose

### 7.1 Image design

`Dockerfile` has two stages on `python:3.12-slim`:

- The builder installs `requirements.txt` into `/opt/venv`.
- The runtime stage installs `curl` for the health check, creates the non-root user `portal` (`uid=10001`), copies the code with `--chown`, sets `USER portal`, and starts Gunicorn with two workers.

`Dockerfile.baseline` is the single-stage root image with the Flask development server. It exists only for the measured comparison. The optimized image is **larger** than the baseline (330 MB against 306 MB locally) because it adds `curl` and a separate runtime layer. The team kept it for the non-root runtime and the real WSGI server (Gunicorn instead of the Flask development server), and reports the measured result instead of claiming a size reduction. The clean build was also slower on 3 December 2026 (48.9 s against 39.8 s). The hardened `.dockerignore` cut the build context from 719.34 MB to 16.05 kB on 10 December 2026; the earlier checkpoint build transferred 160.28 kB (baseline) and 4.95 kB (optimized).

### 7.2 Compose stack

`compose.yaml` defines `web` and `db` on the bridge network `portal-net`:

| Setting | `web` | `db` |
|---|---|---|
| Image | `cloud-portal-web:latest` (built) | `postgres:16-alpine` |
| Ports | `${WEB_PORT:-80}:80` | none published |
| Health check | `curl -fsS http://localhost/healthz` | `pg_isready` |
| Depends on | `db: condition: service_healthy` | — |
| Restart | `unless-stopped` | `unless-stopped` |
| Storage | — | named volume locally; EBS bind mount on EC2 |

`compose.ec2.yaml` replaces the named volume with `${PGDATA_HOST_BIND}:/var/lib/postgresql/data`. `scripts/check_ebs_mount.sh` runs before any start on EC2 and refuses to continue when the EBS volume is not mounted, so PostgreSQL cannot silently create a new database on the root disk.

### 7.3 Common Docker commands

```bash
docker compose build
docker compose up -d
docker compose ps
docker compose logs --tail 50 web
docker compose logs --tail 50 db
docker compose exec -T web flask db current
docker compose exec -T db pg_isready -U portal -d cloud_portal
docker compose down
```

On EC2, always include the override:

```bash
docker compose -f compose.yaml -f compose.ec2.yaml ps
docker compose -f compose.yaml -f compose.ec2.yaml logs --tail 50 web
```

---

## 8. Database Migrations

Alembic revisions in this project:

| Revision | Purpose |
|---|---|
| `2b0258b11c6b` | Initial schema: users, servers, booking requests, status events, usage logs, attachments; `btree_gist` exclusion constraint |
| `9c4d1e7a3b2f` | Phase 2 flags: `users.is_active`, `users.must_change_password` |

Commands:

```bash
# Apply all migrations
docker compose exec -T web flask db upgrade

# Show the current revision
docker compose exec -T web flask db current

# Show migration history
docker compose exec -T web flask db history
```

The expected head is `9c4d1e7a3b2f`. The live database reported that revision on 14 December 2026. Do not run `flask db downgrade` on a database that holds evidence or production data without a verified backup. The test suite rebuilds the schema from the SQLAlchemy models for isolation; it does not migrate the production database.

The booking overlap rule is a PostgreSQL exclusion constraint:

```sql
ALTER TABLE booking_requests
  ADD CONSTRAINT ex_booking_no_approved_overlap
  EXCLUDE USING gist (
    server_id WITH =,
    tstzrange(start_time, end_time, '[)') WITH &&
  ) WHERE (status = 'approved');
```

`[)` makes adjacent windows legal: 09:00–12:00 and 12:00–15:00 do not collide. The future-start rule is an application-level check in `app/services/booking_service.py`; it is not a database constraint.

---

## 9. AWS Architecture

The deployed design uses the following resources. Identifiers are shown as placeholders in this README; the private report and evidence files hold the recorded values.

| Layer | Component | Configuration |
|---|---|---|
| Region | AWS Region | `<AWS_REGION>` (`us-east-1` in the project) |
| Network | VPC | `10.0.0.0/16`, DNS support and hostnames enabled |
| Network | Public subnet | `10.0.1.0/24`, `us-east-1a`, auto-assign public IPv4, associated with the public route table |
| Network | Private subnet | `10.0.2.0/24`, `us-east-1a`, associated with the private route table, intentionally empty |
| Network | Internet Gateway | Attached to the VPC; public route `0.0.0.0/0 → IGW` |
| Network | Route tables | Three records: public, private, and the automatically created VPC main table. The private table has the VPC-local route only. No NAT Gateway. |
| Security | Security group `portal-web` | One inbound rule: TCP 80 from `0.0.0.0/0`. Egress: all. No TCP 22 and no TCP 5432 ingress. |
| Compute | EC2 instance | One `t3.medium`, Amazon Linux 2023, IMDSv2 required, hop limit 2 |
| Identity | `LabInstanceProfile` → `LabRole` | Pre-provisioned by the Learner Lab; keyless temporary credentials through IMDSv2 |
| Storage | Root EBS | 8 GiB `gp3`, encrypted, delete on termination |
| Storage | Data EBS | 10 GiB `gp3`, encrypted, `DeleteOnTermination=false`, mounted at `/mnt/ebs-pgdata` |
| Storage | S3 bucket | Private, versioning enabled, AES256 default encryption, Block Public Access 4/4 |
| Operations | AWS Systems Manager | Session Manager and Run Command over HTTPS 443; no SSH |

**Important facts preserved from the deployed MVP:**

- Exactly one EC2 instance.
- Flask and PostgreSQL run as two cooperating Docker Compose services on that EC2 instance.
- PostgreSQL is not in the private subnet.
- The private subnet is intentionally empty.
- PostgreSQL port 5432 is not host-published and has no public security-group ingress.
- The security group allows HTTP TCP 80 only.
- SSM is the administrative path; do not open SSH.
- Two custom route tables are explicitly associated with the two subnets, plus one automatically created main route table: three route-table records in total.
- The private route table has the VPC-local route only.
- No NAT Gateway exists.
- Root storage is 8 GiB and the separate EBS data volume is 10 GiB `gp3`.
- S3 is private, versioned, encrypted, and protected by Block Public Access.
- `LabRole` and `LabInstanceProfile` are pre-provisioned, not created by the team.

---

## 10. AWS Deployment Guide

> **Scope and honesty.** This section is a reproducible guide for a future authorized Learner Lab session. It is not a claim that these commands were run while this package was built. The historical actual deployment is recorded in the private evidence files. Replace every `<PLACEHOLDER>` before use. Operations that create or run resources may incur AWS charges.

### Step 1 — Select the region

Use `us-east-1` for the project. Set it once in the shell:

```bash
export AWS_REGION=us-east-1
export AWS_DEFAULT_REGION=us-east-1
```

### Step 2 — Create the custom VPC

```bash
VPC_ID=$(aws ec2 create-vpc --cidr-block 10.0.0.0/16 --region "$AWS_REGION" \
  --tag-specifications 'ResourceType=vpc,Tags=[{Key=Name,Value=cse363-portal-vpc}]' \
  --query 'Vpc.VpcId' --output text)
aws ec2 modify-vpc-attribute --vpc-id "$VPC_ID" --enable-dns-support --region "$AWS_REGION"
aws ec2 modify-vpc-attribute --vpc-id "$VPC_ID" --enable-dns-hostnames --region "$AWS_REGION"
```

### Step 3 — Create the public subnet

```bash
PUBLIC_SUBNET_ID=$(aws ec2 create-subnet --vpc-id "$VPC_ID" \
  --cidr-block 10.0.1.0/24 --availability-zone us-east-1a --region "$AWS_REGION" \
  --tag-specifications 'ResourceType=subnet,Tags=[{Key=Name,Value=cse363-portal-public}]' \
  --query 'Subnet.SubnetId' --output text)
aws ec2 modify-subnet-attribute --subnet-id "$PUBLIC_SUBNET_ID" \
  --map-public-ip-on-launch --region "$AWS_REGION"
```

### Step 4 — Create the private subnet

```bash
PRIVATE_SUBNET_ID=$(aws ec2 create-subnet --vpc-id "$VPC_ID" \
  --cidr-block 10.0.2.0/24 --availability-zone us-east-1a --region "$AWS_REGION" \
  --tag-specifications 'ResourceType=subnet,Tags=[{Key=Name,Value=cse363-portal-private}]' \
  --query 'Subnet.SubnetId' --output text)
```

The private subnet is intentionally empty. Do not place PostgreSQL in it for this MVP.

### Step 5 — Create and attach the Internet Gateway

```bash
IGW_ID=$(aws ec2 create-internet-gateway --region "$AWS_REGION" \
  --tag-specifications 'ResourceType=internet-gateway,Tags=[{Key=Name,Value=cse363-portal-igw}]' \
  --query 'InternetGateway.InternetGatewayId' --output text)
aws ec2 attach-internet-gateway --vpc-id "$VPC_ID" \
  --internet-gateway-id "$IGW_ID" --region "$AWS_REGION"
```

### Step 6 — Create and associate the public route table

```bash
PUBLIC_RT_ID=$(aws ec2 create-route-table --vpc-id "$VPC_ID" --region "$AWS_REGION" \
  --tag-specifications 'ResourceType=route-table,Tags=[{Key=Name,Value=cse363-portal-public-rt}]' \
  --query 'RouteTable.RouteTableId' --output text)
aws ec2 create-route --route-table-id "$PUBLIC_RT_ID" \
  --destination-cidr-block 0.0.0.0/0 --gateway-id "$IGW_ID" --region "$AWS_REGION"
aws ec2 associate-route-table --route-table-id "$PUBLIC_RT_ID" \
  --subnet-id "$PUBLIC_SUBNET_ID" --region "$AWS_REGION"
```

### Step 7 — Create and associate the private route table

```bash
PRIVATE_RT_ID=$(aws ec2 create-route-table --vpc-id "$VPC_ID" --region "$AWS_REGION" \
  --tag-specifications 'ResourceType=route-table,Tags=[{Key=Name,Value=cse363-portal-private-rt}]' \
  --query 'RouteTable.RouteTableId' --output text)
aws ec2 associate-route-table --route-table-id "$PRIVATE_RT_ID" \
  --subnet-id "$PRIVATE_SUBNET_ID" --region "$AWS_REGION"
```

The private table has the VPC-local route only. Do not add an Internet Gateway route or a NAT route.

### Step 8 — Understand the automatically created main route table

AWS creates a main route table with every VPC. It has the VPC-local route only and no name tag. It is the third route-table record in the account. It is not associated with either designed subnet, because both subnets have explicit associations. Do not add a default route to the main table: that would give the private subnet an Internet path if its explicit association were ever removed.

### Step 9 — Create the security group

```bash
SG_ID=$(aws ec2 create-security-group --group-name portal-web \
  --description "CSE363 portal web security group" --vpc-id "$VPC_ID" \
  --region "$AWS_REGION" --query 'GroupId' --output text)
aws ec2 authorize-security-group-ingress --group-id "$SG_ID" \
  --protocol tcp --port 80 --cidr 0.0.0.0/0 --region "$AWS_REGION"
```

Do not add TCP 22. Do not add TCP 5432. Keep the default outbound rule so the instance can pull images, reach SSM and call S3.

### Step 10 — Launch one EC2 instance

Use Amazon Linux 2023 and `t3.medium`. Resolve the AMI through SSM Parameter Store, or supply an approved AMI ID:

```bash
AMI_ID=$(aws ssm get-parameters \
  --names /aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64 \
  --region "$AWS_REGION" --query 'Parameters[0].Value' --output text)

INSTANCE_ID=$(aws ec2 run-instances --image-id "$AMI_ID" --instance-type t3.medium \
  --subnet-id "$PUBLIC_SUBNET_ID" --security-group-ids "$SG_ID" \
  --iam-instance-profile Name=LabInstanceProfile \
  --metadata-options 'HttpTokens=required,HttpPutResponseHopLimit=2,HttpEndpoint=enabled' \
  --block-device-mappings 'DeviceName=/dev/xvda,Ebs={VolumeSize=8,VolumeType=gp3,Encrypted=true}' \
  --tag-specifications 'ResourceType=instance,Tags=[{Key=Name,Value=cse363-portal}]' \
  --region "$AWS_REGION" --query 'Instances[0].InstanceId' --output text)
aws ec2 wait instance-running --instance-ids "$INSTANCE_ID" --region "$AWS_REGION"
```

### Step 11 — Attach the pre-provisioned instance profile

The `--iam-instance-profile Name=LabInstanceProfile` argument above attaches the pre-provisioned profile. Do not create a new IAM user, role or policy. The profile contains `LabRole`; the application obtains temporary credentials through IMDSv2.

### Step 12 — Create and attach the separate 10 GiB gp3 EBS data volume

```bash
DATA_VOL_ID=$(aws ec2 create-volume --availability-zone us-east-1a --size 10 \
  --volume-type gp3 --encrypted \
  --tag-specifications 'ResourceType=volume,Tags=[{Key=Name,Value=cse363-portal-data},{Key=Purpose,Value=cloud-portal-db}]' \
  --region "$AWS_REGION" --query 'VolumeId' --output text)
aws ec2 wait volume-available --volume-ids "$DATA_VOL_ID" --region "$AWS_REGION"
aws ec2 attach-volume --volume-id "$DATA_VOL_ID" \
  --instance-id "$INSTANCE_ID" --device /dev/sdf --region "$AWS_REGION"
```

### Step 13 — Configure the EBS mount and safety guard

On the instance, identify the real device with `lsblk`. Nitro instances usually expose `/dev/sdf` as `/dev/nvme1n1` or `/dev/nvme2n1`.

```bash
lsblk -o NAME,SIZE,TYPE,FSTYPE,LABEL,UUID,MOUNTPOINT
sudo EBS_DEVICE=/dev/nvme1n1 bash scripts/mount_ebs.sh
```

`scripts/mount_ebs.sh` refuses to format a device that already has a foreign filesystem, writes an `/etc/fstab` entry by UUID with `nofail`, and sets `pgdata` ownership to `70:70` with mode `700`. Because `nofail` lets boot succeed without the volume, always run the guard before starting PostgreSQL:

```bash
ENV_FILE=.env bash scripts/check_ebs_mount.sh
```

Set `PGDATA_HOST_BIND=/mnt/ebs-pgdata/pgdata` in `.env` on EC2.

### Step 14 — Configure the private S3 bucket

Create a globally unique bucket, enable versioning, enable AES256 default encryption, and block all public access:

```bash
BUCKET="<S3_BUCKET_NAME>"
aws s3api create-bucket --bucket "$BUCKET" --region "$AWS_REGION"
aws s3api put-bucket-versioning --bucket "$BUCKET" \
  --versioning-configuration Status=Enabled
aws s3api put-bucket-encryption --bucket "$BUCKET" \
  --server-side-encryption-configuration \
  '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'
aws s3api put-public-access-block --bucket "$BUCKET" \
  --public-access-block-configuration \
  BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
```

Do not make objects public. The application uses 300-second presigned GET URLs.

### Step 15 — Connect to EC2 through Systems Manager

Use Session Manager, not SSH:

```bash
aws ssm start-session --target "$INSTANCE_ID" --region "$AWS_REGION"
```

The instance profile must include the SSM managed policy (the Learner Lab `LabRole` includes `AmazonSSMManagedInstanceCore`). TCP 22 stays closed at the security group.

### Step 16 — Install Docker and Docker Compose

On Amazon Linux 2023:

```bash
sudo dnf update -y
sudo dnf install -y docker docker-compose-plugin
sudo systemctl enable --now docker
sudo usermod -aG docker "$USER"   # re-login for interactive use
docker --version
docker compose version
```

Docker Compose must be v2.24 or later for the `!override` tag in `compose.ec2.yaml`.

### Step 17 — Prepare the environment file securely

```bash
cd /opt/cloud-portal
cp .env.example .env
chmod 600 .env
# Edit .env with a text editor:
# SECRET_KEY=<long random string>
# POSTGRES_PASSWORD=<local secret>
# STORAGE_BACKEND=s3
# S3_BUCKET=<S3_BUCKET_NAME>
# S3_REGION=us-east-1
# PGDATA_HOST_BIND=/mnt/ebs-pgdata/pgdata
```

Never commit `.env`. Never paste its contents into a report, screenshot or chat.

### Step 18 — Build and start the Compose stack

```bash
ENV_FILE=.env bash scripts/check_ebs_mount.sh
docker compose -f compose.yaml -f compose.ec2.yaml config --quiet
docker compose -f compose.yaml -f compose.ec2.yaml up -d --build
```

The guard must pass before the database starts. If it fails, fix the mount; do not start the stack on the root disk.

### Step 19 — Run database migrations

```bash
docker compose -f compose.yaml -f compose.ec2.yaml exec -T web flask db upgrade
docker compose -f compose.yaml -f compose.ec2.yaml exec -T web flask db current
```

The expected head is `9c4d1e7a3b2f`. Seed synthetic data only if the deployment is a fresh demo:

```bash
docker compose -f compose.yaml -f compose.ec2.yaml exec -T web flask portal seed
```

### Step 20 — Verify container health and the HTTP response

```bash
docker compose -f compose.yaml -f compose.ec2.yaml ps
curl -fsS http://127.0.0.1/healthz
PUBLIC_IP=$(aws ec2 describe-instances --instance-ids "$INSTANCE_ID" \
  --region "$AWS_REGION" --query 'Reservations[0].Instances[0].PublicIpAddress' --output text)
curl -sSI "http://$PUBLIC_IP/healthz" | head -n 1
```

Expected: both containers `Up (healthy)`, `/healthz` returns `{"status":"ok"}`, and the public HTTP response is `200`.

### Step 21 — Run the read-only AWS checks

```bash
INSTANCE_ID="$INSTANCE_ID" S3_BUCKET="$BUCKET" bash scripts/aws_checks.sh
```

The script runs read-only `sts:GetCallerIdentity`, EC2 describe calls, EBS describe calls, and S3 listing/versioning/public-access-block reads. It creates, modifies and deletes nothing. The recorded execution identity in the project evidence is the EC2 `LabRole` (`assumed-role/LabRole/<EC2_INSTANCE_ID>`), not the operator profile.

### Step 22 — Verify the application workflow

1. Open `http://<PUBLIC_IP>/` and log in as a synthetic student.
2. Create a booking with a future UTC window and attach a small allowed file.
3. Log in as an administrator and approve the booking.
4. Create a second overlapping request and confirm that approval is refused.
5. Download the attachment and confirm the presigned URL works before it expires.
6. Confirm that a start time earlier than the current UTC time is rejected with a clear message.

Record the result. Do not use real student data.

---

## 11. Testing

### 11.1 Automated suite

The suite uses a disposable PostgreSQL 16 database whose name ends in `_test`. A collection-time guard refuses any other database name and refuses production-like hosts.

The Compose `db` service does not publish port 5432, so start a separate disposable PostgreSQL container on port 5439:

```bash
docker run -d --name cse363-test-db \
  -e POSTGRES_USER=portal -e POSTGRES_PASSWORD=devtest -e POSTGRES_DB=cloud_portal_test \
  -p 127.0.0.1:5439:5432 postgres:16-alpine

# Wait until PostgreSQL is ready.
docker exec cse363-test-db pg_isready -U portal -d cloud_portal_test

# Run the suite from the repository root.
TEST_DATABASE_URL=postgresql+psycopg2://portal:devtest@127.0.0.1:5439/cloud_portal_test \
  pytest -q tests

# Remove the disposable test container when finished.
docker rm -f cse363-test-db
```

Latest recorded result: **89 passed, 0 failed, 0 skipped** in 63.53 s on 14 December 2026 (`evidence/pytest_final_2026-12-14.txt`). A clean clone re-ran the suite on 16 December 2026: **89 passed** in 69.97 s (`evidence/final_2026-12-16/powershell_2026-12-16_redacted.txt`). The earlier 13 December run passed 85 tests (`evidence/closure_validation_2026-12-13.txt`).

The booking tests include:

- `test_past_start_time_rejected` — a start earlier than the current UTC time is rejected.
- `test_future_start_time_accepted` — a future start is accepted.
- `test_start_time_equal_to_current_utc_accepted` — the boundary `start == now` is accepted.
- `test_end_time_not_after_start_rejected_at_service_level` — an end equal to or earlier than the start is rejected.
- `test_overlapping_approved_booking_blocked_at_service_level` — an approved overlap is rejected.
- `test_concurrent_approvals_exactly_one_wins` — two simultaneous approvals produce exactly one winner.

### 11.2 Compose and workflow checks

- `scripts/e2e_check.sh` exercises student login, booking creation, admin approval, role isolation and ownership isolation. It now uses a future UTC window.
- `scripts/check_ebs_mount.sh` verifies the EBS mount guard.
- `scripts/aws_checks.sh` performs read-only AWS checks across EC2, EBS and S3.

### 11.3 T1–T8 summary

| Test | What it proves | Status |
|---|---|---|
| T1 | Reachability and a real student/admin workflow | VERIFIED |
| T2 | Two Compose services cooperate, with health checks and logs | VERIFIED |
| T3 | Data survives container recreation and instance stop/start | VERIFIED |
| T4 | S3 is private, versioned and presigned downloads expire | VERIFIED |
| T5 | EBS snapshot can be restored | VERIFIED |
| T6 | Network boundaries and IAM allow/deny both behave as designed | VERIFIED |
| T7 | CLI automation repeats across services | VERIFIED |
| T8 | A failure can be diagnosed and recovered | VERIFIED (with limitation) |

T8 limitation: recovery of a stopped database is verified (503 → 200 in 13.45 s, data intact). In the 16 December 2026 local check, `docker kill` of the web container did not auto-restart it; `docker compose up -d` restored it. The cause was not captured with `docker inspect`.

The detailed evidence is in `evidence/` and `evidence/aws/`. The report's Appendix A maps each requirement to its files.

---

## 12. Troubleshooting

Each entry gives the symptom, a safe diagnostic command, the likely cause and a safe corrective action. Do not run destructive commands by default.

### 12.1 Docker daemon not running

- **Symptom:** `docker compose` fails with "Cannot connect to the Docker daemon" or "error during connect".
- **Safe diagnostic:** `docker info`
- **Likely cause:** Docker Desktop is not started, or the Docker service is stopped.
- **Safe corrective action:** Start Docker Desktop, or start the Docker service on Linux. Re-run `docker info`. Do not delete containers or volumes to fix a daemon problem.

### 12.2 Docker Compose services not becoming healthy

- **Symptom:** `docker compose ps` shows `starting` or `unhealthy` for a long time.
- **Safe diagnostic:** `docker compose ps` and `docker compose logs --tail 50 web db`
- **Likely cause:** The database is still initialising, the health check is failing, or a required environment variable is missing.
- **Safe corrective action:** Read the logs, fix the configuration, and restart only the affected service with `docker compose up -d <service>`. Do not remove volumes.

### 12.3 Web container cannot connect to PostgreSQL

- **Symptom:** The web logs show a connection error to `db:5432`, or `/healthz` returns 503.
- **Safe diagnostic:** `docker compose exec -T web python -c "import socket; socket.create_connection(('db',5432),5); print('ok')"`
- **Likely cause:** The `db` service is not healthy, the service name is wrong, or `POSTGRES_HOST` is not `db` inside Compose.
- **Safe corrective action:** Wait for the `db` health check, confirm `POSTGRES_HOST=db`, and restart the web service. Do not publish port 5432 to the host.

### 12.4 Database health-check failures

- **Symptom:** `docker compose ps` shows `db` as `unhealthy`.
- **Safe diagnostic:** `docker compose exec -T db pg_isready -U portal -d cloud_portal` and `docker compose logs --tail 50 db`
- **Likely cause:** Wrong database user or name, insufficient disk space, or a corrupted data directory.
- **Safe corrective action:** Check the logs and the environment variables. If the data directory is damaged, stop and restore from a verified snapshot or dump. Do not delete the volume.

### 12.5 Missing or invalid environment variables

- **Symptom:** The application exits at startup with a message about `SECRET_KEY`, `S3_BUCKET` or a database variable.
- **Safe diagnostic:** `docker compose config --quiet` and `docker compose logs --tail 50 web`
- **Likely cause:** `.env` is missing, a variable is empty, or a placeholder was not replaced.
- **Safe corrective action:** Copy `.env.example` to `.env` and fill the required values. Do not print secret values in logs or chat.

### 12.6 Alembic migration errors

- **Symptom:** `flask db upgrade` fails, or the current revision is not `9c4d1e7a3b2f`.
- **Safe diagnostic:** `docker compose exec -T web flask db current` and `docker compose exec -T web flask db history`
- **Likely cause:** The database is not reachable, a migration was partially applied, or the database is at a different revision.
- **Safe corrective action:** Confirm the database connection and the revision. Take a backup before any manual repair. Do not run `downgrade` on a database with evidence data without a verified backup.

### 12.7 EBS mount missing or incorrect

- **Symptom:** `scripts/check_ebs_mount.sh` fails, or PostgreSQL starts on the root disk.
- **Safe diagnostic:** `findmnt /mnt/ebs-pgdata`, `lsblk -o NAME,SIZE,TYPE,FSTYPE,LABEL,UUID,MOUNTPOINT`, and `grep ebs-pgdata /etc/fstab`
- **Likely cause:** The volume is not attached, the mount point is wrong, or the fstab UUID does not match.
- **Safe corrective action:** Attach the correct data volume, mount it without formatting, verify the UUID, and re-run the guard. Never format a volume that contains PostgreSQL data.

### 12.8 S3 access denied

- **Symptom:** Uploads fail with "File storage is temporarily unavailable", and the web log shows an S3 `AccessDenied` code.
- **Safe diagnostic:** `aws sts get-caller-identity` on the instance, then `aws s3 ls s3://<S3_BUCKET_NAME>/ --recursive` (read-only).
- **Likely cause:** The instance profile is missing, the bucket name is wrong, or the role lacks the required object permission.
- **Safe corrective action:** Confirm the instance profile and bucket name. Do not create a broad `s3:*` policy. Record the denial and ask the instructor if the lab role is restricted.

### 12.9 Presigned URL expired

- **Symptom:** A download link returns 403 after it worked earlier.
- **Safe diagnostic:** Re-open the booking detail page and request a fresh download link; check `PRESIGNED_URL_TTL_SECONDS`.
- **Likely cause:** The 300-second presigned URL lifetime elapsed.
- **Safe corrective action:** Request a new link from the application. Do not make the object public.

### 12.10 HTTP 503 while the database is unavailable

- **Symptom:** `/healthz` returns 503 and the page cannot load data.
- **Safe diagnostic:** `docker compose ps`, `docker compose logs --tail 50 db`, and `curl -s -o /dev/null -w "%{http_code}" http://127.0.0.1/healthz`
- **Likely cause:** The database container is stopped or unhealthy.
- **Safe corrective action:** Start or restart the database service and wait for the health check. The web service recovers on its own. Do not delete the database volume.

### 12.11 Learner Lab temporary credentials expired

- **Symptom:** AWS CLI calls return `ExpiredToken`, `InvalidClientTokenId` or an authentication error.
- **Safe diagnostic:** `aws sts get-caller-identity`
- **Likely cause:** The Learner Lab session ended or its temporary credentials expired.
- **Safe corrective action:** Start a new lab session and refresh the local credentials. Do not store the temporary credentials in the repository.

### 12.12 EC2 public IP changed after stop/start

- **Symptom:** The old `http://<PUBLIC_IP>/` address no longer responds.
- **Safe diagnostic:** `aws ec2 describe-instances --instance-ids <EC2_INSTANCE_ID> --query 'Reservations[0].Instances[0].PublicIpAddress' --output text`
- **Likely cause:** The instance uses an ephemeral public IPv4 address, which changes after stop/start.
- **Safe corrective action:** Read the new address and use it for the demonstration. Do not allocate an Elastic IP unless the instructor approves the cost.

---

## 13. Operations and Monitoring

- **Container health:** `docker compose ps` and the `/healthz` endpoint. `/healthz` performs a real database round-trip.
- **Logs:** `docker compose logs --tail 100 web` and `docker compose logs --tail 100 db`.
- **Resource use:** `docker stats --no-stream`.
- **EC2 health:** `aws ec2 describe-instance-status --instance-ids <EC2_INSTANCE_ID> --include-all-instances`.
- **Read-only AWS inventory:** `scripts/aws_checks.sh` and `scripts/cleanup_checklist.sh`. A 16 December 2026 run of `scripts/aws_checks.sh` is stored in `evidence/final_2026-12-16/aws_checks_2026-12-16_redacted.txt`: AWS CLI v2.43.3, region `us-east-1`, caller identity the local operator `voclabs` session (not the EC2 `LabRole`), 7 executed checks, 0 skipped, 3 services (EC2, S3, EBS), all succeeded.
- **Database readiness:** `docker compose exec -T db pg_isready -U portal -d cloud_portal`.
- **Cost view:** the Learner Lab console and Cost Explorer. Cost Explorer data is delayed and estimated; it is not an invoice.

No CloudWatch dashboard, metric filter or alarm was deployed in this MVP; `aws cloudwatch describe-alarms` returned no metric alarms on 16 December 2026. Monitoring is the health endpoint, container logs and EC2 status checks. A bounded load test with 10 concurrent clients produced 535 requests at 25.63 req/s, with 530 HTTP 200 responses and 5 client socket errors; this shows the single host is comfortable for a classroom demo, not that it scales.

---

## 14. Backup and Recovery

Two independent backup paths exist:

1. **EBS snapshot** of the data volume, created by `scripts/backup.sh`. The script waits for `completed` before it returns.
2. **Logical dump** with `pg_dump` to a directory on the EBS volume, for example `/mnt/ebs-pgdata/backups/`.

```bash
VOLUME_ID=<DATA_VOLUME_ID> bash scripts/backup.sh
```

Restore drill:

```bash
bash scripts/restore_snapshot.sh <SNAPSHOT_ID> us-east-1a <EC2_INSTANCE_ID>
```

The restore script prints the safe manual order: stop Compose, unmount the old volume, detach it, create a volume from the completed snapshot, attach it, identify the real device, mount it **without formatting**, run the EBS guard, start Compose, and compare row counts. It never formats the restored volume and never deletes the old volume.

A container-level failure is simpler: restart the `db` service. The web service recovers after the database returns. The recorded production recovery was 13.45 seconds. In the 16 December 2026 local check, `docker kill` on the web container did not auto-restart it; `docker compose up -d` restored it and `/healthz` returned 200.

Do not run a restore or create a new snapshot during a documentation review. The historical drill is recorded in `evidence/aws/t5_live_ebs_snapshot_and_restore.txt`.

---

## 15. Teardown and Cleanup

This section documents a safe sequence. **Do not run any cleanup command during this documentation task.** Deleting volumes, snapshots or S3 objects can permanently destroy data.

### 15.1 Stop the application containers

```bash
docker compose -f compose.yaml -f compose.ec2.yaml down
```

This stops and removes the containers and the Compose network. It keeps the EBS data and the named volume. Do **not** add `-v` unless you intend to erase the database.

### 15.2 Stop the EC2 instance

```bash
aws ec2 stop-instances --instance-ids <EC2_INSTANCE_ID>
```

Compute charges stop while the instance is stopped. EBS volumes, snapshots and S3 storage continue to incur charges.

### 15.3 Retain the EBS data volume

Keep the 10 GiB `gp3` data volume until the grade is published and the owner confirms that no restore is needed. The volume has `DeleteOnTermination=false`. Do not detach or delete it while PostgreSQL is running or the filesystem is mounted.

### 15.4 Retain snapshots

Keep the final snapshot until the project grade is published. Snapshots incur storage charges. Do not delete a snapshot until a newer verified restore point exists and the owner approves.

### 15.5 Retain S3 attachments

Keep the private bucket and its object versions during grading. The bucket is small and the cost is near zero. If deletion is later approved, remove all object versions and delete markers first, then delete the empty project bucket.

### 15.6 Resources that may continue to incur costs

- The EBS root volume and the 10 GiB data volume.
- EBS snapshots.
- S3 storage and requests.
- A running EC2 instance and its public IPv4 address.
- Any Elastic IP that was allocated (none is part of this design).

### 15.7 Resources that must not be deleted without explicit approval

- The VPC, subnets, route tables, Internet Gateway and security group.
- The EC2 instance, EBS volumes and snapshots.
- The S3 bucket and its objects.
- **Never delete `LabRole` or `LabInstanceProfile`.** They are pre-provisioned by the Learner Lab and cannot be recreated by the team.

`scripts/cleanup_checklist.sh` is read-only. It lists resources and prints manual steps; it deletes nothing. The human operator decides on any teardown after grading.

---

## 16. Security and IAM Limitations

### 16.1 Application security

- Passwords: PBKDF2-SHA256 with a per-user salt, verified through Werkzeug helpers.
- Sessions: Flask-Login, signed cookie, `SESSION_COOKIE_SECURE=0` because the endpoint is HTTP only.
- CSRF: Flask-WTF on every form; a missing token returns 400.
- Uploads: extension allow-list, 5 MiB limit, random UUID object name, metadata row committed after the object is stored, object deleted if the commit fails.
- Templates: auto-escaping on; no raw HTML from user input.
- Roles: `admin` and `student` are database rows enforced on the server by decorators and ownership checks. They are not IAM identities.

### 16.2 AWS identity and S3 permissions

The EC2 workload uses the pre-provisioned `LabInstanceProfile` → `LabRole` through IMDSv2. No access key is stored in code, environment files or images. The application's S3 adapter calls `PutObject`, `GetObject` and `DeleteObject` on object keys under `attachments/`. The bucket-level `ListBucket` action is not required by the running application; the read-only operations script uses it for inventory.

The IAM permission matrix in the report (Appendix C) separates three layers: the team/operator CLI, the EC2 workload using `LabRole`, and S3 access. On 16 December 2026, from the EC2 instance, `aws s3 ls`, `aws ec2 describe-instances`, `aws iam list-users`, `aws iam list-roles` and `aws iam list-attached-role-policies` were ALLOWED; `aws organizations describe-organization` returned `AccessDeniedException`; `aws iam create-user` returned `AccessDenied` at 13:07:55 UTC. The instance can read IAM list metadata. The earlier policy-document read denial stored as the operator screenshot was for the operator account; a 14 December text transcript also records a policy-document denial for the EC2 role.

### 16.3 R3 status: met through the brief alternative — limitation recorded

R3 is **met through the alternative written in the brief**: the pre-provisioned `LabInstanceProfile`/`LabRole` is attached, credentials are keyless through IMDSv2, and `iam:CreateUser` is denied. The limitation is that `LabRole` has seven attached policies (three `VocLabPolicy*` plus SSM, EKS cluster, ECR read-only and EKS worker-node policies) and no inline policies, so it is broader than least privilege.

The Learner Lab refuses custom IAM creation and refuses to show the JSON of its own customer-managed policies. Two distinct denial records are preserved:

- **Operator profile evidence:** `voclabs`, using `--profile default`; `iam:GetPolicy` and `iam:ListPolicyVersions` were denied by an explicit deny in `Pvoclabs1`; the target policy is `VocLabPolicy1`; evidence image `evidence/aws/r3_operator_policy_read_denied.png`.
- **EC2 instance-role evidence:** the EC2 instance role `LabRole`; the custom policy document lookup was explicitly denied by `VocLabPolicy2`; evidence text `evidence/aws/r3_labrole_policy.txt`.

The operator screenshot is **not** an EC2 `LabRole` screenshot. The two identities are never combined. The report does not claim that the full `LabRole` permission set was inspected or that least privilege was fully verified. A least-privilege S3 policy is proposed in `PROPOSED_LEAST_PRIVILEGE_S3_POLICY.md` and labelled **proposed, not applied**.

### 16.4 Other limitations

- HTTP only; no TLS certificate. The session cookie is not marked secure.
- One instance, one Availability Zone, one database container. No high availability.
- No NAT Gateway and no VPC endpoints. The private subnet is empty.
- No CloudWatch dashboard or alarm; `describe-alarms` returned no metric alarms on 16 December 2026.
- `LabRole` is broader than least privilege: seven managed policies, including EKS and ECR policies the application does not use.
- The public IPv4 address changes after stop/start.
- The future-start rule is an application-level check, not a database constraint.

---

## 17. Known Limitations and Future Improvements

### 17.1 Known limitations

1. HTTP only, no TLS certificate, so the session cookie is not marked secure.
2. No high availability: one instance, one Availability Zone, one database container. A host failure interrupts service until the snapshot restore path is used.
3. R3 is met through the brief alternative (pre-provisioned `LabRole` plus denied `iam:CreateUser`). Limitation: `LabRole` has seven managed policies, including EKS and ECR policies the application does not use, so it is broader than least privilege. The policy JSON cannot be read (explicit deny).
4. Billing detail is not available in the Learner Lab; cost figures are estimates, not invoices.
5. The public IPv4 changes when the instance stops.
6. The application roles are simple: two roles, no per-server delegation, no audit of administrator logins beyond the usage log.
7. Booking rules cover one resource at a time; there is no multi-server reservation and no recurring booking.
8. `scripts/check_ebs_mount.sh` prints a warning and continues when `PGDATA_HOST_BIND` is unset, which is the local named-volume mode. It is correct locally but would be safer if it failed closed on EC2 only.
9. The past-start rule is application-level. A direct SQL insert can still create a past-dated pending row; the database constraint remains focused on approved overlaps. Existing historical rows are not changed.
10. The exact EC2 launch date is unresolved. The recorded `LaunchTime` field read `2026-12-14T11:20:34Z` on 14 December and `2026-12-16T11:00:33Z` on 16 December 2026, which conflicts with the 7 December 2026 deployment records for the same instance. The report states the records and asserts no launch date.
11. The saved Terraform output is a plan and refresh of existing resources, not proof that Terraform originally created all infrastructure. Terraform state and plan binaries are excluded.
12. The private subnet is empty on purpose. PostgreSQL is not in the private subnet.
13. In the 16 December 2026 local check, `docker kill` on the web container did not auto-restart it; `docker compose up -d` restored it and `/healthz` returned 200.
14. Oversized upload: the 16 December 2026 browser observation (a connection-aborted page) is owner-reported and has no saved file. The automated test accepts either HTTP 413 or the message `exceeds the maximum size`.

### 17.2 Future improvements

1. Add TLS with an Application Load Balancer and an ACM certificate.
2. Move PostgreSQL into the private subnet and add a NAT Gateway or the needed VPC endpoints (SSM, ECR, S3).
3. Add a second Availability Zone and a second application instance.
4. Add per-faculty role delegation and an administrator audit log.
5. Add recurring bookings and multi-server reservations.
6. Add CloudWatch alarms and a dashboard in place of shell-based monitoring.
7. Add a database-level check for past start times to close the direct-SQL gap.
8. Add S3 lifecycle rules to prune old object versions and delete markers.
9. Add automated restore verification after each snapshot.

---

## 18. Deviations from Milestone A

| Item | Milestone A proposal, 5 December 2026 | As delivered | Justification |
|---|---|---|---|
| SSH | TCP 22 open to the team IP only | TCP 80 only; administration through SSM Session Manager | SSM removes the open SSH port and the key management that goes with it |
| Terraform | Not in the proposal | Used for infrastructure definitions as an optional extension. Instructor approval: not recorded in this package | Declarative definitions make the topology readable and repeatable |
| Local test count | 64 tests (5 December 2026) | 85 (13 December 2026) → 89 (14 December 2026) | The suite grew with Phase 2 and with the future-start validation and its tests |
| CloudWatch | CloudWatch metrics, logs, dashboard and one alarm assumed in the Pricing Calculator cost estimate | No CloudWatch dashboard or alarm deployed; `describe-alarms` returned no output on 16 December 2026 | Learner Lab metrics are limited; the brief's alternative monitoring was used (`/healthz`, `docker stats`, `docker ps`, container logs) |

Details are in report §12.

---

## Appendix A — Package accuracy statements

1. Phase 2 is deployed. The live Alembic revision is `9c4d1e7a3b2f`.
2. The latest local suite is 89 passed, 0 failed, 0 skipped (14 December 2026). A clean clone re-ran 89 passed in 69.97 s on 16 December 2026. The earlier 13 December run passed 85.
3. The earlier Compose end-to-end run was 9/9 (10 December 2026); the later closure run was 7/7 plus 10/10 Phase 2 flow checks.
4. The baseline image is 306 MB and the optimized local image is 330 MB. **The optimized image is larger** and built slower on 3 December (48.9 s against 39.8 s). The two improvements are non-root execution (`uid=10001`) and Gunicorn instead of the Flask development server, plus the hardened `.dockerignore`. The build context was 719.34 MB → 16.05 kB on 10 December 2026; the earlier checkpoint build transferred 160.28 kB (baseline) and 4.95 kB (optimized). The EC2 Phase 2 image is 215 MB because the build context was pruned.
5. The private subnet is empty on purpose. There is no NAT Gateway.
6. PostgreSQL runs on the same EC2 instance as Flask, in its own Compose service. Port 5432 is not published.
7. Live S3 upload, versioning and presigned expiry were proven in Phase 1. Phase 2 used mocked `boto3` unit tests. No new live upload is claimed for Phase 2.
8. The actual-configuration estimate is USD 2.89–3.39 (20 h), USD 5.69–6.19 (80 h) and USD 35.98–36.48 (730 h) per month, taxes excluded. The USD 42.67 per month Milestone A figure is a hypothetical Pricing Calculator reference, not the deployed configuration and not an invoice.
9. The public IPv4 changes when the instance stops. The last recorded value is historical.
10. R3 is **met through the brief alternative** (pre-provisioned `LabRole`, keyless IMDSv2, denied `iam:CreateUser`). Limitation: `LabRole` has seven managed policies, including EKS and ECR policies the application does not use, so it is broader than least privilege. Two separate denial sources are kept apart: the operator CLI screenshot (`evidence/aws/r3_operator_policy_read_denied.png`, sanitised) and the EC2 `LabRole` text transcript (`evidence/aws/r3_labrole_policy.txt`). The 16 December 2026 run is in `evidence/final_2026-12-16/`.
11. There are three route-table records: public, private and the automatically created VPC main table.
12. The Terraform output is a plan and refresh of existing resources. It is not proof that Terraform originally created all infrastructure. Terraform state and plan binaries are excluded.
13. A new booking with a start earlier than the current UTC time is rejected by the application service. A start equal to the current UTC instant is accepted. This is an application-level rule, not a database constraint.
14. No AWS resource, database record, IAM policy, S3 object or container was changed while this package was built. The local test suite ran against a disposable PostgreSQL container. The owner's 16 December 2026 live run added one S3 object (`attachments/df6c975cfc064bc29610b42afd87427e.pdf`) and local database rows; those actions are recorded in `evidence/final_2026-12-16/` and were not performed while this package was built.
15. The 16 December 2026 evidence copies in `evidence/final_2026-12-16/` are redacted; `REDACTION_NOTE.md` lists the redactions and `VERIFICATION_SUMMARY_2026-12-16.md` separates file-verified claims from owner-reported claims.
16. No CloudWatch alarm was found on 16 December 2026 (`describe-alarms` returned no output), although the reference cost estimate includes one.
17. The 16 December 2026 `scripts/aws_checks.sh` output (`evidence/final_2026-12-16/aws_checks_2026-12-16_redacted.txt`) records 7 executed checks, 0 skipped and 3 services (EC2, S3, EBS), all succeeded. The caller identity is the local operator `voclabs` assumed-role session, not the EC2 `LabRole`. The snapshot filter returned one completed snapshot (`snap-0a90528735b7dc78b`); this does not prove that only one snapshot exists overall. The output does not test ports 22 and 5432, does not show the contents of the 150.7 MB S3 archive, does not show an attachment upload or download, and does not test snapshot restore.

## Appendix B — Evidence map

| Report section | Evidence |
|---|---|
| §3 architecture | `architecture/`, `evidence/aws/aws_audit_2026-12-14.txt`, `evidence/aws/r1_ec2_instance.txt`, `evidence/aws/r2_route_tables.json`, `evidence/aws/r2_security_group.json` |
| §4 application and schema | `../../app/`, `../../migrations/`, `evidence/db_schema_psql.txt`, `evidence/pytest_full_run.txt`, `evidence/pytest_final_2026-12-14.txt` |
| §5 Docker and Compose | `../../Dockerfile*`, `../../compose*.yaml`, `evidence/docker_measured_comparison.txt`, `evidence/docker_rebuild_timing_2026-12-14.txt`, `evidence/phase2_docker_e2e.txt` |
| §6 EC2, VPC, IAM, EBS, S3, CLI, Terraform | `evidence/aws/r1_*` … `r8_*`, `evidence/aws/t4_*`, `t5_*`, `t6_*`, `r7_aws_checks_live_pass.txt`, `evidence/final_2026-12-16/aws_checks_2026-12-16_redacted.txt`, `evidence/aws/r3_operator_policy_read_denied.png`, `evidence/aws/k_terraform_plan.txt` |
| §7 decisions | `evidence/docker_measured_comparison.txt`, `evidence/db_schema_psql.txt`, `evidence/aws/t4_*`, `t5_*` |
| §8 T1–T8 | `evidence/closure_validation_2026-12-13.txt`, `evidence/pytest_final_2026-12-14.txt`, `evidence/phase2_docker_e2e.txt`, `evidence/aws/t1_*`, `t2_*`, `t3_*`, `t8_*` |
| §9 backup and recovery | `evidence/aws/t5_live_ebs_snapshot_and_restore.txt`, `evidence/aws/phase2_live_deployment_smoke.txt`, `evidence/aws/r8_live_light_load_test.txt` |
| §10 cost | `COST_ESTIMATE.md`, `evidence/aws/j_cost_explorer.json` |
| Final verification run (16 December 2026) | `evidence/final_2026-12-16/powershell_2026-12-16_redacted.txt`, `session_manager_2026-12-16_redacted.txt`, `aws_checks_2026-12-16_redacted.txt`, `screenshot_151002_redacted.png`, `screenshot_151014_redacted.png`, `screenshot_151022_redacted.png`, `REDACTION_NOTE.md`, `VERIFICATION_SUMMARY_2026-12-16.md` |
| IAM matrix and proposed S3 policy | `PROPOSED_LEAST_PRIVILEGE_S3_POLICY.md`, `evidence/final_2026-12-16/session_manager_2026-12-16_redacted.txt`, `evidence/aws/r3_labrole_policy.txt` |

## Appendix C — Exclusions

`.env`, `.aws/`, private keys, database dumps, real user records and temporary passwords are not in this package. Terraform state, plan files and provider binaries are excluded too; `../../infrastructure/terraform/` holds only the `.tf` definitions, the lock file and `terraform.tfvars.example`.
