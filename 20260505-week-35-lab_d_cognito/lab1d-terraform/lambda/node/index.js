"use strict";

exports.handler = async (event, context) => {
  const requestContext = event.requestContext || {};
  const authorizer = requestContext.authorizer || {};
  const claims = authorizer.claims || {};
  const queryParameters = event.queryStringParameters || {};

  const name = queryParameters.name || "Unknown";
  const username =
    claims["cognito:username"] ||
    claims.username ||
    claims.email ||
    "unknown-user";

  console.log(
    JSON.stringify({
      requestId: context.awsRequestId,
      path: event.path,
      httpMethod: event.httpMethod,
      authenticatedUser: username,
    }),
  );

  return {
    statusCode: 200,
    headers: {
      "Content-Type": "application/json",
      "Cache-Control": "no-store",
    },
    body: JSON.stringify({
      message: `HELLO ${name.toUpperCase()} FROM NODE!`,
      authenticated_user: username,
      timestamp: new Date().toISOString(),
    }),
  };
};
