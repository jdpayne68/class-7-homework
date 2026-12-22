# Lab D: Cognito-Protected Serverless API, Terraform Rebuild

This folder is a clean, independently deployable Terraform rebuild of the original
Lab D Cognito exercise. It preserves the learning goal of the instructor's lab while
replacing the ClickOps infrastructure with reproducible Infrastructure as Code.

The original `lab1d` folder should remain unchanged as historical work and evidence.

## Learning objectives

This lab demonstrates:

- Amazon Cognito user-pool authentication
- Required TOTP multi-factor authentication
- API Gateway REST API integration with a Cognito user-pool authorizer
- Python and Node.js AWS Lambda runtimes
- Lambda execution roles and CloudWatch logging
- AWS WAF protection and WAF logging
- Terraform-managed deployment and cleanup
- The difference between an ID token and an access token

## Architecture

```text
Client
  |
  | Authorization: <ID token>
  v
AWS WAF
  |
  v
API Gateway REST API
  |
  | Cognito user-pool authorizer
  v
Python Lambda or Node.js Lambda
  |
  v
CloudWatch Logs
```

The API methods intentionally have no OAuth authorization scopes. API Gateway
therefore validates an ID token through the Cognito user-pool authorizer. Access-token
scope authorization belongs in a later authorization lab.


## Lab scope decision

This Terraform rebuild intentionally uses authenticator-app TOTP as the MFA method.
SMS MFA was omitted because it requires additional Amazon SNS, SMS, and phone-number
configuration that was not required for this completed exercise.

## Folder structure

```text
lab1d-terraform/
├── .gitignore
├── README.md
├── evidence/
├── lambda/
│   ├── node/index.js
│   └── python/lambda_function.py
├── scripts/
│   ├── authenticate_and_test.py
│   ├── create_test_user.py
│   ├── requirements.txt
│   └── validate.sh
└── terraform/
    ├── 00-versions.tf
    ├── 01-provider.tf
    ├── 02-data.tf
    ├── 03-variables.tf
    ├── 04-locals.tf
    ├── 05-iam.tf
    ├── 06-cognito.tf
    ├── 07-cloudwatch.tf
    ├── 08-lambda.tf
    ├── 09-api-gateway.tf
    ├── 10-waf.tf
    ├── 11-outputs.tf
    ├── backend.hcl.example
    ├── backend.tf.example
    └── terraform.tfvars.example
```

Only active `.tf` files use numeric prefixes.

## Prerequisites

- Terraform
- AWS CLI configured for the intended lab account
- Python 3
- Node.js, for the local syntax check
- Permission to create Cognito, Lambda, IAM, API Gateway, WAF, and CloudWatch resources

Confirm the active AWS identity before deployment:

```bash
aws sts get-caller-identity
aws configure get region
```

## 1. Configure Terraform

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars
```

Review `terraform.tfvars`. It contains no credentials or secrets.

## 2. Initialize and validate

From the `lab1d-terraform` folder:

```bash
chmod +x scripts/validate.sh
./scripts/validate.sh
```

Or run the Terraform commands manually:

```bash
terraform -chdir=terraform fmt
terraform -chdir=terraform init
terraform -chdir=terraform validate
```

`terraform init` creates `.terraform.lock.hcl`. Commit that lock file with the lab.

## 3. Review the plan

```bash
terraform -chdir=terraform plan -out=tfplan
terraform -chdir=terraform show tfplan
```

The plan should create a new Cognito user pool and app client, not import or reuse
the original ClickOps resources.

## 4. Apply

```bash
terraform -chdir=terraform apply tfplan
```

Display the useful outputs:

```bash
terraform -chdir=terraform output
```

The user-pool client ID is an identifier, not a password. The app client is deliberately
created without a client secret.

## 5. Create the test user

Create a local Python environment:

```bash
python3 -m venv .venv
source .venv/bin/activate
python -m pip install -r scripts/requirements.txt
```

Run the test-user helper:

```bash
python scripts/create_test_user.py
```

The script prompts for a username, email address, and temporary password. It does not
save the password.

## 6. Complete password and TOTP setup, then test

```bash
python scripts/authenticate_and_test.py
```

The script handles:

1. Username and password authentication
2. `NEW_PASSWORD_REQUIRED`, when applicable
3. `MFA_SETUP`
4. TOTP association and verification
5. `SOFTWARE_TOKEN_MFA` on later sign-ins
6. An unauthenticated API request, expected to return HTTP 401
7. Authenticated Python and Node requests using the ID token, expected to return HTTP 200

During initial TOTP enrollment, the script opens a temporary QR code on the Mac for
Google Authenticator. The QR code contains the TOTP enrollment secret, so never
screenshot, save, commit, or share it. The temporary image is deleted after the
enrollment prompt. If the image cannot be opened, the script falls back to displaying
the manual authenticator secret.

The script does not write tokens to disk. Use `--show-id-token` only when necessary:

```bash
python scripts/authenticate_and_test.py --show-id-token
```

## 7. Suggested evidence

Save screenshots or redacted command output showing:

- `terraform validate` succeeded
- Terraform plan summary
- Cognito user pool and app client created
- API call without a token returned 401
- Python API call with an ID token returned 200
- Node API call with an ID token returned 200
- WAF blocked the test XSS query
- CloudWatch Lambda logs
- Terraform destroy completed

Never capture passwords, TOTP secrets, full JWTs, refresh tokens, or MFA sessions.

Test WAF after authentication:

```text
/python?name=<script>alert(1)</script>
```

The managed common rule set should block the request. URL-encode the value when
testing from a shell.

## 8. Destroy the lab

After collecting evidence:

```bash
terraform -chdir=terraform destroy
```

Confirm that the Cognito user pool, Lambdas, REST API, Web ACL, and lab log groups
are removed.

## Security choices

- No test-user password is stored in Terraform.
- No Cognito user is managed in Terraform state.
- The app client has no client secret.
- Public self-registration is disabled.
- TOTP MFA is required.
- Lambda roles have only basic logging permissions.
- API Gateway Lambda permissions are restricted to the specific REST API paths.
- WAF logs redact the `Authorization` header.
- State, plans, generated ZIP files, tokens, and local variable files are ignored.
