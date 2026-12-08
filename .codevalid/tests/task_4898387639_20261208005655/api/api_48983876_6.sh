#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"

# Given
cv_step Given "Prepare member credentials and compute password hash" $LINENO
EMAIL="mia@library.test"
PASSWORD="mia-pass"
PASSWORD_HASH=$(printf '%s' "$PASSWORD" | sha256sum | awk '{print $1}')

# When
cv_step When "Sign in and read own profile" $LINENO
cv_http POST /auth/login "{\"email\":\"$EMAIL\",\"password\":\"$PASSWORD\"}" 200
LOGIN_BODY="$CV_HTTP_BODY"
TOKEN=$(printf '%s' "$LOGIN_BODY" | jq -r '.token // empty')
[ -n "$TOKEN" ] || cv_fail "Sign-in did not return an access token" $LINENO

cv_http GET /auth/me 200 -H "Authorization: Bearer $TOKEN"
PROFILE_BODY="$CV_HTTP_BODY"

# Then
cv_step Then "Verify neither login nor profile response contains password or password hash" $LINENO
if printf '%s' "$LOGIN_BODY" | jq -e 'has("password") or has("passwordHash") or has("hash")' >/dev/null 2>&1; then
  cv_fail "Login response leaked password or hash property: $LOGIN_BODY" $LINENO
fi
if printf '%s' "$PROFILE_BODY" | jq -e 'has("password") or has("passwordHash") or has("hash")' >/dev/null 2>&1; then
  cv_fail "Profile response leaked password or hash property: $PROFILE_BODY" $LINENO
fi

case "$LOGIN_BODY" in
  *"$PASSWORD"*) cv_fail "Login response contains password plaintext" $LINENO ;;
  *"$PASSWORD_HASH"*) cv_fail "Login response contains password hash" $LINENO ;;
esac

case "$PROFILE_BODY" in
  *"$PASSWORD"*) cv_fail "Profile response contains password plaintext" $LINENO ;;
  *"$PASSWORD_HASH"*) cv_fail "Profile response contains password hash" $LINENO ;;
esac

# Cleanup
cv_step Cleanup "No resources to clean up" $LINENO
:

echo "CODEVALID_TEST_ASSERTION_OK:api_48983876_6"
