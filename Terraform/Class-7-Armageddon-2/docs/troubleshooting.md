# Troubleshooting

## `Reference to undeclared resource`

Run Terraform from the selected lab's `terraform/` directory. Do not mix files from
another lab. All active Terraform files in a lab are loaded together regardless of
filename, while the numeric prefixes make review order predictable.

## `Failed to write terraform.tfvars`

Confirm the file is writable and is not a directory. Create it from the example:

```bash
cp terraform.tfvars.example terraform.tfvars
chmod 600 terraform.tfvars
```

## Bedrock `AccessDeniedException`

Confirm the selected model is enabled in the same Region and the execution role allows
`bedrock:InvokeModel`. Some models require an inference profile ID rather than a direct
foundation-model ID; update `bedrock_model_id` accordingly.

## No WAF records

Verify the Web ACL is associated with the deployed API Gateway stage, WAF logging is
enabled, the log group name begins with `aws-waf-logs-`, and test traffic actually
matches a managed rule.

## Lab 12b missing `reportlab`

From `phase-1/lab12b`, run:

```bash
./scripts/build-reportlab-layer.sh
```

Then rerun `terraform plan` or `terraform apply`.

## Provider or lock-file mismatch

Run `terraform init -upgrade` only when the team intentionally updates provider
versions, then review and commit the resulting `.terraform.lock.hcl` changes.
