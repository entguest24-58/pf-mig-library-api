#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"

# Given
cv_step Given "Prepare member credentials" $LINENO
EMAIL="mia@library.test"
PASSWORD="mia-pass"

# When
cv_step When "Sign in with valid email and password" $LINENO
cv_http POST /auth/login "{\"email\":\"$EMAIL\",\"password\":\"$PASSWORD\"}" 200
LOGIN_BODY="$CV_HTTP_BODY"

# Then
cv_step Then "Verify access token is returned and accepted by a protected endpoint" $LINENO
TOKEN=$(printf '%s' "$LOGIN_BODY" | jq -r '.token // empty')
[ -n "$TOKEN" ] || cv_fail "Access token was not returned: $LOGIN_BODY" $LINENO
cv_http GET /auth/me 200 -H "Authorization: Bearer $TOKEN"
USER_ID=$(printf '%s' "$CV_HTTP_BODY" | jq -r '.id // empty')
[ "$USER_ID" = "2" ] || cv_fail "Protected endpoint did not return expected user id: $CV_HTTP_BODY" $LINENO

# Cleanup
cv_step Cleanup "No resources to clean up" $LINENO
:

echo "CODEVALID_TEST_ASSERTION_OK:api_48983876_1"
