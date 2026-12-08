#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"

# Given
cv_step Given "Prepare registered email with wrong password and unregistered email" $LINENO
REGISTERED_EMAIL="mia@library.test"
WRONG_PASSWORD="incorrect_password_$(date +%s%N)"
UNREGISTERED_EMAIL="unknown_user_$(date +%s%N)@library.test"
ANY_PASSWORD="password_123"

# When
cv_step When "Attempt sign-in with wrong password and unregistered email" $LINENO
cv_http POST /auth/login "{\"email\":\"$REGISTERED_EMAIL\",\"password\":\"$WRONG_PASSWORD\"}"
STATUS_WRONG_PW="$CV_HTTP_STATUS"
BODY_WRONG_PW="$CV_HTTP_BODY"

cv_http POST /auth/login "{\"email\":\"$UNREGISTERED_EMAIL\",\"password\":\"$ANY_PASSWORD\"}"
STATUS_UNKNOWN_EMAIL="$CV_HTTP_STATUS"
BODY_UNKNOWN_EMAIL="$CV_HTTP_BODY"

# Then
cv_step Then "Verify both attempts are rejected as 401 with identical response body and no token" $LINENO
[ "$STATUS_WRONG_PW" = "401" ] || cv_fail "Expected 401 for wrong password, got $STATUS_WRONG_PW" $LINENO
[ "$STATUS_UNKNOWN_EMAIL" = "401" ] || cv_fail "Expected 401 for unknown email, got $STATUS_UNKNOWN_EMAIL" $LINENO

if printf '%s' "$BODY_WRONG_PW" | jq -e '.token' >/dev/null 2>&1; then
  cv_fail "Token returned for wrong password: $BODY_WRONG_PW" $LINENO
fi
if printf '%s' "$BODY_UNKNOWN_EMAIL" | jq -e '.token' >/dev/null 2>&1; then
  cv_fail "Token returned for unknown email: $BODY_UNKNOWN_EMAIL" $LINENO
fi

[ "$BODY_WRONG_PW" = "$BODY_UNKNOWN_EMAIL" ] || cv_fail "Responses differ between wrong password ('$BODY_WRONG_PW') and unknown email ('$BODY_UNKNOWN_EMAIL')" $LINENO

# Cleanup
cv_step Cleanup "No resources to clean up" $LINENO
:

echo "CODEVALID_TEST_ASSERTION_OK:api_48983876_5"
