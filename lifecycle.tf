locals {
  # Container app modules (ECS, Fargate, ECS/Fargate tasks, EKS, Lambda-container) inject the ECR
  # repository name into app_metadata as "image_repo_name". It is blank for apps that do not manage
  # an ECR repository (e.g. an app deployed from an external image), in which case this capability
  # is a no-op.
  image_repo_name = lookup(var.app_metadata, "image_repo_name", "")

  # Only manage a policy when we have a repo and at least one rule.
  enabled = local.image_repo_name != "" && length(var.rules) > 0

  # ECR requires the catch-all tagStatus "any" rule to have the highest rulePriority (evaluated last),
  # so order "untagged" rules ahead of "any" rules before assigning sequential priorities.
  ordered_rules = concat(
    [for r in var.rules : r if r.tag_status == "untagged"],
    [for r in var.rules : r if r.tag_status == "any"],
  )

  # Encode each rule to JSON inside the type conditional. This keeps the conditional between two
  # strings, so Terraform never unifies the two differently-shaped selection objects into a
  # map(string) (which would stringify countNumber and cause ECR to reject the policy). It also
  # lets keep_last rules omit countUnit, which ECR only permits on sinceImagePushed rules.
  rule_jsons = [for idx, r in local.ordered_rules : (
    r.type == "keep_last"
    ? jsonencode({
      rulePriority = idx + 1
      description  = "Keep last ${r.value} ${r.tag_status} image(s)"
      selection    = { tagStatus = r.tag_status, countType = "imageCountMoreThan", countNumber = r.value }
      action       = { type = "expire" }
    })
    : jsonencode({
      rulePriority = idx + 1
      description  = "Expire ${r.tag_status} image(s) older than ${r.value} day(s)"
      selection    = { tagStatus = r.tag_status, countType = "sinceImagePushed", countUnit = "days", countNumber = r.value }
      action       = { type = "expire" }
    })
  )]

  policy_json = "{\"rules\":[${join(",", local.rule_jsons)}]}"
}

resource "aws_ecr_lifecycle_policy" "this" {
  count      = local.enabled ? 1 : 0
  repository = local.image_repo_name
  policy     = local.policy_json
}
