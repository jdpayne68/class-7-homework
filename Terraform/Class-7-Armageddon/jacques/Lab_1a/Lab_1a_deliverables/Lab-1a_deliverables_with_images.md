# Student Deliverables (with Screenshot References)

> This file is set up to **reference your screenshots** directly.  
> Keep this `.md` in the **same folder** as the `.png` files listed below.

---

## 1) Screenshots

### 1.1 RDS Security Group inbound rule (source = `sg-ec2-lab`)

**Requirement:** Show TCP **3306** inbound where **Source** references the **EC2 security group** (e.g., `sg-ec2-lab`), **not** a CIDR.

![RDS SG inbound rule using source = sg-ec2-lab](./images/RDS-inbound-rule-using-source-equals-sg-ec2-lab.png)

Per best practice, the DB inbound traffic is limited to traffic coming **only from the application EC2** for greater security (least privilege). This prevents direct access from the internet or unrelated resources.

### 1.2 EC2 role attached

**Requirement:** Show the EC2 instance has an IAM instance profile/role attached.

![EC2 role attached](./images/EC2-role-attached.png)

### 1.3 `/list` output showing at least 3 notes

**Requirement:** Show the application `/list` output with **≥ 3 notes**.

![List output showing at least 3 notes](./images/notes-app-list-output.png)

---

## 2) Short Answers

### 2a. Why is DB inbound source restricted to the EC2 security group?

Per Best Practice, the inbound traffic of the DB is limited to that coming **from the EC2 only** for security(per the principle of least privilege). This prevents direct access from the internet or resources that should have access to the DB.

### 2b. What port does MySQL use?

'3306'

### 2c. Why is Secrets Manager better than storing creds in code/user-data?

Secrets Manager is more secure than hardcoding credentials in user-data or code because:

- It's more  secure than hardcoding the creds in the user-data.  Storing the credentials in a centralized, encrypted service reduces the risk of credential leakage.
- Also Secrets can be rotated, updated, and managed in one place. The rotation of the secrets can be automated. 

---

## 3) Evidence for Audits / Labs (Recommended Output)

### 3.1 Describe Security Groups (JSON evidence)

![describe-security-groups output (RDS SG)](./images/describe-sgs-output-in-json-1.png)

![describe-security-groups output (EC2 SG)](./images/describe-sgs-output-in-json-2.png)

### 3.2 Describe RDS DB Instance (JSON evidence)

![describe-db-instances output in JSON](./images/describe-rds-db-instances-output-in-json.png)

### 3.3 Describe Secret (JSON evidence)

![describe-secret output in JSON](./images/describe-secret-output-in-json.png)

### 3.4 Describe EC2 Instance (JSON evidence)

![describe-instances output in JSON](./images/describe-ec2-instance-by-id-output-in-json.png)

### 3.5 IAM: list attached role policies (JSON evidence)

![iam list-attached-role-policies output in JSON](./images/iam-list-attached-role-policies-output-in-json.png)

---

## 4) Required Explanations (Answer These)

### 4.1 Why each rule exists

- **RDS SG inbound: TCP 3306 from EC2 SG**  
  This SG rule exists so only the EC2 can reach the DB.
- **EC2 SG inbound: HTTP (and SSH if used)**  
  This SG allows users access to the app online via HTTP and admins access to the EC2 via SSH (the ip is restricted to a trusted resource).
- **EC2 IAM role allowing Secrets Manager reads for this secret**  
  Exists so the app can securely retrieve DB credentials.

### 4.2 What would break if removed

- Remove **RDS SG ingress from EC2 SG** → app cannot connect to DB; `/init`, `/add`, `/list` fail with timeouts/connection refused.
- Remove **EC2 role/instance profile** → app cannot read the secret; DB connection fails because creds/host can’t be retrieved.
- Remove **permission to read the secret** → `get-secret-value` returns `AccessDenied`, app fails.

### 4.3 Why broader access is forbidden

- Allowing broader access ('0.0.0.0/0`) to the DB via port 3306 exposes the database to the internet, increasing risk of attacks and compromise.
- Broad Secrets Manager permissions also increase blast radius (one compromise reveals multiple secrets).

### 4.4 Why this role exists

It exists to grant the EC2 only permission to read the specific secret needed for DB access (per the principle of least privilege).

### 4.5 Why it can read this secret

The role contains an IAM policy granting `secretsmanager:GetSecretValue` which is limited in scope to the ARN of the target secret.

### 4.6 Why it cannot read others

Due to the limited scope which restricts access to a specific secret ARN, other secrets will be denied by default.

---

## 5) Technical Verifications (Screenshots)

### 5.1 Verify EC2 Instance exists and is running

![EC2 instance listing output showing instance ID and running state in AWS CLI](./images/6.1-verify-instance-exists-by-listing-instance-id-and-is-running.png)

### 5.2 Verify IAM Role attached to EC2

![Verify IAM Role attached](./images/6.2-verify-the-iam-role-attached-to-ec2.png)

### 5.3 Verify RDS DB instance state

![Verify RDS state](./images/6.3-verify-rds-db-instance-state.png)

### 5.4 Verify RDS Endpoint (connectivity target)

![Verify RDS endpoint](./images/6.4-verify-rds-endpoint-connectivity-target.png)

### 5.5 Verify Security Group rules (critical)

![Verify SG rules](./images/6.5-verify-sg-rules-critical.png)

### 5.6 Verify Secrets Manager access (from EC2)

![Verify secret read](./images/6.6-verify-secrets-manager-access-from-ec2.png)

### 5.7 Verify DB connectivity (from EC2)

![Verify MySQL connectivity](./images/6.7-verify database-connectivity-from-ec2.png)

### 5.8 Verify data path end-to-end (browser)

![End-to-end (init)](./images/6.8-verify-data-path-end-to-end-11.png)

![End-to-end (add)](./images/6.8-verify-data-path-end-to-end-2.png)

![End-to-end (list)](./images/6.8-verify-data-path-end-to-end-3.png)

---

## 6) Final Check (Gates)

### 6.1 Gate results (PASS)

![Final test results pass](./images/final-test-results-pass.png)
