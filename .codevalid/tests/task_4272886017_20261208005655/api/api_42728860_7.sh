#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"

SUFFIX="$(date +%s%N)_$RANDOM"
TITLE="Protected Book $SUFFIX"
AUTHOR="Protected Author $SUFFIX"
COPIES=2
BOOK_ID=""

# Given
cv_step Given "admin signs in and creates a book, and member signs in" $LINENO
cv_prereq "login as admin" $LINENO
cv_http POST /auth/login '{"email":"admin@library.test","password":"admin-pass"}' 200
ADMIN_TOKEN="$(echo "$CV_HTTP_BODY" | jq -r '.token // empty')"
[ -n "$ADMIN_TOKEN" ] || cv_fail "failed to obtain admin token" $LINENO

cv_prereq "login as member" $LINENO
cv_http POST /auth/login '{"email":"mia@library.test","password":"mia-pass"}' 200
MEMBER_TOKEN="$(echo "$CV_HTTP_BODY" | jq -r '.token // empty')"
[ -n "$MEMBER_TOKEN" ] || cv_fail "failed to obtain member token" $LINENO

cv_prereq "admin creates book with no copies on loan" $LINENO
ADD_PAYLOAD="$(jq -n --arg t "$TITLE" --arg a "$AUTHOR" --argjson c "$COPIES" '{title: $t, author: $a, copies: $c}')"
cv_http POST /books "$ADD_PAYLOAD" 201 -H "Authorization: Bearer $ADMIN_TOKEN"
BOOK_ID="$(echo "$CV_HTTP_BODY" | jq -r '.id // empty')"
[ -n "$BOOK_ID" ] || cv_fail "failed to create book in Given" $LINENO

# When
cv_step When "member tries to remove the book" $LINENO
cv_http DELETE "/books/$BOOK_ID" -H "Authorization: Bearer $MEMBER_TOKEN"
STATUS="$CV_HTTP_STATUS"

# Then
cv_step Then "request is refused as forbidden and book remains in catalogue" $LINENO
[ "$STATUS" = "403" ] || cv_fail "expected HTTP 403 Forbidden for member delete got $STATUS" $LINENO

cv_http GET "/books/$BOOK_ID" 200
GET_TITLE="$(echo "$CV_HTTP_BODY" | jq -r '.title')"
[ "$GET_TITLE" = "$TITLE" ] || cv_fail "expected book title '$TITLE' got '$GET_TITLE'" $LINENO

# Cleanup
cv_step Cleanup "admin deletes the created book" $LINENO
if [ -n "$BOOK_ID" ]; then
  cv_http DELETE "/books/$BOOK_ID" -H "Authorization: Bearer $ADMIN_TOKEN"
fi

echo "CODEVALID_TEST_ASSERTION_OK:api_42728860_7"
