import json
from datetime import datetime, timezone
from typing import Any


def lambda_handler(event: dict[str, Any], context: Any) -> dict[str, Any]:
    """Return a Cognito-authenticated greeting without logging credentials."""
    request_context = event.get("requestContext") or {}
    authorizer = request_context.get("authorizer") or {}
    claims = authorizer.get("claims") or {}
    query_parameters = event.get("queryStringParameters") or {}

    name = query_parameters.get("name", "Unknown")
    username = (
        claims.get("cognito:username")
        or claims.get("username")
        or claims.get("email")
        or "unknown-user"
    )

    safe_log = {
        "request_id": getattr(context, "aws_request_id", None),
        "path": event.get("path"),
        "http_method": event.get("httpMethod"),
        "authenticated_user": username,
    }
    print(json.dumps(safe_log))

    response = {
        "message": f"Hello {name} from Python!",
        "authenticated_user": username,
        "timestamp": datetime.now(timezone.utc).isoformat(),
    }

    return {
        "statusCode": 200,
        "headers": {
            "Content-Type": "application/json",
            "Cache-Control": "no-store",
        },
        "body": json.dumps(response),
    }
