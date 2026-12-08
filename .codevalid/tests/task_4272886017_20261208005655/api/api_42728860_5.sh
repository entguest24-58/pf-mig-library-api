#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"

SUFFIX="$(date +%s%N)_$RANDOM"
TITLE="Loaned Book $SUFFIX"
AUTHOR="Author $SUFFIX"
COPIES=2
BOOK_ID=""
LOAN_ID=""

# Given
cv_step Given "admin creates a book and a member borrows a copy" $LINENO
cv_prereq "login as admin" $LINENO
cv_http POST /auth/login '{"email":"admin@library.test","password":"admin-pass"}' 200
ADMIN_TOKEN="$(echo "$CV_HTTP_BODY" | jq -r '.token // empty')"
[ -n "$ADMIN_TOKEN" ] || cv_fail "failed to obtain admin token" $LINENO

cv_prereq "login as member" $LINENO
cv_http POST /auth/login '{"email":"mia@library.test","password":"mia-pass"}' 200
MEMBER_TOKEN="$(echo "$CV_HTTP_BODY" | jq -r '.token // empty')"
[ -n "$MEMBER_TOKEN" ] || cv_fail "failed to obtain member token" $LINENO

cv_prereq "admin creates book with 2 copies" $LINENO
ADD_PAYLOAD="$(jq -n --arg t "$TITLE" --arg a "$AUTHOR" --argjson c "$COPIES" '{title: $t, author: $a, copies: $c}')"
cv_http POST /books "$ADD_PAYLOAD" 201 -H "Authorization: Bearer $ADMIN_TOKEN"
BOOK_ID="$(echo "$CV_HTTP_BODY" | jq -r '.id // empty')"
[ -n "$BOOK_ID" ] || cv_fail "failed to create book in Given" $LINENO

cv_prereq "member borrows a copy of the book" $LINENO
BORROW_PAYLOAD="$(jq -n --argjson b "$BOOK_ID" '{bookId: $b}')"
cv_http POST /loans "$BORROW_PAYLOAD" 201 -H "Authorization: Bearer $MEMBER_TOKEN"
LOAN_ID="$(echo "$CV_HTTP_BODY" | jq -r '.id // empty')"
[ -n "$LOAN_ID" ] || cv_fail "failed to borrow book in Given" $LINENO

# When
cv_step When "admin tries to remove the book with copies on loan" $LINENO
cv_http DELETE "/books/$BOOK_ID" -H "Authorization: Bearer $ADMIN_TOKEN"
DEL_STATUS="$CV_HTTP_STATUS"
DEL_BODY="$CV_HTTP_BODY"

# Then
cv_step Then "removal is refused as a conflict and the book stays in catalogue" $LINENO
[ "$DEL_STATUS" = "409" ] || cv_fail "expected HTTP 409 Conflict got $DEL_STATUS" $LINENO

cv_http GET "/books/$BOOK_ID" 200
GET_TITLE="$(echo "$CV_HTTP_BODY" | jq -r '.title')"
GET_COPIES="$(echo "$CV_HTTP_BODY" | jq -r '.copies')"
GET_AVAIL="$(echo "$CV_HTTP_BODY" | jq -r '.available')"

[ "$GET_TITLE" = "$TITLE" ] || cv_fail "expected title '$TITLE' got '$GET_TITLE'" $LINENO
[ "$GET_COPIES" = "2" ] || cv_fail "expected 2 copies got '$GET_COPIES'" $LINENO
[ "$GET_AVAIL" = "1" ] || cv_fail "expected 1 available copy got '$GET_AVAIL'" $LINENO

# Cleanup
cv_step Cleanup "return the loan and remove the book" $LINENO
if [ -n "$LOAN_ID" ]; then
  cv_http POST "/loans/$LOAN_ID/return" "" -H "Authorization: Bearer $MEMBER_TOKEN"
fi
if [ -n "$BOOK_ID" ]; then
  cv_http DELETE "/books/$BOOK_ID" -H "Authorization: Bearer $ADMIN_TOKEN"
fi

echo "CODEVALID_TEST_ASSERTION_OK:api_42728860_5"
