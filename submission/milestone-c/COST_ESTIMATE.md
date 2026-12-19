# Cost Analysis — CSE363 University Cloud Resource Management Portal

**Region:** `us-east-1` (N. Virginia) · **Account type:** AWS Academy Learner Lab (USD 50 credit budget)
**Last live check:** 16 December 2026

> **Honesty rule.** This file keeps five things apart: the **actual deployed configuration**, the **public list-price estimate** for that configuration (taxes excluded), the **Milestone A hypothetical reference**, the **Learner Lab credit** view, and the **actual invoice** (not available in the lab). No number here is an invoice. No billing data is invented.

---

## 1. Billing position

| Item | Value | Note |
|---|---|---|
| Student out-of-pocket | **USD 0.00** | Work ran inside the Learner Lab credits |
| Lab console | `Used $0 of $50` | Reported during Phase 1; not re-queried |
| Cost Explorer, 1–14 Dec 2026 | `0 USD`, `"Estimated": true` for every day | Delayed and estimated; not proof of zero use |
| Actual invoice | **Not available** | Billing detail is restricted in the Learner Lab |
| Taxes | **Excluded** from every estimate below | Public list prices are shown before tax |
| Learner Lab credits | Separate from the USD figures below | The lab may charge credits on a different basis from public list price |

## 2. Actual resources that drive cost

This is the deployed configuration observed on 14–16 December 2026. It is not an assumption list.

| Resource | Actual configuration | Billing behaviour |
|---|---|---|
| EC2 instance | 1 × `t3.medium`, running only during lab sessions | USD 0.0416 per running hour |
| Public IPv4 | 1 ephemeral address, assigned only while running; no Elastic IP | USD 0.005 per running hour |
| Root EBS | 8 GiB `gp3`, encrypted, `DeleteOnTermination=true` | USD 0.64 per month while it exists |
| Data EBS | 10 GiB `gp3`, encrypted, `DeleteOnTermination=false` | USD 0.80 per month while it exists |
| EBS snapshots | Two retained incremental snapshots of the data volume | Bounded at USD 0.50–1.00 per month for stored data |
| S3 bucket | Private, versioned, AES256, Block Public Access 4/4; one measured object of 150,691,987 bytes (about 0.1507 GB) | Storage about USD 0.0035 per month plus a small request estimate |
| S3 requests | No measured monthly count | About USD 0.014 per month in the illustrative sensitivity |
| Data transfer out | Below the 100 GB per month free allowance | USD 0.00 |
| CloudWatch | No dashboard, no custom metric, no log export, **no alarm** (`describe-alarms` returned no output on 16 December 2026) | USD 0.00 actual; basic metrics and status checks are free |
| NAT Gateway, RDS, ALB, Elastic IP, VPC endpoints | **None exist** | USD 0.00 |

Fixed storage while the instance is stopped: 18 GiB `gp3` = USD 1.44, snapshots USD 0.50–1.00, S3 about USD 0.018 → **USD 1.96–2.46 per month**.
Variable cost while running: compute plus public IPv4 = **USD 0.0466 per running hour** (`0.0416 + 0.005`).

## 3. Actual architecture — three usage scenarios (public list price, taxes excluded)

These are the primary estimates for the deployed configuration. They use the public On-Demand list prices checked on 15 December 2026 and exclude tax. They are not the Learner Lab bill.

| Component | 20 h demo | 80 h active month | 730 h continuous |
|---|---:|---:|---:|
| EC2 `t3.medium` compute | 0.832 | 3.328 | 30.368 |
| Public IPv4 | 0.100 | 0.400 | 3.650 |
| Root EBS 8 GiB `gp3` | 0.640 | 0.640 | 0.640 |
| Data EBS 10 GiB `gp3` | 0.800 | 0.800 | 0.800 |
| EBS snapshots, two retained (bound) | 0.50–1.00 | 0.50–1.00 | 0.50–1.00 |
| S3 storage plus small request estimate | 0.018 | 0.018 | 0.018 |
| CloudWatch (actual) | 0.00 | 0.00 | 0.00 |
| Data transfer out | 0.00 | 0.00 | 0.00 |
| NAT Gateway, RDS, ALB, Elastic IP | 0.00 | 0.00 | 0.00 |
| **Total per month, taxes excluded** | **USD 2.89–3.39** | **USD 5.69–6.19** | **USD 35.98–36.48** |

- Annualised at 730 running hours: **USD 431.71–437.71 per year**, taxes excluded.
- The fixed lower and upper bounds come from the unreadable stored snapshot size; no exact snapshot byte count is claimed.
- S3 request count is unmeasured; the estimate uses an illustrative small usage of about USD 0.014 per month.

## 4. Milestone A hypothetical reference — optional assumptions, not the deployed configuration

This is the historical AWS Pricing Calculator export from the Milestone A proposal, 5 December 2026, for a hypothetical commercial account. It is kept only as a reference. It assumes 40 GB S3 storage, daily snapshots and a CloudWatch line that includes an alarm; **none of those assumptions matches the deployed configuration, and no CloudWatch alarm exists**.

| Service | Milestone A assumption | USD per month |
|---|---|---:|
| EC2 `t3.medium` | 730 h plus 8 GiB root EBS | 31.01 |
| EBS | 10 GiB `gp3` plus assumed daily snapshots | 3.55 |
| S3 Standard | Assumed 40 GB plus requests | 1.85 |
| Public IPv4 | 1 in-use address, 730 h | 3.65 |
| CloudWatch | Assumed metrics, logs, dashboard, alarm | 2.61 |
| NAT Gateway and cross-AZ transfer | Not deployed | 0.00 |
| **Total** | 31.01 + 3.55 + 1.85 + 3.65 + 2.61 | **USD 42.67 per month** (USD 512.04 per year) |

The arithmetic of this reference is correct for its stated assumptions. It is higher than the actual-configuration estimate because it assumes 40 GB of S3, daily snapshots and a CloudWatch alarm. It is **not** a cost of the deployed resources.

## 5. Cost-control choices

1. **No NAT Gateway.** The private subnet is reserved and empty, so the instance uses the Internet Gateway directly.
2. **No Elastic IP.** The address is ephemeral, and the operator finds the instance through Systems Manager.
3. **One Availability Zone.** No cross-AZ transfer charge.
4. **Stop between sessions.** Compute and public IPv4 charges stop with the instance.
5. **No CloudWatch alarm or dashboard.** Monitoring uses `/healthz`, container logs, `docker stats` and EC2 status checks.
6. **Teardown checklist.** `scripts/cleanup_checklist.sh` inventories EC2, EBS, snapshots and S3 read-only, then prints the manual deletion steps for after grading.

## 6. Sources

- Amazon EC2 On-Demand pricing, `us-east-1`: <https://aws.amazon.com/ec2/pricing/on-demand/>
- Amazon EBS pricing, `gp3` and snapshots: <https://aws.amazon.com/ebs/pricing/>
- Amazon S3 pricing, `us-east-1` Standard: <https://aws.amazon.com/s3/pricing/>
- Amazon VPC pricing, public IPv4 and NAT Gateway: <https://aws.amazon.com/vpc/pricing/>
- Amazon CloudWatch pricing: <https://aws.amazon.com/cloudwatch/pricing/>
- Milestone A proposal Pricing Calculator export, 5 December 2026 (historical hypothetical reference only)
- `evidence/aws/j_cost_explorer.json` (lab telemetry; delayed and estimated)
- Recalculation detail: `AUDIT_OUTPUT_2026-12-15/COST_RECALCULATION.md`
