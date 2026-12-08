#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"

# Given
cv_step Given "Obtain a valid token and prepare made-up and altered tokens" $LINENO
cv_http POST /auth/login '{"email":"mia@library.test","password":"mia-pass"}' 200
VALID_TOKEN=$(printf '%s' "$CV_HTTP_BODY" | jq -r '.token // empty')
[ -n "$VALID_TOKEN" ] || cv_fail "Failed to obtain valid token" $LINENO

MADE_UP_TOKEN="deadbeef0123456789abcdef0123456789abcdef01234567"
LAST_CHAR="${VALID_TOKEN: -1}"
if [ "$LAST_CHAR" = "0" ]; then
  NEW_CHAR="1"
else
  NEW_CHAR="0"
fi
ALTERED_TOKEN="${VALID_TOKEN%?}${NEW_CHAR}"

# When
cv_step When "Request profile with made-up token and altered token" $LINENO
cv_http GET /auth/me -H "Authorization: Bearer $MADE_UP_TOKEN"
STATUS_MADE_UP="$CV_HTTP_STATUS"
BODY_MADE_UP="$CV_HTTP_BODY"

cv_http GET /auth/me -H "Authorization: Bearer $ALTERED_TOKEN"
STATUS_ALTERED="$CV_HTTP_STATUS"
BODY_ALTERED="$CV_HTTP_BODY"

# Then
cv_step Then "Verify both requests are rejected as 401 unauthorised with no account details" $LINENO
[ "$STATUS_MADE_UP" = "401" ] || cv_fail "Expected 401 for made-up token, got $STATUS_MADE_UP" $LINENO
if printf '%s' "$BODY_MADE_UP" | jq -e '.id // .email // .name // .role' >/dev/null 2>&1; then
  cv_fail "Account details were returned for made-up token: $BODY_MADE_UP" $LINENO
fi

[ "$STATUS_ALTERED" = "401" ] || cv_fail "Expected 401 for altered token, got $STATUS_ALTERED" $LINENO
if printf '%s' "$BODY_ALTERED" | jq -e '.id // .email // .name // .role' >/dev/null 2>&1; then
  cv_fail "Account details were returned for altered token: $BODY_ALTERED" $LINENO
fi

# Cleanup
cv_step Cleanup "No resources to clean up" $LINENO
:

echo "CODEVALID_TEST_ASSERTION_OK:api_48983876_8"
