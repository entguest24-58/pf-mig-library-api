#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"

# Given
cv_step Given "Prepare unauthenticated request" $LINENO
:

# When
cv_step When "Request profile without an authorization header" $LINENO
cv_http GET /auth/me

# Then
cv_step Then "Verify request is rejected as 401 unauthorised with no account details" $LINENO
[ "$CV_HTTP_STATUS" = "401" ] || cv_fail "Expected HTTP 401 unauthorised, got $CV_HTTP_STATUS" $LINENO
if printf '%s' "$CV_HTTP_BODY" | jq -e '.id // .email // .name // .role' >/dev/null 2>&1; then
  cv_fail "Account details were returned without an access token: $CV_HTTP_BODY" $LINENO
fi

# Cleanup
cv_step Cleanup "No resources to clean up" $LINENO
:

echo "CODEVALID_TEST_ASSERTION_OK:api_48983876_7"
