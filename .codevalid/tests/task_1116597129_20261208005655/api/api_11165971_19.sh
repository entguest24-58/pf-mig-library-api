#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"

cleanup_member_loans() {
  local token="$1"
  cv_http GET /loans 200 -H "Authorization: Bearer $token"
  local open_loans
  open_loans=$(echo "$CV_HTTP_BODY" | jq -r '.[] | select(.returnedAt == null) | .id')
  for lid in $open_loans; do
    cv_http POST "/loans/$lid/return" "{}" 200 -H "Authorization: Bearer $token"
  done
}

# Given
cv_step Given "Admin creates and then deletes a book, and member signs in" $LINENO
cv_http POST /auth/login '{"email":"admin@library.test","password":"admin-pass"}' 200
ADMIN_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token')

UNIQUE=$(date +%s%N)
cv_http POST /books "{\"title\":\"Book 19 $UNIQUE\",\"author\":\"Author $UNIQUE\",\"copies\":1}" 201 -H "Authorization: Bearer $ADMIN_TOKEN"
BOOK_ID=$(echo "$CV_HTTP_BODY" | jq -r '.id')

cv_http DELETE "/books/$BOOK_ID" 204 -H "Authorization: Bearer $ADMIN_TOKEN"

cv_http GET "/books/$BOOK_ID"
[ "$CV_HTTP_STATUS" = "404" ] || cv_fail "expected deleted book to return 404 got $CV_HTTP_STATUS" $LINENO

cv_http POST /auth/login '{"email":"mia@library.test","password":"mia-pass"}' 200
MEMBER_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token')

cleanup_member_loans "$MEMBER_TOKEN"

# When
cv_step When "Member tries to borrow the removed book" $LINENO
cv_http POST /loans "{\"bookId\": $BOOK_ID}" -H "Authorization: Bearer $MEMBER_TOKEN"

# Then
cv_step Then "The request is refused as not found and no loan is created" $LINENO
[ "$CV_HTTP_STATUS" = "404" ] || cv_fail "expected 404 not found got $CV_HTTP_STATUS" $LINENO

cv_http GET /loans 200 -H "Authorization: Bearer $MEMBER_TOKEN"
MATCH_COUNT=$(echo "$CV_HTTP_BODY" | jq --argjson bid "$BOOK_ID" '[.[] | select(.bookId == $bid)] | length')
[ "$MATCH_COUNT" -eq 0 ] || cv_fail "expected no loan for removed book $BOOK_ID" $LINENO

# Cleanup
cv_step Cleanup "No resources to clean up" $LINENO
:

echo "CODEVALID_TEST_ASSERTION_OK:api_11165971_19"
