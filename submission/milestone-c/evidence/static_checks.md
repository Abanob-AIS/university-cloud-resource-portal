# Static validation evidence (no AWS resources touched)

Date: 2026-12-04 (UTC). Environment: Windows + Git Bash, Docker Compose CLI
`Docker Compose version v5.7.0` (satisfies the `!override` >= 2.24 requirement).

## 1. Compose override merge (EBS bind replaces the named volume)

Command:

```
PGDATA_HOST_BIND=/mnt/ebs-pgdata/pgdata docker compose -f compose.yaml -f compose.ec2.yaml config
```

Resolved `services.db` (abridged; exactly ONE volume entry — the bind
replaced `portal-pgdata`, no double mount):

```
  db:
    image: postgres:16-alpine
    volumes:
      - type: bind
        source: /mnt/ebs-pgdata/pgdata   # rendered with a Git-Bash path
                                          # prefix when run under MSYS;
                                          # on AL2023 it stays /mnt/...
        target: /var/lib/postgresql/data
```

(Note: the local run rendered `source: C:/Program Files/Git/mnt/ebs-pgdata/pgdata`
— pure MSYS path translation of the argument by Git Bash; the same command
on the Linux EC2 host yields the literal `/mnt/ebs-pgdata/pgdata`. The
override MECHANICS are what this check proves.)

Guard when the variable is unset:

```
$ docker compose -f compose.yaml -f compose.ec2.yaml config
error while interpolating services.db.volumes.[]: required variable
PGDATA_HOST_BIND is missing a value: Set PGDATA_HOST_BIND=/mnt/ebs-pgdata/pgdata
in .env on EC2          (exit code 1)
```

## 2. Shell syntax (`bash -n`)

```
OK  scripts/aws_checks.sh
OK  scripts/backup.sh
OK  scripts/check_ebs_mount.sh
OK  scripts/cleanup_checklist.sh
OK  scripts/deploy.sh
OK  scripts/e2e_check.sh
OK  scripts/mount_ebs.sh
OK  scripts/restore_snapshot.sh
```

## 3. EBS mount guard (`scripts/check_ebs_mount.sh`)

Stubbed `MOUNTPOINT_CMD` (no real mount operations):

| Case | Setup | Observed |
|---|---|---|
| Local named-volume mode | `ENV_FILE` without `PGDATA_HOST_BIND` | exit 0, "EBS guard not applicable" |
| EBS mode, mounted | bind set, stub returns 0 | exit 0, "OK: '/mnt/ebs-pgdata' is a mounted filesystem" |
| EBS mode, NOT mounted | bind set, stub returns 1 | exit 1, "Refusing to start PostgreSQL... would initialize an empty database on the EC2 root volume" |

## 4. NOT RUN locally (deferred to the Learner Lab, honest scope)

- `deploy.sh`, `backup.sh`, `restore_snapshot.sh`, `aws_checks.sh`,
  `e2e_check.sh` end-to-end execution — require an EC2 host / AWS session;
  only static syntax and the mount-guard logic were validated here.
- Real S3 integration (T4) — only mocked-boto3 behaviour is covered by
  `tests/test_storage_s3.py` (see `docs/evidence/pytest_full_run.txt`).
