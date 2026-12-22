# Lab 12b: Lab 12a plus executive PDF and JSON reporting

This directory is a complete, independent Terraform root. It deliberately contains
all code required for this lab so a teammate can deploy and destroy it without
referencing another lab directory.
This copy of the correlation agent publishes a minimal EventBridge routing event after it stores a finding.

Before `terraform plan` or `terraform apply`, build the ReportLab Lambda layer:

```bash
./scripts/build-reportlab-layer.sh
```


## Quick start

```bash
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
cd terraform
terraform init
terraform fmt -check
terraform validate
terraform plan
```

The default local Terraform state is suitable for individual class testing. For a
shared S3 backend, copy `backend.tf.example` to the ignored `02-backend.tf`,
create `backend.hcl` from `backend.hcl.example`, and initialize with:

```bash
terraform init -backend-config=backend.hcl
```

## File naming

Only active `.tf` files use the team's numeric ordering convention (`00-`, `01-`,
`02-`, and so on). Python, Markdown, JSON, `.hcl.example`, and `.tfvars.example`
files are not numbered.

## Safety

Do not commit `terraform.tfvars`, `backend.hcl`, state files, generated ZIP files,
or the `.terraform/` directory. The provider lock file is intentionally committed.
