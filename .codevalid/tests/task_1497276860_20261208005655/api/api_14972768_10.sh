#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
ADMIN_EMAIL="admin@library.test"
ADMIN_PASSWORD="admin-pass"
MEMBER1_EMAIL="mia@library.test"
MEMBER1_PASSWORD="mia-pass"
MEMBER2_EMAIL="leo@library.test"
MEMBER2_PASSWORD="leo-pass"

SUFFIX="$(date +%s%N 2>/dev/null || echo $$)_$RANDOM"
BOOK_TITLE="ZeroAvail Book $SUFFIX"
BOOK_AUTHOR="ZeroAvail Author $SUFFIX"
BOOK_COPIES=2
BOOK_ID=""
LOAN1_ID=""
LOAN2_ID=""
ADMIN_TOKEN=""
MEMBER1_TOKEN=""
MEMBER2_TOKEN=""

# Given
cv_step Given "book created with 2 copies and both borrowed" $LINENO
cv_prereq "admin logs in" $LINENO
cv_http POST /auth/login "{\"email\":\"$ADMIN_EMAIL\",\"password\":\"$ADMIN_PASSWORD\"}" 200
ADMIN_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token // empty')
[ -n "$ADMIN_TOKEN" ] || cv_fail "failed to obtain admin token" $LINENO

cv_prereq "admin creates book with 2 copies" $LINENO
cv_http POST /books "{\"title\":\"$BOOK_TITLE\",\"author\":\"$BOOK_AUTHOR\",\"copies\":$BOOK_COPIES}" 201 -H "Authorization: Bearer $ADMIN_TOKEN"
BOOK_ID=$(echo "$CV_HTTP_BODY" | jq -r '.id // empty')
[ -n "$BOOK_ID" ] || cv_fail "failed to create book" $LINENO

cv_prereq "member1 logs in" $LINENO
cv_http POST /auth/login "{\"email\":\"$MEMBER1_EMAIL\",\"password\":\"$MEMBER1_PASSWORD\"}" 200
MEMBER1_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token // empty')
[ -n "$MEMBER1_TOKEN" ] || cv_fail "failed to obtain member1 token" $LINENO

cv_prereq "member1 borrows first copy" $LINENO
cv_http POST /loans "{\"bookId\":$BOOK_ID}" 201 -H "Authorization: Bearer $MEMBER1_TOKEN"
LOAN1_ID=$(echo "$CV_HTTP_BODY" | jq -r '.id // empty')
[ -n "$LOAN1_ID" ] || cv_fail "failed to borrow first copy" $LINENO

cv_prereq "member2 logs in" $LINENO
cv_http POST /auth/login "{\"email\":\"$MEMBER2_EMAIL\",\"password\":\"$MEMBER2_PASSWORD\"}" 200
MEMBER2_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token // empty')
[ -n "$MEMBER2_TOKEN" ] || cv_fail "failed to obtain member2 token" $LINENO

cv_prereq "member2 borrows second copy" $LINENO
cv_http POST /loans "{\"bookId\":$BOOK_ID}" 201 -H "Authorization: Bearer $MEMBER2_TOKEN"
LOAN2_ID=$(echo "$CV_HTTP_BODY" | jq -r '.id // empty')
[ -n "$LOAN2_ID" ] || cv_fail "failed to borrow second copy" $LINENO

# When
cv_step When "user reads book when all copies are on loan" $LINENO
cv_http GET "/books/$BOOK_ID"

# Then
cv_step Then "available copies is 0 and total copies unchanged" $LINENO
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected HTTP 200 got $CV_HTTP_STATUS" $LINENO

copies=$(echo "$CV_HTTP_BODY" | jq -r '.copies // empty')
available=$(echo "$CV_HTTP_BODY" | jq -r '.available // empty')

[ "$copies" = "2" ] || cv_fail "expected copies 2 got $copies" $LINENO
[ "$available" = "0" ] || cv_fail "expected available 0 got $available" $LINENO

cv_prereq "verify available count also 0 in catalogue list" $LINENO
cv_http GET /books
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected HTTP 200 for catalogue list got $CV_HTTP_STATUS" $LINENO
list_avail=$(echo "$CV_HTTP_BODY" | jq -r --argjson id "$BOOK_ID" '.[] | select(.id == $id) | .available')
[ "$list_avail" = "0" ] || cv_fail "expected list available 0 got $list_avail" $LINENO

# Cleanup
cv_step Cleanup "return loans and delete book" $LINENO
if [ -n "$ADMIN_TOKEN" ]; then
  if [ -n "$LOAN1_ID" ]; then
    cv_http POST "/loans/$LOAN1_ID/return" "" -H "Authorization: Bearer $ADMIN_TOKEN"
  fi
  if [ -n "$LOAN2_ID" ]; then
    cv_http POST "/loans/$LOAN2_ID/return" "" -H "Authorization: Bearer $ADMIN_TOKEN"
  fi
  if [ -n "$BOOK_ID" ]; then
    cv_http DELETE "/books/$BOOK_ID" "" -H "Authorization: Bearer $ADMIN_TOKEN"
  fi
fi

echo "CODEVALID_TEST_ASSERTION_OK:api_14972768_10"
