#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"

# Given
cv_step Given "Admin creates a book with 1 copy and member A borrows it, exhausting copies" $LINENO
cv_http POST /auth/login '{"email":"admin@library.test","password":"admin-pass"}' 200
ADMIN_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token')

UNIQUE=$(date +%s%N)
cv_http POST /books "{\"title\":\"Book 2 $UNIQUE\",\"author\":\"Author $UNIQUE\",\"copies\":1}" 201 -H "Authorization: Bearer $ADMIN_TOKEN"
BOOK_ID=$(echo "$CV_HTTP_BODY" | jq -r '.id')

cv_http POST /auth/login '{"email":"mia@library.test","password":"mia-pass"}' 200
MEMBER_A_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token')

cv_http POST /loans "{\"bookId\": $BOOK_ID}" 201 -H "Authorization: Bearer $MEMBER_A_TOKEN"
LOAN_A_ID=$(echo "$CV_HTTP_BODY" | jq -r '.id')

cv_http GET "/books/$BOOK_ID" 200
AVAIL_BEFORE=$(echo "$CV_HTTP_BODY" | jq -r '.available')
[ "$AVAIL_BEFORE" -eq 0 ] || cv_fail "expected availability 0 before attempt got $AVAIL_BEFORE" $LINENO

cv_http POST /auth/login '{"email":"leo@library.test","password":"leo-pass"}' 200
MEMBER_B_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token')

# When
cv_step When "Member B tries to borrow the book with no available copies" $LINENO
cv_http POST /loans "{\"bookId\": $BOOK_ID}" -H "Authorization: Bearer $MEMBER_B_TOKEN"

# Then
cv_step Then "The borrow request is refused as conflict, no loan created, availability stays zero" $LINENO
[ "$CV_HTTP_STATUS" = "409" ] || cv_fail "expected 409 conflict got $CV_HTTP_STATUS" $LINENO

cv_http GET /loans 200 -H "Authorization: Bearer $MEMBER_B_TOKEN"
MATCH=$(echo "$CV_HTTP_BODY" | jq --argjson bid "$BOOK_ID" '[.[] | select(.bookId == $bid)] | length')
[ "$MATCH" -eq 0 ] || cv_fail "expected no loan for book $BOOK_ID under Member B" $LINENO

cv_http GET "/books/$BOOK_ID" 200
AVAIL_AFTER=$(echo "$CV_HTTP_BODY" | jq -r '.available')
[ "$AVAIL_AFTER" -eq 0 ] || cv_fail "expected availability to remain 0 got $AVAIL_AFTER" $LINENO

# Cleanup
cv_step Cleanup "Return loan A and delete test book" $LINENO
cv_http POST "/loans/$LOAN_A_ID/return" "{}" 200 -H "Authorization: Bearer $MEMBER_A_TOKEN"
cv_http DELETE "/books/$BOOK_ID" 204 -H "Authorization: Bearer $ADMIN_TOKEN"

echo "CODEVALID_TEST_ASSERTION_OK:api_11165971_2"
