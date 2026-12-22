# Deployment guide

Each lab is an independent Terraform root. Deploy only one lab at a time unless you
retain the distinct default `project_name` values.

## Prerequisites

- Terraform 1.5 or later
- AWS credentials for the target account and Region
- Amazon Bedrock model access for the configured `bedrock_model_id`
- Python 3 and `pip` for the Lab 12b ReportLab layer

## Deploy a lab

```bash
cd phase-1/lab12/terraform       # or lab12a/terraform or lab12b/terraform
cp terraform.tfvars.example terraform.tfvars
terraform init
terraform fmt -check
terraform validate
terraform plan -out=tfplan
terraform apply tfplan
```

For Lab 12b, build the dependency layer from the Lab 12b directory before planning:

```bash
cd phase-1/lab12b
./scripts/build-reportlab-layer.sh
cd terraform
```

## Optional S3 backend

Local state is the default because it lets every teammate run a lab without sharing
backend credentials. To use an existing S3 state bucket:

```bash
cp backend.tf.example 02-backend.tf
cp backend.hcl.example backend.hcl
terraform init -reconfigure -backend-config=backend.hcl
```

Both local backend files are ignored by Git.

## Initial functional test

After apply, use the `api_invoke_url` output and send requests that exercise the API.
WAF logs are delivered to the lab-specific `aws-waf-logs-*` log group. The analyzer
and correlation schedules then populate the DynamoDB tables. Lab 12a additionally
routes new findings to SOAR. Lab 12b generates reports on its configured schedule or
through a manual Lambda test event.
