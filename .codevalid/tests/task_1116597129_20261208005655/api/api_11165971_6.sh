#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"

# Given
cv_step Given "A member is signed in and chooses a nonexistent book id" $LINENO
cv_http POST /auth/login '{"email":"mia@library.test","password":"mia-pass"}' 200
MEMBER_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token')

NONEXISTENT_BOOK_ID=987654

# When
cv_step When "Member tries to borrow the nonexistent book" $LINENO
cv_http POST /loans "{\"bookId\": $NONEXISTENT_BOOK_ID}" -H "Authorization: Bearer $MEMBER_TOKEN"

# Then
cv_step Then "Request is refused as not found (404) and no loan is created" $LINENO
[ "$CV_HTTP_STATUS" = "404" ] || cv_fail "expected 404 got $CV_HTTP_STATUS" $LINENO

cv_http GET /loans 200 -H "Authorization: Bearer $MEMBER_TOKEN"
MATCH=$(echo "$CV_HTTP_BODY" | jq --argjson bid "$NONEXISTENT_BOOK_ID" '[.[] | select(.bookId == $bid)] | length')
[ "$MATCH" -eq 0 ] || cv_fail "expected no loan for nonexistent book" $LINENO

# Cleanup
cv_step Cleanup "Nothing to clean up" $LINENO
echo "Cleanup completed"

echo "CODEVALID_TEST_ASSERTION_OK:api_11165971_6"
