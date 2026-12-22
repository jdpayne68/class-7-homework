# Student Deliverables (with Screenshot References)

> This file is set up to **reference your screenshots** directly.  
> Keep this `.md` in the **same folder** as the `.png` files listed below.

---

## 1) Screenshots

### 1.1 RDS Security Group inbound rule (source = `sg-ec2-lab`)

**Requirement:** Show TCP **3306** inbound where **Source** references the **EC2 security group** (e.g., `sg-ec2-lab`), **not** a CIDR.

![RDS SG inbound rule using source = sg-ec2-lab](./RDS-inbound-rule-using-source-equals-sg-ec2-lab.png)

Per best practice, the DB inbound traffic is limited to traffic coming **only from the application EC2** for greater security (least privilege). This prevents direct access from the internet or unrelated resources.

### 1.2 EC2 role attached

**Requirement:** Show the EC2 instance has an IAM instance profile/role attached.

![EC2 role attached](./EC2-role-attached.png)

### 1.3 `/list` output showing at least 3 notes

**Requirement:** Show the application `/list` output with **≥ 3 notes**.

![List output showing at least 3 notes](./notes-app-list-output.png)

---

## 2) Short Answers

### 2a. Why is DB inbound source restricted to the EC2 security group?

Per best practice, the DB inbound traffic is limited to traffic coming **only from the application EC2** for greater security (least privilege). This prevents direct access from the internet or unrelated resources.

### 2b. What port does MySQL use?

**3306**

### 2c. Why is Secrets Manager better than storing creds in code/user-data?

Secrets Manager is more secure than hardcoding credentials in user-data or code because:

- credentials aren’t exposed in user-data / instance metadata / logs or source control
- you can rotate secrets and audit access
- access is controlled via IAM policies and can be scoped tightly to only the needed secret

---

## 3) Evidence for Audits / Labs (Recommended Output)

### 3.1 Describe Security Groups (JSON evidence)

![describe-security-groups output (RDS SG)](./describe-sgs-output-in-json-1.png)

![describe-security-groups output (EC2 SG)](./describe-sgs-output-in-json-2.png)

### 3.2 Describe RDS DB Instance (JSON evidence)

![describe-db-instances output in JSON](./describe-rds-db-instances-output-in-json.png)

### 3.3 Describe Secret (JSON evidence)

![describe-secret output in JSON](./describe-secret-output-in-json.png)

### 3.4 Describe EC2 Instance (JSON evidence)

![describe-instances output in JSON](./describe-ec2-instance-by-id-output-in-json.png)

### 3.5 IAM: list attached role policies (JSON evidence)

![iam list-attached-role-policies output in JSON](./iam-list-attached-role-policies-output-in-json.png)

---

## 4) Required Explanations (Answer These)

### 4.1 Why each rule exists

- **RDS SG inbound: TCP 3306 from EC2 SG**  
  Exists so only the app tier (EC2) can reach the DB over MySQL.
- **EC2 SG inbound: HTTP (and SSH if used)**  
  Exists so users/admins can reach the instance as designed for the lab (should be restricted to trusted sources).
- **EC2 IAM role allowing Secrets Manager reads for this secret**  
  Exists so the app can retrieve DB credentials securely at runtime.

### 4.2 What would break if removed

- Remove **RDS SG ingress from EC2 SG** → app cannot connect to DB; `/init`, `/add`, `/list` fail with timeouts/connection refused.
- Remove **EC2 role/instance profile** → app cannot read the secret; DB connection fails because creds/host can’t be retrieved.
- Remove **permission to read the secret** → `get-secret-value` returns `AccessDenied`, app fails.

### 4.3 Why broader access is forbidden

- Allowing `0.0.0.0/0` to DB port 3306 exposes the database to the internet, increasing risk of brute-force attacks and compromise.
- Broad Secrets Manager permissions increase blast radius (one compromise reveals multiple secrets).

### 4.4 Why this role exists

To grant the EC2 instance **just enough** permission to read the specific secret needed for DB access (least privilege).

### 4.5 Why it can read this secret

The role has an IAM policy granting `secretsmanager:GetSecretValue` (and typically `DescribeSecret`) scoped to the ARN of the target secret.

### 4.6 Why it cannot read others

Properly-scoped policies restrict access to a specific secret ARN (or tight path), so other secrets are denied by default.

---

## 5) Technical Verifications (Screenshots)

### 5.1 Verify EC2 Instance exists and is running

![Verify EC2 Instance](./6.1-verify-instance-exists by-listing-instance-id-and-is-running.png)

### 5.2 Verify IAM Role attached to EC2

![Verify IAM Role attached](./6.2-verify-the-iam-role-attached-to-ec2.png)

### 5.3 Verify RDS DB instance state

![Verify RDS state](./6.3-verify-rds-db-instance-state.png)

### 5.4 Verify RDS Endpoint (connectivity target)

![Verify RDS endpoint](./6.4-verify-rds-endpoint-connectivity-target.png)

### 5.5 Verify Security Group rules (critical)

![Verify SG rules](./6.5-verify-sg-rules-critical.png)

### 5.6 Verify Secrets Manager access (from EC2)

![Verify secret read](./6.6-verify-secrets-manager-access-from-ec2.png)

### 5.7 Verify DB connectivity (from EC2)

![Verify MySQL connectivity](./6.7-verify database-connectivity-from-ec2.png)

### 5.8 Verify data path end-to-end (browser)

![End-to-end (init)](./6.8-verify-data-path-end-to-end-11.png)

![End-to-end (add)](./6.8-verify-data-path-end-to-end-2.png)

![End-to-end (list)](<./6.8-verify-data-path-end-to-end-3.png>)

---

## 6) Final Check (Gates)

### 6.1 Gate results (PASS)

![Final test results pass](<./final-test-results-pass.png>)
