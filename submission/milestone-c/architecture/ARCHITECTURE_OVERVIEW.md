# Deployed AWS Architecture Overview — CSE363 Cloud Portal

- **Editable Source:** aws_deployed_architecture.mmd (aws_deployed_architecture.mmd)
- **Vector Diagram (SVG):** [aws_deployed_architecture.svg](aws_deployed_architecture.svg)
- **Raster Diagram (PNG):** [aws_deployed_architecture.png](aws_deployed_architecture.png)

## Verified Deployment Topology (`us-east-1`, Account `463639139419`)

1. **VPC & Subnets (`vpc-0075eda2dbbaa4cd1`, `10.0.0.0/16`):**
   - **Public Subnet (`subnet-001a90f152e47de76`, `10.0.1.0/24`, `us-east-1a`):** Associated with public route table `rtb-0445063f4cd58684b` (`10.0.0.0/16 -> local`, `0.0.0.0/0 -> igw-0a1e2d18ee146a25a`). Hosts the portal EC2 instance.
   - **Private Subnet (`subnet-074f5bef179373bbb`, `10.0.2.0/24`, `us-east-1a`):** Associated with private route table `rtb-053626ae3d2d124b9` (`10.0.0.0/16 -> local` only). Tagged `Tier=private-reserved-empty`. **PostgreSQL is not deployed here**, and there is **no NAT Gateway** (zero NAT hourly cost).
   - **Main route table (`rtb-0d2775c1e0f2101ee`):** created automatically with the VPC. Routes: `10.0.0.0/16 -> local` only. No name tag, and no association with either designed subnet (its association is the VPC-level `Main` one).
   - **Route-table count: three records.** Two are explicitly associated with the two designed subnets (public and private). The third is the automatic main table. The diagram shows the two designed tables; the main table is listed in the table evidence `evidence/aws/r2_route_tables.json`.
2. **Compute & Container Stack (`i-0bc74fff2cdfe0f17`):**
   - `t3.medium` (`2` vCPU, `3835 MiB` RAM), Amazon Linux 2023. The AMI ID `ami-03131b864b200af53` was read on 2026-12-14; the Milestone B checkpoint transcript does not record an AMI ID. Private IP `10.0.1.203`, ephemeral Public IPv4 (`54.89.0.214` observed on 2026-12-12; historical).
   - Security Group `sg-0e0be26c2d2df33f1` (`portal-web`): inbound **TCP `80` (`0.0.0.0/0`) only**; TCP `22` (SSH) and TCP `5432` (PostgreSQL) are not permitted. Administration uses AWS Systems Manager Session Manager (`Agent v3.3.5828.0`, `Online`).
   - Two Docker Compose containers cooperate over internal bridge network `portal-net`: `cloud-portal-web-1` (Flask 3 + Gunicorn, `uid=10001(portal)`, Phase 2 image `d51f14c7a2db`) and `cloud-portal-db-1` (`postgres:16-alpine`, internal `5432/tcp` unpublished, Alembic `9c4d1e7a3b2f`).
3. **Persistence, Backups & Object Storage:**
   - **PostgreSQL Persistence (EBS):** Encrypted `10 GiB gp3` data volume `vol-003dc4ec99ae8426f` (`/dev/sdf` -> `/dev/nvme1n1`, `ext4`, UUID `b3169249-bced-4bf9-90cd-2ee24d6cbe1a`) mounted at `/mnt/ebs-pgdata` and bind-mounted to `/var/lib/postgresql/data` via `compose.ec2.yaml`. EBS snapshots retained: `snap-0a90528735b7dc78b` and `snap-0dc4ff5953475a71d` (plus custom `pg_dump` backup on EBS).
   - **Attachments & Access (S3 + IAM):** Private bucket `cse363-portal-attachments-abanob-2026` (all 4 Public Access Block settings `true`, Versioning `Enabled`, SSE `AES256`). Flask signs `boto3` S3 requests using pre-provisioned `LabInstanceProfile` (`LabRole`) credentials via IMDSv2 (`HttpTokens=required`, `HopLimit=2`), issuing `300s` presigned GET URLs so anonymous direct bucket URLs return `HTTP 403`.

## Terraform scope

`../../../infrastructure/terraform/` holds the configuration definitions only. The saved output `evidence/aws/k_terraform_plan.txt` is a **plan and refresh of existing resources**: every resource line starts with `Refreshing state`, the plan ends with output changes only, and it reports drift on the public IP. It is therefore not proof that Terraform originally created all existing infrastructure. The state file and plan binaries are excluded from the package, and no `terraform apply` or `destroy` was run.
