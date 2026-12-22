# Security design

## IAM isolation

Every Lambda function has its own execution role. The application role has only the
basic Lambda logging policy. The analyzer can read the designated WAF log group,
write the WAF events table, and invoke Bedrock. The correlation role can scan WAF
events, write findings, invoke Bedrock, and, in Labs 12a and 12b, publish the routing
event. The SOAR and dashboard roles are separately scoped to their tables, SNS topic,
and S3 prefix.

## Deterministic controls

Python code calculates risk and selects SOAR playbooks. Bedrock formats and explains
evidence but does not authorize containment. The SOAR agent retrieves the complete
finding from DynamoDB rather than trusting the small EventBridge payload.

## Data protection

DynamoDB point-in-time recovery and server-side encryption are enabled. The Lab 12b
report bucket blocks public access, enables versioning, and uses server-side encryption.
CloudWatch logs have explicit retention. Local state, variable files, backend settings,
credentials, generated packages, and environment files are excluded by `.gitignore`.

## Human review

The supplied SOAR prompt prohibits autonomous destructive action and calls for analyst
review. Critical findings request urgent review rather than directly blocking addresses,
disabling users, or revoking credentials.
