#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"

# Given
cv_step Given "Admin creates a book with 1 copy, member borrows it and returns it" $LINENO
cv_http POST /auth/login '{"email":"admin@library.test","password":"admin-pass"}' 200
ADMIN_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token')

UNIQUE=$(date +%s%N)
cv_http POST /books "{\"title\":\"Book 5 $UNIQUE\",\"author\":\"Author $UNIQUE\",\"copies\":1}" 201 -H "Authorization: Bearer $ADMIN_TOKEN"
BOOK_ID=$(echo "$CV_HTTP_BODY" | jq -r '.id')

cv_http POST /auth/login '{"email":"mia@library.test","password":"mia-pass"}' 200
MEMBER_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token')

cv_http POST /loans "{\"bookId\": $BOOK_ID}" 201 -H "Authorization: Bearer $MEMBER_TOKEN"
LOAN1_ID=$(echo "$CV_HTTP_BODY" | jq -r '.id')

cv_http POST "/loans/$LOAN1_ID/return" "{}" 200 -H "Authorization: Bearer $MEMBER_TOKEN"

# When
cv_step When "Member borrows the same book again while a copy is available" $LINENO
cv_http POST /loans "{\"bookId\": $BOOK_ID}" -H "Authorization: Bearer $MEMBER_TOKEN"

# Then
cv_step Then "A new loan is created for the same book" $LINENO
[ "$CV_HTTP_STATUS" = "201" ] || cv_fail "expected 201 got $CV_HTTP_STATUS" $LINENO

LOAN2_ID=$(echo "$CV_HTTP_BODY" | jq -r '.id')
[ "$LOAN2_ID" != "$LOAN1_ID" ] || cv_fail "expected new loan id, got same id $LOAN1_ID" $LINENO
[ "$(echo "$CV_HTTP_BODY" | jq -r '.bookId')" -eq "$BOOK_ID" ] || cv_fail "expected bookId $BOOK_ID" $LINENO
[ "$(echo "$CV_HTTP_BODY" | jq -r '.returnedAt')" = "null" ] || cv_fail "expected returnedAt null" $LINENO

# Cleanup
cv_step Cleanup "Return the second loan and delete test book" $LINENO
cv_http POST "/loans/$LOAN2_ID/return" "{}" 200 -H "Authorization: Bearer $MEMBER_TOKEN"
cv_http DELETE "/books/$BOOK_ID" 204 -H "Authorization: Bearer $ADMIN_TOKEN"

echo "CODEVALID_TEST_ASSERTION_OK:api_11165971_5"
