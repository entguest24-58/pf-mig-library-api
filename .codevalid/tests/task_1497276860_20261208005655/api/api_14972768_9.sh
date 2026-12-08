#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
ADMIN_EMAIL="admin@library.test"
ADMIN_PASSWORD="admin-pass"
MEMBER_EMAIL="mia@library.test"
MEMBER_PASSWORD="mia-pass"

SUFFIX="$(date +%s%N 2>/dev/null || echo $$)_$RANDOM"
BOOK_TITLE="PartialLoan Book $SUFFIX"
BOOK_AUTHOR="PartialLoan Author $SUFFIX"
BOOK_COPIES=3
BOOK_ID=""
LOAN_ID=""
ADMIN_TOKEN=""
MEMBER_TOKEN=""

# Given
cv_step Given "book created with 3 copies and 1 copy borrowed" $LINENO
cv_prereq "admin logs in" $LINENO
cv_http POST /auth/login "{\"email\":\"$ADMIN_EMAIL\",\"password\":\"$ADMIN_PASSWORD\"}" 200
ADMIN_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token // empty')
[ -n "$ADMIN_TOKEN" ] || cv_fail "failed to obtain admin token" $LINENO

cv_prereq "admin creates book with 3 copies" $LINENO
cv_http POST /books "{\"title\":\"$BOOK_TITLE\",\"author\":\"$BOOK_AUTHOR\",\"copies\":$BOOK_COPIES}" 201 -H "Authorization: Bearer $ADMIN_TOKEN"
BOOK_ID=$(echo "$CV_HTTP_BODY" | jq -r '.id // empty')
[ -n "$BOOK_ID" ] || cv_fail "failed to create book" $LINENO

cv_prereq "member logs in" $LINENO
cv_http POST /auth/login "{\"email\":\"$MEMBER_EMAIL\",\"password\":\"$MEMBER_PASSWORD\"}" 200
MEMBER_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token // empty')
[ -n "$MEMBER_TOKEN" ] || cv_fail "failed to obtain member token" $LINENO

cv_prereq "member borrows 1 copy" $LINENO
cv_http POST /loans "{\"bookId\":$BOOK_ID}" 201 -H "Authorization: Bearer $MEMBER_TOKEN"
LOAN_ID=$(echo "$CV_HTTP_BODY" | jq -r '.id // empty')
[ -n "$LOAN_ID" ] || cv_fail "failed to borrow copy" $LINENO

# When
cv_step When "user reads book with copies on loan" $LINENO
cv_http GET "/books/$BOOK_ID"

# Then
cv_step Then "available copies equals total copies minus copies on loan" $LINENO
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected HTTP 200 got $CV_HTTP_STATUS" $LINENO

copies=$(echo "$CV_HTTP_BODY" | jq -r '.copies // empty')
available=$(echo "$CV_HTTP_BODY" | jq -r '.available // empty')

[ "$copies" = "3" ] || cv_fail "expected copies 3 got $copies" $LINENO
[ "$available" = "2" ] || cv_fail "expected available 2 (3 copies - 1 on loan) got $available" $LINENO

cv_prereq "verify available count also in catalogue list" $LINENO
cv_http GET /books
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected HTTP 200 for catalogue list got $CV_HTTP_STATUS" $LINENO
list_avail=$(echo "$CV_HTTP_BODY" | jq -r --argjson id "$BOOK_ID" '.[] | select(.id == $id) | .available')
[ "$list_avail" = "2" ] || cv_fail "expected list available 2 got $list_avail" $LINENO

# Cleanup
cv_step Cleanup "return loan and delete book" $LINENO
if [ -n "$LOAN_ID" ] && [ -n "$ADMIN_TOKEN" ]; then
  cv_http POST "/loans/$LOAN_ID/return" "" -H "Authorization: Bearer $ADMIN_TOKEN"
fi
if [ -n "$BOOK_ID" ] && [ -n "$ADMIN_TOKEN" ]; then
  cv_http DELETE "/books/$BOOK_ID" "" -H "Authorization: Bearer $ADMIN_TOKEN"
fi

echo "CODEVALID_TEST_ASSERTION_OK:api_14972768_9"
