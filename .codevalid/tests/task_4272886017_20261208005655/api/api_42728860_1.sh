#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"

SUFFIX="$(date +%s%N)_$RANDOM"
TITLE="Book $SUFFIX"
AUTHOR="Author $SUFFIX"
COPIES=3
CREATED_BOOK_ID=""

# Given
cv_step Given "admin signs in" $LINENO
cv_prereq "login as admin" $LINENO
cv_http POST /auth/login '{"email":"admin@library.test","password":"admin-pass"}' 200
ADMIN_TOKEN="$(echo "$CV_HTTP_BODY" | jq -r '.token // empty')"
[ -n "$ADMIN_TOKEN" ] || cv_fail "failed to obtain admin token" $LINENO

ADD_PAYLOAD="$(jq -n --arg t "$TITLE" --arg a "$AUTHOR" --argjson c "$COPIES" '{title: $t, author: $a, copies: $c}')"

# When
cv_step When "admin adds a book with title, author and 3 copies" $LINENO
cv_http POST /books "$ADD_PAYLOAD" -H "Authorization: Bearer $ADMIN_TOKEN"
ADD_STATUS="$CV_HTTP_STATUS"
ADD_BODY="$CV_HTTP_BODY"

# Then
cv_step Then "book appears in the catalogue with title, author, 3 copies and 3 available copies" $LINENO
[ "$ADD_STATUS" = "201" ] || cv_fail "expected HTTP 201 got $ADD_STATUS" $LINENO
CREATED_BOOK_ID="$(echo "$ADD_BODY" | jq -r '.id // empty')"
[ -n "$CREATED_BOOK_ID" ] || cv_fail "expected book id in add response" $LINENO

RESP_TITLE="$(echo "$ADD_BODY" | jq -r '.title')"
RESP_AUTHOR="$(echo "$ADD_BODY" | jq -r '.author')"
RESP_COPIES="$(echo "$ADD_BODY" | jq -r '.copies')"
RESP_AVAIL="$(echo "$ADD_BODY" | jq -r '.available')"

[ "$RESP_TITLE" = "$TITLE" ] || cv_fail "expected title '$TITLE' got '$RESP_TITLE'" $LINENO
[ "$RESP_AUTHOR" = "$AUTHOR" ] || cv_fail "expected author '$AUTHOR' got '$RESP_AUTHOR'" $LINENO
[ "$RESP_COPIES" = "3" ] || cv_fail "expected 3 copies got '$RESP_COPIES'" $LINENO
[ "$RESP_AVAIL" = "3" ] || cv_fail "expected 3 available got '$RESP_AVAIL'" $LINENO

cv_http GET "/books/$CREATED_BOOK_ID" 200
GET_TITLE="$(echo "$CV_HTTP_BODY" | jq -r '.title')"
GET_AUTHOR="$(echo "$CV_HTTP_BODY" | jq -r '.author')"
GET_COPIES="$(echo "$CV_HTTP_BODY" | jq -r '.copies')"
GET_AVAIL="$(echo "$CV_HTTP_BODY" | jq -r '.available')"

[ "$GET_TITLE" = "$TITLE" ] || cv_fail "catalogue expected title '$TITLE' got '$GET_TITLE'" $LINENO
[ "$GET_AUTHOR" = "$AUTHOR" ] || cv_fail "catalogue expected author '$AUTHOR' got '$GET_AUTHOR'" $LINENO
[ "$GET_COPIES" = "3" ] || cv_fail "catalogue expected 3 copies got '$GET_COPIES'" $LINENO
[ "$GET_AVAIL" = "3" ] || cv_fail "catalogue expected 3 available got '$GET_AVAIL'" $LINENO

# Cleanup
cv_step Cleanup "remove the created book from catalogue" $LINENO
if [ -n "$CREATED_BOOK_ID" ]; then
  cv_http DELETE "/books/$CREATED_BOOK_ID" -H "Authorization: Bearer $ADMIN_TOKEN"
fi

echo "CODEVALID_TEST_ASSERTION_OK:api_42728860_1"
