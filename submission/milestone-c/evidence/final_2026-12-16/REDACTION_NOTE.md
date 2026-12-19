# Redaction note — final verification evidence, 16 December 2026

These files are **redacted copies** of the owner-supplied files in `deliverables/evidence_2026-12-16/`. The originals were not changed and are not part of this package.

| Original file | Redacted copy in this folder | Redactions |
|---|---|---|
| `PowerShell.txt` | `powershell_2026-12-16_redacted.txt` | AWS account ID; personal name in the operator ARN; lab user name; GitHub account name in the clone URL; S3 bucket name (contains a personal name); local `SECRET_KEY`; local database password; seed admin and student passwords; test database password. |
| `Session Manager.txt` | `session_manager_2026-12-16_redacted.txt` | AWS account ID (including inside policy ARNs); S3 bucket name; authorization request ID. |
| `Screenshot 2026-12-16 151002.png` | `screenshot_151002_redacted.png` | S3 bucket name (black rectangles). |
| `Screenshot 2026-12-16 151014.png` | `screenshot_151014_redacted.png` | AWS account ID in the three `VocLabPolicy*` ARN and policy-name rows (black rectangles). |
| `Screenshot 2026-12-16 151022.png` | `screenshot_151022_redacted.png` | AWS account ID and authorization request ID in the `CreateUser` error (black rectangles). |
| `aws_checks_2026-12-16_owner-provided.txt` | `aws_checks_2026-12-16_redacted.txt` | Local user name and host name in the shell prompt; AWS account ID (caller identity and IAM ARN); lab user name and personal ARN suffix in the caller identity; public IPv4 address; S3 bucket name. |

Placeholders used in the text copies: `<AWS_ACCOUNT_ID>`, `<PERSON_NAME>`, `<PERSONAL_NAME>`, `<LAB_USER>`, `<GITHUB_ACCOUNT>`, `<S3_BUCKET_NAME>`, `<PUBLIC_IP>`, `<LOCAL_USER>`, `<LOCAL_HOST>`, `<SECRET_KEY>`, `<DB_PASSWORD>`, `<SEED_ADMIN_PASSWORD>`, `<SEED_STUDENT_PASSWORD>`, `<TEST_DB_PASSWORD>`, `<AUTHORIZATION_ID>`.

The text copies start with a header line that marks them as redacted copies. The screenshots were edited only by drawing black rectangles over the listed values; all other pixels are unchanged. Resource identifiers such as the instance ID and volume IDs are kept because they are not account IDs, names or tokens.
