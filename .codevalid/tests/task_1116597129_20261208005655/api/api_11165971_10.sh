#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"

# Given
cv_step Given "Admin creates a book with 1 copy and member borrows it" $LINENO
cv_http POST /auth/login '{"email":"admin@library.test","password":"admin-pass"}' 200
ADMIN_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token')

UNIQUE=$(date +%s%N)
cv_http POST /books "{\"title\":\"Book 10 $UNIQUE\",\"author\":\"Author $UNIQUE\",\"copies\":1}" 201 -H "Authorization: Bearer $ADMIN_TOKEN"
BOOK_ID=$(echo "$CV_HTTP_BODY" | jq -r '.id')

cv_http POST /auth/login '{"email":"mia@library.test","password":"mia-pass"}' 200
MEMBER_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token')

cv_http POST /loans "{\"bookId\": $BOOK_ID}" 201 -H "Authorization: Bearer $MEMBER_TOKEN"
LOAN_ID=$(echo "$CV_HTTP_BODY" | jq -r '.id')

cv_http GET "/books/$BOOK_ID" 200
[ "$(echo "$CV_HTTP_BODY" | jq -r '.available')" -eq 0 ] || cv_fail "expected 0 available before admin return" $LINENO

# When
cv_step When "Admin returns the member's open loan" $LINENO
cv_http POST "/loans/$LOAN_ID/return" "{}" 200 -H "Authorization: Bearer $ADMIN_TOKEN"
RETURN_RESP="$CV_HTTP_BODY"

# Then
cv_step Then "The loan records a return time and the copy becomes available again in catalogue" $LINENO
RETURNED_AT=$(echo "$RETURN_RESP" | jq -r '.returnedAt')
[ -n "$RETURNED_AT" ] && [ "$RETURNED_AT" != "null" ] || cv_fail "expected returnedAt to be recorded" $LINENO

cv_http GET "/books/$BOOK_ID" 200
AVAIL=$(echo "$CV_HTTP_BODY" | jq -r '.available')
[ "$AVAIL" -eq 1 ] || cv_fail "expected availability 1 got $AVAIL" $LINENO

# Cleanup
cv_step Cleanup "Delete the test book" $LINENO
cv_http DELETE "/books/$BOOK_ID" 204 -H "Authorization: Bearer $ADMIN_TOKEN"

echo "CODEVALID_TEST_ASSERTION_OK:api_11165971_10"
