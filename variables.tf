variable "app_metadata" {
  description = <<EOF
Nullstone automatically injects metadata from the app module into this module through this variable.
This variable is a reserved variable for capabilities.
EOF

  type    = map(string)
  default = {}
}

variable "rules" {
  type = list(object({
    type       = string
    value      = number
    tag_status = optional(string, "any")
  }))
  default = [
    { type = "keep_last", value = 10, tag_status = "any" },
    { type = "expire_after_days", value = 14, tag_status = "untagged" },
  ]
  description = <<EOF
A simplified set of ECR lifecycle rules to apply to the app's image repository.

Each rule is an object:
  - type:       "keep_last" | "expire_after_days"
                  keep_last          => retain only the most recent N images (by push time)
                  expire_after_days  => expire images older than N days since they were pushed
  - value:      the N above (number of images for keep_last, number of days for expire_after_days)
  - tag_status: "any" | "untagged" (default "any")
                  "any" applies the rule to all images; "untagged" applies only to untagged images.

Notes:
  - "tagged" is intentionally unsupported: ECR requires a tag prefix/pattern filter for tagged rules,
    which this simplified schema does not expose.
  - Rule priorities are assigned automatically. Rules with tag_status "untagged" are ordered before
    "any" rules, as ECR requires the catch-all "any" rule to be evaluated last.
  - keep_last counts by push recency, not by "in use". Keep N comfortably above your active deploy +
    rollback window so a lifecycle rule never expires an image digest a running workload still needs.
EOF

  validation {
    condition     = alltrue([for r in var.rules : contains(["keep_last", "expire_after_days"], r.type)])
    error_message = "Each rule 'type' must be either \"keep_last\" or \"expire_after_days\"."
  }
  validation {
    condition     = alltrue([for r in var.rules : contains(["any", "untagged"], r.tag_status)])
    error_message = "Each rule 'tag_status' must be either \"any\" or \"untagged\". \"tagged\" is not supported because this module does not expose tag prefix/pattern filters, which ECR requires for tagged rules."
  }
  validation {
    condition     = alltrue([for r in var.rules : r.value > 0])
    error_message = "Each rule 'value' must be greater than 0."
  }
}
