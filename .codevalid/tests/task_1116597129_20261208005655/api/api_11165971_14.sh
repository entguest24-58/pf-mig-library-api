#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"

# Given
cv_step Given "Admin creates a book with 2 copies and two members sign in" $LINENO
cv_http POST /auth/login '{"email":"admin@library.test","password":"admin-pass"}' 200
ADMIN_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token')

UNIQUE=$(date +%s%N)
cv_http POST /books "{\"title\":\"Book 14 $UNIQUE\",\"author\":\"Author $UNIQUE\",\"copies\":2}" 201 -H "Authorization: Bearer $ADMIN_TOKEN"
BOOK_ID=$(echo "$CV_HTTP_BODY" | jq -r '.id')

cv_http POST /auth/login '{"email":"mia@library.test","password":"mia-pass"}' 200
MEMBER_A_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token')
MEMBER_A_ID=2

cv_http POST /auth/login '{"email":"leo@library.test","password":"leo-pass"}' 200
MEMBER_B_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token')
MEMBER_B_ID=3

# When
cv_step When "Member A borrows the book supplying Member B as the borrower" $LINENO
cv_http POST /loans "{\"bookId\": $BOOK_ID, \"userId\": $MEMBER_B_ID, \"borrower\": $MEMBER_B_ID, \"borrowerId\": $MEMBER_B_ID}" -H "Authorization: Bearer $MEMBER_A_TOKEN"
BORROW_RESP="$CV_HTTP_BODY"

# Then
cv_step Then "The loan borrower is Member A (signed-in user), and no loan is recorded under Member B" $LINENO
[ "$CV_HTTP_STATUS" = "201" ] || cv_fail "expected 201 got $CV_HTTP_STATUS" $LINENO
LOAN_ID=$(echo "$BORROW_RESP" | jq -r '.id')
BORROWER=$(echo "$BORROW_RESP" | jq -r '.userId')

[ "$BORROWER" -eq "$MEMBER_A_ID" ] || cv_fail "expected borrower to be signed-in user $MEMBER_A_ID got $BORROWER" $LINENO

cv_http GET /loans 200 -H "Authorization: Bearer $MEMBER_B_TOKEN"
MATCH=$(echo "$CV_HTTP_BODY" | jq --argjson lid "$LOAN_ID" '[.[] | select(.id == $lid)] | length')
[ "$MATCH" -eq 0 ] || cv_fail "loan was recorded under Member B" $LINENO

# Cleanup
cv_step Cleanup "Return the loan and delete test book" $LINENO
cv_http POST "/loans/$LOAN_ID/return" "{}" 200 -H "Authorization: Bearer $MEMBER_A_TOKEN"
cv_http DELETE "/books/$BOOK_ID" 204 -H "Authorization: Bearer $ADMIN_TOKEN"

echo "CODEVALID_TEST_ASSERTION_OK:api_11165971_14"
