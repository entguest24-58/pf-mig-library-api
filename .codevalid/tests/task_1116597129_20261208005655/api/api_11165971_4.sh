#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"

# Given
cv_step Given "Admin creates a book with 2 copies and a member borrows one copy" $LINENO
cv_http POST /auth/login '{"email":"admin@library.test","password":"admin-pass"}' 200
ADMIN_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token')

UNIQUE=$(date +%s%N)
cv_http POST /books "{\"title\":\"Book 4 $UNIQUE\",\"author\":\"Author $UNIQUE\",\"copies\":2}" 201 -H "Authorization: Bearer $ADMIN_TOKEN"
BOOK_ID=$(echo "$CV_HTTP_BODY" | jq -r '.id')

cv_http POST /auth/login '{"email":"mia@library.test","password":"mia-pass"}' 200
MEMBER_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token')

cv_http POST /loans "{\"bookId\": $BOOK_ID}" 201 -H "Authorization: Bearer $MEMBER_TOKEN"
LOAN1_ID=$(echo "$CV_HTTP_BODY" | jq -r '.id')

cv_http GET "/books/$BOOK_ID" 200
AVAIL_BEFORE=$(echo "$CV_HTTP_BODY" | jq -r '.available')
[ "$AVAIL_BEFORE" -eq 1 ] || cv_fail "expected availability 1 got $AVAIL_BEFORE" $LINENO

# When
cv_step When "Member tries to borrow the same book a second time while copies are still available" $LINENO
cv_http POST /loans "{\"bookId\": $BOOK_ID}" -H "Authorization: Bearer $MEMBER_TOKEN"

# Then
cv_step Then "Request is refused, no second loan is created, and availability does not change" $LINENO
[ "$CV_HTTP_STATUS" = "409" ] || cv_fail "expected refusal 409 got $CV_HTTP_STATUS" $LINENO

cv_http GET /loans 200 -H "Authorization: Bearer $MEMBER_TOKEN"
ACTIVE_LOANS=$(echo "$CV_HTTP_BODY" | jq --argjson bid "$BOOK_ID" '[.[] | select(.bookId == $bid and .returnedAt == null)] | length')
[ "$ACTIVE_LOANS" -eq 1 ] || cv_fail "expected 1 active loan got $ACTIVE_LOANS" $LINENO

cv_http GET "/books/$BOOK_ID" 200
AVAIL_AFTER=$(echo "$CV_HTTP_BODY" | jq -r '.available')
[ "$AVAIL_AFTER" -eq 1 ] || cv_fail "expected availability to remain 1 got $AVAIL_AFTER" $LINENO

# Cleanup
cv_step Cleanup "Return the open loan and delete test book" $LINENO
cv_http POST "/loans/$LOAN1_ID/return" "{}" 200 -H "Authorization: Bearer $MEMBER_TOKEN"
cv_http DELETE "/books/$BOOK_ID" 204 -H "Authorization: Bearer $ADMIN_TOKEN"

echo "CODEVALID_TEST_ASSERTION_OK:api_11165971_4"
