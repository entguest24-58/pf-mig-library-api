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
cv_step Given "A member has 2 open loans for different books and a third book is available" $LINENO
cv_http POST /auth/login '{"email":"admin@library.test","password":"admin-pass"}' 200
ADMIN_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token')

UNIQUE=$(date +%s%N)
cv_http POST /books "{\"title\":\"Book 17A $UNIQUE\",\"author\":\"Author $UNIQUE\",\"copies\":1}" 201 -H "Authorization: Bearer $ADMIN_TOKEN"
BOOK_1_ID=$(echo "$CV_HTTP_BODY" | jq -r '.id')

cv_http POST /books "{\"title\":\"Book 17B $UNIQUE\",\"author\":\"Author $UNIQUE\",\"copies\":1}" 201 -H "Authorization: Bearer $ADMIN_TOKEN"
BOOK_2_ID=$(echo "$CV_HTTP_BODY" | jq -r '.id')

cv_http POST /books "{\"title\":\"Book 17C $UNIQUE\",\"author\":\"Author $UNIQUE\",\"copies\":1}" 201 -H "Authorization: Bearer $ADMIN_TOKEN"
BOOK_3_ID=$(echo "$CV_HTTP_BODY" | jq -r '.id')

cv_http POST /auth/login '{"email":"mia@library.test","password":"mia-pass"}' 200
MEMBER_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token')

cleanup_member_loans "$MEMBER_TOKEN"

cv_http POST /loans "{\"bookId\": $BOOK_1_ID}" 201 -H "Authorization: Bearer $MEMBER_TOKEN"
LOAN_1_ID=$(echo "$CV_HTTP_BODY" | jq -r '.id')

cv_http POST /loans "{\"bookId\": $BOOK_2_ID}" 201 -H "Authorization: Bearer $MEMBER_TOKEN"
LOAN_2_ID=$(echo "$CV_HTTP_BODY" | jq -r '.id')

# When
cv_step When "Member borrows a third, different book while a copy of it is available" $LINENO
cv_http POST /loans "{\"bookId\": $BOOK_3_ID}" -H "Authorization: Bearer $MEMBER_TOKEN"

# Then
cv_step Then "A new loan is created, the member has 3 books on loan, and book availability decreases by one" $LINENO
[ "$CV_HTTP_STATUS" = "201" ] || cv_fail "expected 201 got $CV_HTTP_STATUS" $LINENO

LOAN_3_ID=$(echo "$CV_HTTP_BODY" | jq -r '.id')

cv_http GET /loans 200 -H "Authorization: Bearer $MEMBER_TOKEN"
ACTIVE_COUNT=$(echo "$CV_HTTP_BODY" | jq '[.[] | select(.returnedAt == null)] | length')
[ "$ACTIVE_COUNT" -eq 3 ] || cv_fail "expected 3 active loans got $ACTIVE_COUNT" $LINENO

cv_http GET "/books/$BOOK_3_ID" 200
AVAIL_3=$(echo "$CV_HTTP_BODY" | jq -r '.available')
[ "$AVAIL_3" -eq 0 ] || cv_fail "expected availability 0 got $AVAIL_3" $LINENO

# Cleanup
cv_step Cleanup "Return open loans and delete test books" $LINENO
cleanup_member_loans "$MEMBER_TOKEN"
cv_http DELETE "/books/$BOOK_1_ID" 204 -H "Authorization: Bearer $ADMIN_TOKEN"
cv_http DELETE "/books/$BOOK_2_ID" 204 -H "Authorization: Bearer $ADMIN_TOKEN"
cv_http DELETE "/books/$BOOK_3_ID" 204 -H "Authorization: Bearer $ADMIN_TOKEN"

echo "CODEVALID_TEST_ASSERTION_OK:api_11165971_17"
