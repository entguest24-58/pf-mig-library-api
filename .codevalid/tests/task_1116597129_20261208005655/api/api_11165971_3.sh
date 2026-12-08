#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"

# Given
cv_step Given "Admin creates a book with exactly one copy available and two members sign in" $LINENO
cv_http POST /auth/login '{"email":"admin@library.test","password":"admin-pass"}' 200
ADMIN_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token')

UNIQUE=$(date +%s%N)
cv_http POST /books "{\"title\":\"Book 3 $UNIQUE\",\"author\":\"Author $UNIQUE\",\"copies\":1}" 201 -H "Authorization: Bearer $ADMIN_TOKEN"
BOOK_ID=$(echo "$CV_HTTP_BODY" | jq -r '.id')

cv_http GET "/books/$BOOK_ID" 200
[ "$(echo "$CV_HTTP_BODY" | jq -r '.available')" -eq 1 ] || cv_fail "expected 1 available" $LINENO

cv_http POST /auth/login '{"email":"mia@library.test","password":"mia-pass"}' 200
MEMBER_A_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token')

cv_http POST /auth/login '{"email":"leo@library.test","password":"leo-pass"}' 200
MEMBER_B_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token')

# When
cv_step When "Member A borrows the last copy, then Member B tries to borrow the same book" $LINENO
cv_http POST /loans "{\"bookId\": $BOOK_ID}" -H "Authorization: Bearer $MEMBER_A_TOKEN"
STATUS_A=$CV_HTTP_STATUS
BODY_A=$CV_HTTP_BODY

cv_http POST /loans "{\"bookId\": $BOOK_ID}" -H "Authorization: Bearer $MEMBER_B_TOKEN"
STATUS_B=$CV_HTTP_STATUS

# Then
cv_step Then "Member A borrow succeeds, Member B borrow is refused as conflict, and availability stays at zero" $LINENO
[ "$STATUS_A" = "201" ] || cv_fail "expected 201 for Member A got $STATUS_A" $LINENO
LOAN_A_ID=$(echo "$BODY_A" | jq -r '.id')

[ "$STATUS_B" = "409" ] || cv_fail "expected 409 conflict for Member B got $STATUS_B" $LINENO

cv_http GET "/books/$BOOK_ID" 200
AVAIL=$(echo "$CV_HTTP_BODY" | jq -r '.available')
[ "$AVAIL" -eq 0 ] || cv_fail "expected availability 0 got $AVAIL" $LINENO

# Cleanup
cv_step Cleanup "Return Member A loan and delete the test book" $LINENO
cv_http POST "/loans/$LOAN_A_ID/return" "{}" 200 -H "Authorization: Bearer $MEMBER_A_TOKEN"
cv_http DELETE "/books/$BOOK_ID" 204 -H "Authorization: Bearer $ADMIN_TOKEN"

echo "CODEVALID_TEST_ASSERTION_OK:api_11165971_3"
