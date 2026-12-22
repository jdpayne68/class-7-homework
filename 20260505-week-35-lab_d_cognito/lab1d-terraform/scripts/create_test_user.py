#!/usr/bin/env python3
"""Create an administrator-managed Cognito test user without saving credentials."""

from __future__ import annotations

import argparse
import getpass
import json
import subprocess
import sys
from pathlib import Path

import boto3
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


def prompt_password() -> str:
    first = getpass.getpass("Temporary password: ")
    second = getpass.getpass("Confirm temporary password: ")

    if first != second:
        raise ValueError("The passwords did not match.")

    if not first:
        raise ValueError("The temporary password cannot be empty.")

    return first


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Create a Cognito test user for the Terraform Lab D deployment.",
    )
    parser.add_argument(
        "--username",
        help="Cognito username. You will be prompted when omitted.",
    )
    parser.add_argument(
        "--email",
        help="Verified email address. You will be prompted when omitted.",
    )
    args = parser.parse_args()

    outputs = terraform_outputs()
    region = str(outputs["aws_region"])
    user_pool_id = str(outputs["cognito_user_pool_id"])

    username = args.username or input("Username: ").strip()
    email = args.email or input("Email address: ").strip()
    temporary_password = prompt_password()

    if not username:
        raise ValueError("Username cannot be empty.")

    if not email or "@" not in email:
        raise ValueError("Enter a valid email address.")

    client = boto3.client("cognito-idp", region_name=region)

    try:
        client.admin_create_user(
            UserPoolId=user_pool_id,
            Username=username,
            TemporaryPassword=temporary_password,
            MessageAction="SUPPRESS",
            UserAttributes=[
                {"Name": "email", "Value": email},
                {"Name": "email_verified", "Value": "true"},
            ],
        )
    except client.exceptions.UsernameExistsException:
        print(
            f"User {username!r} already exists. No password or user attributes were changed.",
            file=sys.stderr,
        )
        return 2
    except ClientError as exc:
        print(
            f"AWS rejected the create-user request: {exc.response['Error']['Message']}",
            file=sys.stderr,
        )
        return 1

    print()
    print(f"Created Cognito test user: {username}")
    print(f"User pool: {user_pool_id}")
    print("The password was not written to disk.")
    print("Next: python scripts/authenticate_and_test.py")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except (RuntimeError, ValueError, json.JSONDecodeError) as exc:
        print(f"Error: {exc}", file=sys.stderr)
        raise SystemExit(1)
