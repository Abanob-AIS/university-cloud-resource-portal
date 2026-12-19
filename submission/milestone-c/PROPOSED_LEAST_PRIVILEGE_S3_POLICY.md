# Proposed least-privilege S3 policy — PROPOSED, NOT APPLIED

**Status: PROPOSED, NOT APPLIED.** The AWS Academy Learner Lab denies IAM policy creation (`iam:CreateUser` returned `AccessDenied` on 16 December 2026). This policy was written for review only. It was not attached to any role and was not applied to the bucket.

## Actions checked against the storage code

`app/services/s3_service.py` is the only AWS client in the running application. Its `S3Storage` class calls:

| Code path | S3 call | Required action | Resource |
|---|---|---|---|
| `S3Storage.store()` | `put_object(..., ServerSideEncryption="AES256")` | `s3:PutObject` | `arn:aws:s3:::<S3_BUCKET_NAME>/attachments/*` |
| `S3Storage.retrieve_stream()` | `get_object()` | `s3:GetObject` | `arn:aws:s3:::<S3_BUCKET_NAME>/attachments/*` |
| `S3Storage.download_url()` | `generate_presigned_url("get_object", ...)` | `s3:GetObject` (the presigned GET uses the signer's permission) | `arn:aws:s3:::<S3_BUCKET_NAME>/attachments/*` |
| `S3Storage.delete()` | `delete_object()` | `s3:DeleteObject` (best-effort cleanup after a failed database commit) | `arn:aws:s3:::<S3_BUCKET_NAME>/attachments/*` |

The application does not list the bucket, so `s3:ListBucket` is not included. Bucket-level configuration (versioning, AES256 default encryption, Block Public Access) was done once by the operator and is not part of the application policy.

## Proposed policy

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
