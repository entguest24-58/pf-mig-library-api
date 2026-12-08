#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"

# Given
cv_step Given "Sign in Member A and identify Member B" $LINENO
cv_http POST /auth/login '{"email":"mia@library.test","password":"mia-pass"}' 200
MEMBER_A_TOKEN=$(printf '%s' "$CV_HTTP_BODY" | jq -r '.token // empty')
[ -n "$MEMBER_A_TOKEN" ] || cv_fail "Failed to obtain token for Member A" $LINENO

MEMBER_B_ID=3
MEMBER_B_EMAIL="leo@library.test"
MEMBER_B_NAME="Leo Member"

# When
cv_step When "Member A requests profile targeting Member B via query parameters and headers" $LINENO
cv_http GET "/auth/me?userId=${MEMBER_B_ID}&id=${MEMBER_B_ID}&email=${MEMBER_B_EMAIL}" 200 \
  -H "Authorization: Bearer $MEMBER_A_TOKEN" \
  -H "X-User-Id: ${MEMBER_B_ID}"

# Then
cv_step Then "Verify only Member A's details are returned and none of Member B's details" $LINENO
RESP_ID=$(printf '%s' "$CV_HTTP_BODY" | jq -r '.id // empty')
RESP_EMAIL=$(printf '%s' "$CV_HTTP_BODY" | jq -r '.email // empty')
RESP_NAME=$(printf '%s' "$CV_HTTP_BODY" | jq -r '.name // empty')
RESP_ROLE=$(printf '%s' "$CV_HTTP_BODY" | jq -r '.role // empty')

[ "$RESP_ID" = "2" ] || cv_fail "Expected Member A id 2, got $RESP_ID" $LINENO
[ "$RESP_EMAIL" = "mia@library.test" ] || cv_fail "Expected Member A email mia@library.test, got $RESP_EMAIL" $LINENO
[ "$RESP_NAME" = "Mia Member" ] || cv_fail "Expected Member A name Mia Member, got $RESP_NAME" $LINENO
[ "$RESP_ROLE" = "member" ] || cv_fail "Expected Member A role member, got $RESP_ROLE" $LINENO

[ "$RESP_ID" != "$MEMBER_B_ID" ] || cv_fail "Member B's id was exposed: $RESP_ID" $LINENO
[ "$RESP_EMAIL" != "$MEMBER_B_EMAIL" ] || cv_fail "Member B's email was exposed: $RESP_EMAIL" $LINENO
[ "$RESP_NAME" != "$MEMBER_B_NAME" ] || cv_fail "Member B's name was exposed: $RESP_NAME" $LINENO

# Cleanup
cv_step Cleanup "No resources to clean up" $LINENO
:

echo "CODEVALID_TEST_ASSERTION_OK:api_48983876_9"
