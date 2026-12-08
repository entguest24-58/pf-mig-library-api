#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
ADMIN_EMAIL="admin@library.test"
ADMIN_PASSWORD="admin-pass"
MEMBER_EMAIL="mia@library.test"
MEMBER_PASSWORD="mia-pass"

SUFFIX="$(date +%s%N 2>/dev/null || echo $$)_$RANDOM"
BOOK_TITLE="LiveAvail Book $SUFFIX"
BOOK_AUTHOR="LiveAvail Author $SUFFIX"
BOOK_COPIES=2
BOOK_ID=""
LOAN_ID=""
ADMIN_TOKEN=""
MEMBER_TOKEN=""

# Given
cv_step Given "book created with 2 copies and member signs in" $LINENO
cv_prereq "admin logs in" $LINENO
cv_http POST /auth/login "{\"email\":\"$ADMIN_EMAIL\",\"password\":\"$ADMIN_PASSWORD\"}" 200
ADMIN_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token // empty')
[ -n "$ADMIN_TOKEN" ] || cv_fail "failed to obtain admin token" $LINENO

cv_prereq "admin creates book with 2 copies" $LINENO
cv_http POST /books "{\"title\":\"$BOOK_TITLE\",\"author\":\"$BOOK_AUTHOR\",\"copies\":$BOOK_COPIES}" 201 -H "Authorization: Bearer $ADMIN_TOKEN"
BOOK_ID=$(echo "$CV_HTTP_BODY" | jq -r '.id // empty')
[ -n "$BOOK_ID" ] || cv_fail "failed to create book" $LINENO

cv_prereq "member logs in" $LINENO
cv_http POST /auth/login "{\"email\":\"$MEMBER_EMAIL\",\"password\":\"$MEMBER_PASSWORD\"}" 200
MEMBER_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token // empty')
[ -n "$MEMBER_TOKEN" ] || cv_fail "failed to obtain member token" $LINENO

cv_prereq "first read of book before loan" $LINENO
cv_http GET "/books/$BOOK_ID"
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected HTTP 200 on initial read got $CV_HTTP_STATUS" $LINENO
init_avail=$(echo "$CV_HTTP_BODY" | jq -r '.available // empty')
[ "$init_avail" = "2" ] || cv_fail "expected initial available 2 got $init_avail" $LINENO

# When
cv_step When "member borrows a copy of the book" $LINENO
cv_http POST /loans "{\"bookId\":$BOOK_ID}" 201 -H "Authorization: Bearer $MEMBER_TOKEN"
LOAN_ID=$(echo "$CV_HTTP_BODY" | jq -r '.id // empty')
[ -n "$LOAN_ID" ] || cv_fail "failed to borrow book" $LINENO

# Then
cv_step Then "read shows one fewer available, and after return count goes back up" $LINENO
cv_prereq "read book after borrowing" $LINENO
cv_http GET "/books/$BOOK_ID"
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected HTTP 200 after borrow got $CV_HTTP_STATUS" $LINENO
after_borrow_avail=$(echo "$CV_HTTP_BODY" | jq -r '.available // empty')
[ "$after_borrow_avail" = "1" ] || cv_fail "expected available 1 after loan got $after_borrow_avail" $LINENO

cv_prereq "return the borrowed copy" $LINENO
cv_http POST "/loans/$LOAN_ID/return" "" 200 -H "Authorization: Bearer $MEMBER_TOKEN"

cv_prereq "read book after return" $LINENO
cv_http GET "/books/$BOOK_ID"
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected HTTP 200 after return got $CV_HTTP_STATUS" $LINENO
after_return_avail=$(echo "$CV_HTTP_BODY" | jq -r '.available // empty')
[ "$after_return_avail" = "2" ] || cv_fail "expected available 2 after return got $after_return_avail" $LINENO

# Cleanup
cv_step Cleanup "remove test book" $LINENO
if [ -n "$BOOK_ID" ] && [ -n "$ADMIN_TOKEN" ]; then
  cv_http DELETE "/books/$BOOK_ID" "" -H "Authorization: Bearer $ADMIN_TOKEN"
fi

echo "CODEVALID_TEST_ASSERTION_OK:api_14972768_11"
