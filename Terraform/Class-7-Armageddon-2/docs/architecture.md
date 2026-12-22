# Armageddon Phase 1 architecture

## Lab 12

API Gateway → protected Lambda, with AWS WAF attached to the API stage. WAF logs are
written to CloudWatch Logs. A scheduled analyzer Lambda normalizes recent WAF events,
stores them in DynamoDB, and requests a Bedrock summary. A scheduled correlation
Lambda reads those events and stores deterministic findings in a second table.

## Lab 12a

Lab 12a retains the full Lab 12 stack. After storing a finding, the correlation Lambda
publishes a minimal EventBridge event. EventBridge invokes the SOAR Lambda, which
retrieves the authoritative finding, applies a deterministic playbook, writes an
incident, publishes an SNS notification when required, and updates the finding.

## Lab 12b

Lab 12b retains the full Lab 12a stack. A scheduled dashboard Lambda scans the three
DynamoDB tables, creates synchronized PDF and JSON reports, and writes them to an
encrypted, versioned S3 bucket.
