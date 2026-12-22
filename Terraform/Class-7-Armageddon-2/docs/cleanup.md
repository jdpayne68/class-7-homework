# Cleanup

Destroy the same Terraform root that created the resources:

```bash
cd phase-1/<lab>/terraform
terraform plan -destroy -out=destroy.tfplan
terraform apply destroy.tfplan
```

Lab 12b uses an S3 report bucket. Terraform cannot delete a nonempty bucket, so remove
report objects and object versions before destroy when reports have been generated.

After successful destruction, verify removal of:

- API Gateway REST API and stage
- WAF Web ACL, association, and logging configuration
- Lambda functions and the ReportLab layer where applicable
- EventBridge rules, targets, and Lambda permissions
- DynamoDB tables
- SNS topic and subscription where applicable
- S3 report bucket where applicable
- CloudWatch log groups
- IAM roles and inline policies

Never delete a shared Terraform backend bucket as part of a lab cleanup.
