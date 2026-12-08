#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"

# Given
cv_step Given "Admin creates a book, member borrows it, creating an open loan" $LINENO
cv_http POST /auth/login '{"email":"admin@library.test","password":"admin-pass"}' 200
ADMIN_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token')

UNIQUE=$(date +%s%N)
cv_http POST /books "{\"title\":\"Book 13 $UNIQUE\",\"author\":\"Author $UNIQUE\",\"copies\":1}" 201 -H "Authorization: Bearer $ADMIN_TOKEN"
BOOK_ID=$(echo "$CV_HTTP_BODY" | jq -r '.id')

cv_http POST /auth/login '{"email":"mia@library.test","password":"mia-pass"}' 200
MEMBER_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token')

cv_http POST /loans "{\"bookId\": $BOOK_ID}" 201 -H "Authorization: Bearer $MEMBER_TOKEN"
LOAN_ID=$(echo "$CV_HTTP_BODY" | jq -r '.id')

# When
cv_step When "An unauthenticated client tries to borrow, view loans, and return a loan" $LINENO
cv_http POST /loans "{\"bookId\": $BOOK_ID}"
STATUS_BORROW=$CV_HTTP_STATUS

cv_http GET /loans
STATUS_VIEW=$CV_HTTP_STATUS
BODY_VIEW=$CV_HTTP_BODY

cv_http POST "/loans/$LOAN_ID/return" "{}"
STATUS_RETURN=$CV_HTTP_STATUS

# Then
cv_step Then "Each request is refused as unauthorised (401), no loan created or changed, no loan data returned" $LINENO
[ "$STATUS_BORROW" = "401" ] || cv_fail "expected 401 for borrow got $STATUS_BORROW" $LINENO
[ "$STATUS_VIEW" = "401" ] || cv_fail "expected 401 for view got $STATUS_VIEW" $LINENO
[ "$STATUS_RETURN" = "401" ] || cv_fail "expected 401 for return got $STATUS_RETURN" $LINENO

if echo "$BODY_VIEW" | grep -q "$BOOK_ID"; then
  cv_fail "loan data exposed in unauthenticated view response" $LINENO
fi

cv_http GET /loans 200 -H "Authorization: Bearer $MEMBER_TOKEN"
STORED_RET=$(echo "$CV_HTTP_BODY" | jq -r --argjson lid "$LOAN_ID" '.[] | select(.id == $lid) | .returnedAt')
[ "$STORED_RET" = "null" ] || cv_fail "loan return status was modified" $LINENO

# Cleanup
cv_step Cleanup "Return the loan and delete test book" $LINENO
cv_http POST "/loans/$LOAN_ID/return" "{}" 200 -H "Authorization: Bearer $MEMBER_TOKEN"
cv_http DELETE "/books/$BOOK_ID" 204 -H "Authorization: Bearer $ADMIN_TOKEN"

echo "CODEVALID_TEST_ASSERTION_OK:api_11165971_13"
