#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"

# Given
cv_step Given "Admin creates an available book and a member is signed in" $LINENO
cv_http POST /auth/login '{"email":"admin@library.test","password":"admin-pass"}' 200
ADMIN_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token')

UNIQUE=$(date +%s%N)
cv_http POST /books "{\"title\":\"Book 1 $UNIQUE\",\"author\":\"Author $UNIQUE\",\"copies\":2}" 201 -H "Authorization: Bearer $ADMIN_TOKEN"
BOOK_ID=$(echo "$CV_HTTP_BODY" | jq -r '.id')
INIT_AVAIL=$(echo "$CV_HTTP_BODY" | jq -r '.available')

cv_http POST /auth/login '{"email":"mia@library.test","password":"mia-pass"}' 200
MEMBER_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token')
MEMBER_ID=2

# When
cv_step When "Member borrows the book by id" $LINENO
cv_http POST /loans "{\"bookId\": $BOOK_ID}" 201 -H "Authorization: Bearer $MEMBER_TOKEN"
LOAN_RESP="$CV_HTTP_BODY"

# Then
cv_step Then "A loan is created with member as borrower, borrowing time, no return time, and availability drops by one" $LINENO
LOAN_ID=$(echo "$LOAN_RESP" | jq -r '.id')
BORROWER=$(echo "$LOAN_RESP" | jq -r '.userId')
RESP_BOOK_ID=$(echo "$LOAN_RESP" | jq -r '.bookId')
BORROWED_AT=$(echo "$LOAN_RESP" | jq -r '.borrowedAt')
RETURNED_AT=$(echo "$LOAN_RESP" | jq -r '.returnedAt')

[ "$BORROWER" -eq "$MEMBER_ID" ] || cv_fail "expected borrower $MEMBER_ID got $BORROWER" $LINENO
[ "$RESP_BOOK_ID" -eq "$BOOK_ID" ] || cv_fail "expected bookId $BOOK_ID got $RESP_BOOK_ID" $LINENO
[ -n "$BORROWED_AT" ] && [ "$BORROWED_AT" != "null" ] || cv_fail "expected borrowing time recorded" $LINENO
[ "$RETURNED_AT" = "null" ] || cv_fail "expected returnedAt null got $RETURNED_AT" $LINENO

cv_http GET "/books/$BOOK_ID" 200
NEW_AVAIL=$(echo "$CV_HTTP_BODY" | jq -r '.available')
[ "$NEW_AVAIL" -eq "$((INIT_AVAIL - 1))" ] || cv_fail "expected availability $((INIT_AVAIL - 1)) got $NEW_AVAIL" $LINENO

# Cleanup
cv_step Cleanup "Return the loan and delete the test book" $LINENO
cv_http POST "/loans/$LOAN_ID/return" "{}" 200 -H "Authorization: Bearer $MEMBER_TOKEN"
cv_http DELETE "/books/$BOOK_ID" 204 -H "Authorization: Bearer $ADMIN_TOKEN"

echo "CODEVALID_TEST_ASSERTION_OK:api_11165971_1"
