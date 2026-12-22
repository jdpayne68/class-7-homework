# Source and integration notes

The analyzer, correlation, SOAR, and executive dashboard Python agents originated
from the supplied Lab 12 materials. The Lab 12a and Lab 12b copies of the correlation
agent include one integration addition: after a finding is stored, the function calls
`events:PutEvents` with `finding_id`, `severity`, and `risk_score`. The SOAR agent then
retrieves the authoritative full finding from DynamoDB.

Terraform in this repository completes the missing wiring around the supplied agents:
API Gateway deployment and stage, WAF association and logging, least-privilege Lambda
roles, schedules, EventBridge routing, SNS, S3 reporting, and outputs.
