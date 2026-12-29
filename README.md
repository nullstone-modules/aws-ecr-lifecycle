# aws-ecr-lifecycle

Nullstone capability that attaches an [ECR lifecycle policy](https://docs.aws.amazon.com/AmazonECR/latest/userguide/LifecyclePolicies.html)
to the ECR repository backing a container-image app, pruning old images to reduce vulnerability-scan
noise and storage.

Works with any app whose deploy artifact is a container image in ECR:

- ECS / Fargate (`container`)
- EKS (`container`)
- Lambda, container-image packaging (`serverless`)

Apps without an ECR repository (e.g. zip-based Lambda) cleanly no-op.

## Variables

### `rules`

A simplified list of lifecycle rules. Each rule:

| Field        | Values                              | Description                                                        |
|--------------|-------------------------------------|--------------------------------------------------------------------|
| `type`       | `keep_last` \| `expire_after_days`  | Retain the most recent N images, or expire images older than N days |
| `value`      | number                              | N images (`keep_last`) or N days (`expire_after_days`)             |
| `tag_status` | `any` \| `untagged` (default `any`) | Apply to all images, or only untagged images                       |

Default:

```hcl
rules = [
  { type = "keep_last",         value = 10, tag_status = "any" },
  { type = "expire_after_days", value = 14, tag_status = "untagged" },
]
```

## Notes

- **`tagged` is not supported.** ECR requires a tag prefix/pattern filter for tagged rules, which this
  simplified schema intentionally does not expose.
- **Rule priorities are assigned automatically.** `untagged` rules are ordered ahead of `any` rules,
  because ECR requires the catch-all `any` rule to be evaluated last.
- **`keep_last` counts by push recency, not by "in use."** Keep N comfortably above your active deploy
  + rollback window; otherwise a rule can expire an image digest a running workload still needs, which
  breaks the next pull (new task/pod, scale-out, host recycle, or new Lambda version).
- This prunes stale images (scan **noise**); it does not patch the image you actually run. Rebuild on a
  patched base image to remediate a vulnerability in a live image.
