#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"

# Given
cv_step Given "Prepare sign-in payloads omitting required fields" $LINENO
PAYLOAD_NO_EMAIL='{"password":"mia-pass"}'
PAYLOAD_NO_PASSWORD='{"email":"mia@library.test"}'

# When
cv_step When "Send sign-in requests omitting email and password" $LINENO
cv_http POST /auth/login "$PAYLOAD_NO_EMAIL"
STATUS_NO_EMAIL="$CV_HTTP_STATUS"
BODY_NO_EMAIL="$CV_HTTP_BODY"

cv_http POST /auth/login "$PAYLOAD_NO_PASSWORD"
STATUS_NO_PASSWORD="$CV_HTTP_STATUS"
BODY_NO_PASSWORD="$CV_HTTP_BODY"

# Then
cv_step Then "Verify each request is rejected as 400 bad request without a token" $LINENO
[ "$STATUS_NO_EMAIL" = "400" ] || cv_fail "Expected HTTP 400 when email is omitted, got $STATUS_NO_EMAIL" $LINENO
if printf '%s' "$BODY_NO_EMAIL" | jq -e '.token' >/dev/null 2>&1; then
  cv_fail "Token was returned when email was omitted: $BODY_NO_EMAIL" $LINENO
fi

[ "$STATUS_NO_PASSWORD" = "400" ] || cv_fail "Expected HTTP 400 when password is omitted, got $STATUS_NO_PASSWORD" $LINENO
if printf '%s' "$BODY_NO_PASSWORD" | jq -e '.token' >/dev/null 2>&1; then
  cv_fail "Token was returned when password was omitted: $BODY_NO_PASSWORD" $LINENO
fi

# Cleanup
cv_step Cleanup "No resources to clean up" $LINENO
:

echo "CODEVALID_TEST_ASSERTION_OK:api_48983876_3"
