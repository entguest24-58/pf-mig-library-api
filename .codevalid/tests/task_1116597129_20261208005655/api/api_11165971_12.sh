#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"

# Given
cv_step Given "Admin creates a book with 1 copy, Member A borrows it, and Member B signs in" $LINENO
cv_http POST /auth/login '{"email":"admin@library.test","password":"admin-pass"}' 200
ADMIN_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token')

UNIQUE=$(date +%s%N)
cv_http POST /books "{\"title\":\"Book 12 $UNIQUE\",\"author\":\"Author $UNIQUE\",\"copies\":1}" 201 -H "Authorization: Bearer $ADMIN_TOKEN"
BOOK_ID=$(echo "$CV_HTTP_BODY" | jq -r '.id')

cv_http POST /auth/login '{"email":"mia@library.test","password":"mia-pass"}' 200
MEMBER_A_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token')

cv_http POST /auth/login '{"email":"leo@library.test","password":"leo-pass"}' 200
MEMBER_B_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token')

cv_http POST /loans "{\"bookId\": $BOOK_ID}" 201 -H "Authorization: Bearer $MEMBER_A_TOKEN"
LOAN_A_ID=$(echo "$CV_HTTP_BODY" | jq -r '.id')

cv_http GET "/books/$BOOK_ID" 200
AVAIL_BEFORE=$(echo "$CV_HTTP_BODY" | jq -r '.available')
[ "$AVAIL_BEFORE" -eq 0 ] || cv_fail "expected availability 0 before attempt" $LINENO

# When
cv_step When "Member B tries to return Member A's open loan" $LINENO
cv_http POST "/loans/$LOAN_A_ID/return" "{}" -H "Authorization: Bearer $MEMBER_B_TOKEN"

# Then
cv_step Then "Request is treated as not found (404), loan stays open with no return time, availability stays 0" $LINENO
[ "$CV_HTTP_STATUS" = "404" ] || cv_fail "expected 404 got $CV_HTTP_STATUS" $LINENO

cv_http GET /loans 200 -H "Authorization: Bearer $MEMBER_A_TOKEN"
RETURNED_AT=$(echo "$CV_HTTP_BODY" | jq -r --argjson lid "$LOAN_A_ID" '.[] | select(.id == $lid) | .returnedAt')
[ "$RETURNED_AT" = "null" ] || cv_fail "expected loan to stay open with return time null, got $RETURNED_AT" $LINENO

cv_http GET "/books/$BOOK_ID" 200
AVAIL_AFTER=$(echo "$CV_HTTP_BODY" | jq -r '.available')
[ "$AVAIL_AFTER" -eq 0 ] || cv_fail "expected availability to remain 0 got $AVAIL_AFTER" $LINENO

# Cleanup
cv_step Cleanup "Return Member A loan and delete test book" $LINENO
cv_http POST "/loans/$LOAN_A_ID/return" "{}" 200 -H "Authorization: Bearer $MEMBER_A_TOKEN"
cv_http DELETE "/books/$BOOK_ID" 204 -H "Authorization: Bearer $ADMIN_TOKEN"

echo "CODEVALID_TEST_ASSERTION_OK:api_11165971_12"
