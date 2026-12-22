# Project 04 Gate B3 - Entra ID as the identity provider for the private MCP gateway.
# Creates: the MCP API app (v2 access tokens, banking:read scope, app roles),
# a public test client (device code sign-in), admin consent, and Chewbacca's role assignments.
# Entra ID Free: direct user-to-app-role assignment only (group assignment needs P1/P2).

terraform {
  required_version = ">= 1.10" # S3 native locking (use_lockfile)

  backend "s3" {
    bucket       = "terraform-state-jdpayne"
    key          = "seir-project04/b3-entra/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }

  required_providers {
    azuread = { source = "hashicorp/azuread", version = "~> 3.0" }
    random  = { source = "hashicorp/random", version = "~> 3.6" }
  }
}

provider "azuread" {
  tenant_id = var.tenant_id
}

data "azuread_user" "test_user" {
  user_principal_name = var.test_user_upn
}

locals {
  # App role values are what the B3 verifier and OPA policy read.
  # account.<id> roles become the token's account grants (see b2/identity.py).
  roles = {
    ledger_observer    = "Ledger observer: read-only account summary and history"
    fraud_investigator = "Fraud investigator: read-only account summary and history"
    "account.1001"     = "Read access grant for synthetic account 1001"
    "account.1002"     = "Read access grant for synthetic account 1002"
  }
}

resource "random_uuid" "role" {
  for_each = local.roles
}

resource "random_uuid" "scope" {}

# ---------- Resource: the MCP gateway API ----------
resource "azuread_application" "mcp_api" {
  display_name     = "seir-p04-b3-mcp-api"
  sign_in_audience = "AzureADMyOrg"

  api {
    requested_access_token_version = 2 # v2 tokens: aud = this app's client ID, iss ends in /v2.0

    oauth2_permission_scope {
      id                         = random_uuid.scope.result
      value                      = "banking:read"
      type                       = "User"
      enabled                    = true
      admin_consent_display_name = "Read synthetic banking data through the MCP gateway"
      admin_consent_description  = "Allows the client to call read-only MCP banking tools for the signed-in user."
      user_consent_display_name  = "Read synthetic banking data"
      user_consent_description   = "Allows the app to call read-only MCP banking tools for you."
    }
  }

  dynamic "app_role" {
    for_each = local.roles
    content {
      id                   = random_uuid.role[app_role.key].result
      value                = app_role.key
      display_name         = app_role.key
      description          = app_role.value
      allowed_member_types = ["User"]
      enabled              = true
    }
  }

  lifecycle {
    ignore_changes = [identifier_uris] # managed by azuread_application_identifier_uri below
  }
}

resource "azuread_application_identifier_uri" "mcp_api" {
  application_id = azuread_application.mcp_api.id
  identifier_uri = "api://${azuread_application.mcp_api.client_id}"
}

resource "azuread_service_principal" "mcp_api" {
  client_id                    = azuread_application.mcp_api.client_id
  app_role_assignment_required = true # only assigned users can get a token for this API
}

# ---------- Client: public test client for device code sign-in ----------
resource "azuread_application" "test_client" {
  display_name                   = "seir-p04-b3-test-client"
  sign_in_audience               = "AzureADMyOrg"
  fallback_public_client_enabled = true # device code flow, no client secret

  public_client {
    redirect_uris = ["http://localhost"]
  }

  required_resource_access {
    resource_app_id = azuread_application.mcp_api.client_id
    resource_access {
      id   = random_uuid.scope.result
      type = "Scope"
    }
  }
}

resource "azuread_service_principal" "test_client" {
  client_id = azuread_application.test_client.client_id
}

# Admin consent for the test client to request banking:read (no user consent prompt).
resource "azuread_service_principal_delegated_permission_grant" "test_client" {
  service_principal_object_id          = azuread_service_principal.test_client.object_id
  resource_service_principal_object_id = azuread_service_principal.mcp_api.object_id
  claim_values                         = ["banking:read"]
}

# ---------- Test user role assignments ----------
resource "azuread_app_role_assignment" "test_user" {
  for_each            = toset(var.test_user_roles)
  app_role_id         = azuread_service_principal.mcp_api.app_role_ids[each.value]
  principal_object_id = data.azuread_user.test_user.object_id
  resource_object_id  = azuread_service_principal.mcp_api.object_id
}
