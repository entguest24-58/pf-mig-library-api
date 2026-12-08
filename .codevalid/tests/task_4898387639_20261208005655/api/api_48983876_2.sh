#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"

# Given
cv_step Given "Prepare mixed-case email for registered member" $LINENO
EMAIL="Mia@LIBRARY.TEST"
PASSWORD="mia-pass"

# When
cv_step When "Sign in with mixed-case email address" $LINENO
cv_http POST /auth/login "{\"email\":\"$EMAIL\",\"password\":\"$PASSWORD\"}" 200
LOGIN_BODY="$CV_HTTP_BODY"

# Then
cv_step Then "Verify sign-in succeeds and returns access token" $LINENO
TOKEN=$(printf '%s' "$LOGIN_BODY" | jq -r '.token // empty')
[ -n "$TOKEN" ] || cv_fail "Access token was not returned: $LOGIN_BODY" $LINENO
cv_http GET /auth/me 200 -H "Authorization: Bearer $TOKEN"
RETURNED_EMAIL=$(printf '%s' "$CV_HTTP_BODY" | jq -r '.email // empty')
[ "$RETURNED_EMAIL" = "mia@library.test" ] || cv_fail "Expected email mia@library.test, got $RETURNED_EMAIL" $LINENO

# Cleanup
cv_step Cleanup "No resources to clean up" $LINENO
:

echo "CODEVALID_TEST_ASSERTION_OK:api_48983876_2"
