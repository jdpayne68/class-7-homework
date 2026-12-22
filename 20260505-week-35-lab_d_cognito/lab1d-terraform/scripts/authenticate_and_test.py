#!/usr/bin/env python3
"""Authenticate with Cognito, complete TOTP challenges, and test protected routes."""

from __future__ import annotations

import argparse
import base64
import getpass
import json
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Any
from urllib.error import HTTPError, URLError
from urllib.request import Request, urlopen

import boto3
import qrcode
from botocore.exceptions import ClientError


ROOT_DIR = Path(__file__).resolve().parents[1]
TERRAFORM_DIR = ROOT_DIR / "terraform"


def terraform_outputs() -> dict[str, object]:
    command = ["terraform", f"-chdir={TERRAFORM_DIR}", "output", "-json"]

    try:
        result = subprocess.run(
            command,
            check=True,
            capture_output=True,
            text=True,
        )
    except FileNotFoundError as exc:
        raise RuntimeError("Terraform was not found in PATH.") from exc
    except subprocess.CalledProcessError as exc:
        detail = exc.stderr.strip() or exc.stdout.strip()
        raise RuntimeError(f"Unable to read Terraform outputs: {detail}") from exc

    raw = json.loads(result.stdout)
    return {name: item["value"] for name, item in raw.items()}


def decode_unverified_jwt_payload(token: str) -> dict[str, Any]:
    """Decode claims for display only. API Gateway performs actual verification."""
    try:
        payload = token.split(".")[1]
        padding = "=" * (-len(payload) % 4)
        return json.loads(base64.urlsafe_b64decode(payload + padding))
    except (IndexError, ValueError, json.JSONDecodeError):
        return {}


def call_api(url: str, token: str | None = None) -> tuple[int, str]:
    headers = {"Accept": "application/json"}
    if token:
        headers["Authorization"] = token

    request = Request(url, headers=headers, method="GET")

    try:
        with urlopen(request, timeout=30) as response:
            return response.status, response.read().decode("utf-8", errors="replace")
    except HTTPError as exc:
        return exc.code, exc.read().decode("utf-8", errors="replace")
    except URLError as exc:
        raise RuntimeError(f"Unable to call {url}: {exc.reason}") from exc


def respond_new_password(
    client: Any,
    client_id: str,
    username: str,
    response: dict[str, Any],
) -> dict[str, Any]:
    print()
    print("Cognito requires a permanent password.")
    first = getpass.getpass("New permanent password: ")
    second = getpass.getpass("Confirm new permanent password: ")

    if not first or first != second:
        raise ValueError("The new passwords were empty or did not match.")

    return client.respond_to_auth_challenge(
        ClientId=client_id,
        ChallengeName="NEW_PASSWORD_REQUIRED",
        Session=response["Session"],
        ChallengeResponses={
            "USERNAME": username,
            "NEW_PASSWORD": first,
        },
    )


def respond_mfa_setup(
    client: Any,
    client_id: str,
    project_name: str,
    username: str,
    response: dict[str, Any],
) -> dict[str, Any]:
    association = client.associate_software_token(Session=response["Session"])
    secret = association["SecretCode"]

    from urllib.parse import quote

    label = quote(f"{project_name}:{username}", safe="")
    issuer = quote(project_name, safe="")
    uri = (
        f"otpauth://totp/{label}"
        f"?secret={secret}&issuer={issuer}&algorithm=SHA1&digits=6&period=30"
    )

    print()
    print("TOTP setup is required.")
    print("A QR code will open on your Mac for Google Authenticator.")

    qr_path = None

    try:
        with tempfile.NamedTemporaryFile(
            prefix="lab-d-totp-",
            suffix=".png",
            delete=False,
        ) as temporary_file:
            qr_path = Path(temporary_file.name)

        qrcode.make(uri).save(qr_path)

        subprocess.run(
            ["open", str(qr_path)],
            check=True,
        )

        input(
            "Scan the QR code with Google Authenticator, "
            "then press Enter here: "
        )
    except (OSError, subprocess.CalledProcessError) as exc:
        print(f"Could not open the QR code automatically: {exc}")
        print(f"Manual authenticator secret: {secret}")
    finally:
        if qr_path is not None:
            qr_path.unlink(missing_ok=True)

    code = input("Enter the current six-digit TOTP code: ").strip()

    verification = client.verify_software_token(
        Session=association["Session"],
        UserCode=code,
        FriendlyDeviceName="Lab D Authenticator",
    )

    if verification.get("Status") != "SUCCESS":
        raise RuntimeError(
            f"TOTP verification did not succeed: {verification.get('Status')}",
        )

    return client.respond_to_auth_challenge(
        ClientId=client_id,
        ChallengeName="MFA_SETUP",
        Session=verification["Session"],
        ChallengeResponses={"USERNAME": username},
    )


def respond_software_mfa(
    client: Any,
    client_id: str,
    username: str,
    response: dict[str, Any],
) -> dict[str, Any]:
    code = input("Authenticator TOTP code: ").strip()

    return client.respond_to_auth_challenge(
        ClientId=client_id,
        ChallengeName="SOFTWARE_TOKEN_MFA",
        Session=response["Session"],
        ChallengeResponses={
            "USERNAME": username,
            "SOFTWARE_TOKEN_MFA_CODE": code,
        },
    )


def complete_authentication(
    client: Any,
    client_id: str,
    project_name: str,
    username: str,
    password: str,
) -> dict[str, Any]:
    response = client.initiate_auth(
        ClientId=client_id,
        AuthFlow="USER_PASSWORD_AUTH",
        AuthParameters={
            "USERNAME": username,
            "PASSWORD": password,
        },
    )

    for _ in range(10):
        authentication_result = response.get("AuthenticationResult")
        if authentication_result:
            return authentication_result

        challenge = response.get("ChallengeName")

        if challenge == "NEW_PASSWORD_REQUIRED":
            response = respond_new_password(
                client,
                client_id,
                username,
                response,
            )
        elif challenge in {"MFA_SETUP", "SOFTWARE_TOKEN_SETUP"}:
            response = respond_mfa_setup(
                client,
                client_id,
                project_name,
                username,
                response,
            )
        elif challenge == "SOFTWARE_TOKEN_MFA":
            response = respond_software_mfa(
                client,
                client_id,
                username,
                response,
            )
        else:
            raise RuntimeError(f"Unsupported Cognito challenge: {challenge!r}")

    raise RuntimeError("Authentication exceeded the maximum challenge count.")


def print_result(label: str, status: int, body: str) -> None:
    print()
    print(f"{label}: HTTP {status}")
    print(body)


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Authenticate through Cognito and test the protected Lab D APIs.",
    )
    parser.add_argument(
        "--username",
        help="Cognito username. You will be prompted when omitted.",
    )
    parser.add_argument(
        "--show-id-token",
        action="store_true",
        help="Print the full ID token. Avoid this unless it is genuinely required.",
    )
    args = parser.parse_args()

    outputs = terraform_outputs()

    region = str(outputs["aws_region"])
    client_id = str(outputs["cognito_user_pool_client_id"])
    project_name = str(outputs["project_name"])
    python_url = str(outputs["python_api_url"])
    node_url = str(outputs["node_api_url"])

    username = args.username or input("Username: ").strip()
    password = getpass.getpass("Password: ")

    if not username or not password:
        raise ValueError("Username and password are required.")

    client = boto3.client("cognito-idp", region_name=region)

    authentication_result = complete_authentication(
        client,
        client_id,
        project_name,
        username,
        password,
    )

    id_token = authentication_result["IdToken"]
    access_token = authentication_result["AccessToken"]
    claims = decode_unverified_jwt_payload(id_token)

    print()
    print("Authentication succeeded.")
    print(f"ID token token_use: {claims.get('token_use', 'unknown')}")
    print(f"ID token username: {claims.get('cognito:username', 'unknown')}")
    print(f"Access token obtained: {'yes' if access_token else 'no'}")
    print("Tokens were not written to disk.")

    if args.show_id_token:
        print()
        print("Full ID token:")
        print(id_token)

    unauth_status, unauth_body = call_api(python_url)
    print_result("Python route without a token", unauth_status, unauth_body)

    python_status, python_body = call_api(python_url, id_token)
    print_result("Python route with an ID token", python_status, python_body)

    node_status, node_body = call_api(node_url, id_token)
    print_result("Node route with an ID token", node_status, node_body)

    expected = {
        "unauthenticated": 401,
        "python_authenticated": 200,
        "node_authenticated": 200,
    }
    actual = {
        "unauthenticated": unauth_status,
        "python_authenticated": python_status,
        "node_authenticated": node_status,
    }

    print()
    print("Expected status codes:", expected)
    print("Actual status codes:  ", actual)

    return 0 if actual == expected else 3


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except ClientError as exc:
        print(
            f"AWS authentication error: {exc.response['Error']['Message']}",
            file=sys.stderr,
        )
        raise SystemExit(1)
    except (RuntimeError, ValueError, json.JSONDecodeError) as exc:
        print(f"Error: {exc}", file=sys.stderr)
        raise SystemExit(1)
