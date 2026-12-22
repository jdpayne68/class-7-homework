# Lab_1c_Incident_Runbook

PART IV — Mandatory Incident Runbook

Students must follow this order. Deviations lose points.

RUNBOOK SECTION 1 — Acknowledge

1.1 Confirm Alert
  aws cloudwatch describe-alarms \
  --alarm-name lab-db-connection-failure \
  --query "MetricAlarms[ ].StateValue"

## Set terminal to us-west-2 for this session only

export AWS_DEFAULT_REGION=us-west-2

aws cloudwatch describe-alarms \
  --alarm-name armageddon-lab-1c-lab-db-connection-failure\
  --query "MetricAlarms[].StateValue"
 --region us-west-2

aws cloudwatch describe-alarms \
  --alarm-names "armageddon-lab-1c-db-connection-failure" \
  --query "MetricAlarms[0].{State:StateValue,Metric:MetricName,Namespace:Namespace,Period:Period,Threshold:Threshold,EvalPeriods:EvaluationPeriods}" \
  --region us-west-2

Expected:
  ALARM

The "db-connection-failure" alarm went off, but for the state is "Insufficient data", so we need to dig in a little deeper.

![alt text](lab-1c-cloudwatch-describe-alarms.png)

Looking in the console under CloudWatch --> Alarms --> armageddon-lab-1c-db-connection-failure, we see that an alarm state was achieve several times but due to insufficient data, it didn't stay in alarm. So, the alarm didn't fire.

![alt text](lab-1c-cloudwatch-alarms-db-connection-failure.png)

In Cloudwatch under Log events, we see both HTTP 404 and 405 errors ("not found" and "method not allowed" which tells us that the app is down).

![alt text](lab-1c-log-events-404-and-405-errors.png)

RUNBOOK SECTION 2 — Observe
2.1 Check Application Logs

      aws logs filter-log-events \
      --log-group-name /aws/ec2/lab-rds-app \
      --filter-pattern "ERROR"

aws logs filter-log-events \
      --log-group-name /aws/ec2/armageddon-lab-1c-rds-app \
      --filter-pattern "ERROR"

aws logs filter-log-events \
  --region us-west-2 \
  --log-group-name "/aws/ec2/armageddon-lab-1c-rds-app" \
  --max-items 5 \
  --query "events[].message" \
  --output text

Expected:
  Clear DB connection failure messages

![alt text](lab-1c-DB-connection-failure-messages.png)

2.2 Identify Failure Type
Students must classify:
  Credential failure?
  Network failure?
  Database availability failure?

This classification is graded.

This failure is: Network failure

RUNBOOK SECTION 3 — Validate Configuration Sources

3.1 Retrieve Parameter Store Values

      aws ssm get-parameters \
        --names /lab/db/endpoint /lab/db/port /lab/db/name \
        --with-decryption

Expected:
  Endpoint + port returned

![alt text](lab-1c-parameter-store-values.png)

3.2 Retrieve Secrets Manager Values

      aws secretsmanager get-secret-value \
      --secret-id lab/rds/mysql

aws secretsmanager get-secret-value \
      --secret-id armageddon-lab-1c/rds/mysql

Expected:
  Username/password visible
  Compare against
 known-good state

![alt text](lab-1c-secrets-manager-values.png)

RUNBOOK SECTION 4 — Containment
4.1 Prevent Further Damage
  Do not restart EC2 blindly
  Do not rotate secrets again
  Do not redeploy infrastructure

Students must explicitly state
  “System state preserved for recovery.”

### System state preserved for recovery

RUNBOOK SECTION 5 — Recovery
Recovery Paths (Depends on Root Cause)
    If Credential Drift
        Update RDS password to match Secrets Manager
        OR
        Update Secrets Manager to known-good value

    If Network Block
        Restore EC2 security group access to RDS on 3306
 
    If DB Stopped
        Start RDS and wait for available

Verify Recovery
    curl http://<EC2_PUBLIC_IP>/list

curl <http://ec2-35-160-18-194.us-west-2.compute.amazonaws.com//list>

Expected:
    Application returns data
    No errors

![alt text](lab-1c-verification-of-recovery.png)

RUNBOOK SECTION 6

— Post-Incident Validation
6.1 Confirm Alarm Clears

    aws cloudwatch describe-alarms \
      --alarm-name lab-db-connection-failure \
      --query "MetricAlarms[].StateValue"

aws cloudwatch describe-alarms \
  --region us-west-2 \
  --alarm-names "lab-db-connection-failure" \
  --query "MetricAlarms[0].StateValue" \
  --output text

Expected:
    OK

![alt text](lab-1c-alarms-cleared.png)

6.2 Confirm Logs Normalize

    aws logs filter-log-events \
      --log-group-name /aws/ec2/lab-rds-app \
      --filter-pattern "ERROR"

Expected:
    No new errors

aws logs filter-log-events \
  --region us-west-2 \
  --log-group-name "/aws/ec2/armageddon-lab-1c-rds-app" \
  --max-items 5 \
  --query "events[].message" \
  --output text

![alt text](lab-1c-logs-normalized.png)

PART V — Grading Rubric (100 Points)

| Category                       | Points |
| ------------------------------ | ------ |
| Alarm acknowledged via CLI     | 10     |
| Correct failure classification | 20     |
| Logs used correctly            | 15     |
| Parameter Store validated      | 10     |
| Secrets Manager validated      | 10     |
| Correct recovery action        | 20     |
| No redeploy / no guesswork     | 10     |
| Clear incident summary         | 5      |

PART VI — Required Incident Report (Short)
Students must submit:
    Incident Summary
    What failed?
    How was it detected?

Root cause
    There was no security group which allowed inbound traffic from the EC2 to the RDS db.
    
Time to recovery
    Within 7 minutes of discovery (roughly)

Preventive Action
    One improvement to reduce MTTR

    One improvement to prevent recurrence

PART VII — What This Actually Teaches
By completing this lab, students demonstrate:
    On-call discipline
    Root cause analysis
    Cloud-native recovery
    Proper secret handling
    Operational maturity

This is exactly what separates:
    “I passed an AWS cert” from
    “I can be trusted with production.”
