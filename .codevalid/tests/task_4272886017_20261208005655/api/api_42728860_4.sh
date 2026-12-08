#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"

SUFFIX="$(date +%s%N)_$RANDOM"
AUTHOR="Author $SUFFIX"
TITLE_0="Book Zero $SUFFIX"
TITLE_NEG="Book Neg $SUFFIX"
TITLE_FLOAT="Book Float $SUFFIX"
TITLE_1="Book One $SUFFIX"
BOOK_ID_1=""

# Given
cv_step Given "admin signs in and prepares payloads for invalid copies and 1 copy" $LINENO
cv_prereq "login as admin" $LINENO
cv_http POST /auth/login '{"email":"admin@library.test","password":"admin-pass"}' 200
ADMIN_TOKEN="$(echo "$CV_HTTP_BODY" | jq -r '.token // empty')"
[ -n "$ADMIN_TOKEN" ] || cv_fail "failed to obtain admin token" $LINENO

PAYLOAD_0="$(jq -n --arg t "$TITLE_0" --arg a "$AUTHOR" '{title: $t, author: $a, copies: 0}')"
PAYLOAD_NEG="$(jq -n --arg t "$TITLE_NEG" --arg a "$AUTHOR" '{title: $t, author: $a, copies: -1}')"
PAYLOAD_FLOAT="$(jq -n --arg t "$TITLE_FLOAT" --arg a "$AUTHOR" '{title: $t, author: $a, copies: 2.5}')"
PAYLOAD_1="$(jq -n --arg t "$TITLE_1" --arg a "$AUTHOR" '{title: $t, author: $a, copies: 1}')"

# When
cv_step When "admin tries to add books with copies 0, -1, 2.5, and 1" $LINENO
cv_http POST /books "$PAYLOAD_0" -H "Authorization: Bearer $ADMIN_TOKEN"
STATUS_0="$CV_HTTP_STATUS"
BODY_0="$CV_HTTP_BODY"

cv_http POST /books "$PAYLOAD_NEG" -H "Authorization: Bearer $ADMIN_TOKEN"
STATUS_NEG="$CV_HTTP_STATUS"
BODY_NEG="$CV_HTTP_BODY"

cv_http POST /books "$PAYLOAD_FLOAT" -H "Authorization: Bearer $ADMIN_TOKEN"
STATUS_FLOAT="$CV_HTTP_STATUS"
BODY_FLOAT="$CV_HTTP_BODY"

cv_http POST /books "$PAYLOAD_1" -H "Authorization: Bearer $ADMIN_TOKEN"
STATUS_1="$CV_HTTP_STATUS"
BODY_1="$CV_HTTP_BODY"

# Then
cv_step Then "invalid copies are rejected with message, catalogue unchanged, and 1 copy succeeds" $LINENO
[ "$STATUS_0" = "400" ] || cv_fail "expected HTTP 400 for copies=0 got $STATUS_0" $LINENO
echo "$BODY_0" | grep -qi "copies" || cv_fail "expected message mentioning copies got $BODY_0" $LINENO

[ "$STATUS_NEG" = "400" ] || cv_fail "expected HTTP 400 for copies=-1 got $STATUS_NEG" $LINENO
echo "$BODY_NEG" | grep -qi "copies" || cv_fail "expected message mentioning copies got $BODY_NEG" $LINENO

[ "$STATUS_FLOAT" = "400" ] || cv_fail "expected HTTP 400 for copies=2.5 got $STATUS_FLOAT" $LINENO
echo "$BODY_FLOAT" | grep -qi "copies" || cv_fail "expected message mentioning copies got $BODY_FLOAT" $LINENO

[ "$STATUS_1" = "201" ] || cv_fail "expected HTTP 201 for copies=1 got $STATUS_1" $LINENO
BOOK_ID_1="$(echo "$BODY_1" | jq -r '.id // empty')"
[ -n "$BOOK_ID_1" ] || cv_fail "expected book id for book with 1 copy" $LINENO

COPIES_1="$(echo "$BODY_1" | jq -r '.copies')"
AVAIL_1="$(echo "$BODY_1" | jq -r '.available')"
[ "$COPIES_1" = "1" ] || cv_fail "expected 1 copy got $COPIES_1" $LINENO
[ "$AVAIL_1" = "1" ] || cv_fail "expected 1 available got $AVAIL_1" $LINENO

cv_http GET /books 200
FOUND_0="$(echo "$CV_HTTP_BODY" | jq --arg t "$TITLE_0" 'any(.[]; .title == $t)')"
[ "$FOUND_0" = "false" ] || cv_fail "book with 0 copies found in catalogue" $LINENO

FOUND_NEG="$(echo "$CV_HTTP_BODY" | jq --arg t "$TITLE_NEG" 'any(.[]; .title == $t)')"
[ "$FOUND_NEG" = "false" ] || cv_fail "book with -1 copies found in catalogue" $LINENO

FOUND_FLOAT="$(echo "$CV_HTTP_BODY" | jq --arg t "$TITLE_FLOAT" 'any(.[]; .title == $t)')"
[ "$FOUND_FLOAT" = "false" ] || cv_fail "book with 2.5 copies found in catalogue" $LINENO

FOUND_1="$(echo "$CV_HTTP_BODY" | jq --arg t "$TITLE_1" 'any(.[]; .title == $t)')"
[ "$FOUND_1" = "true" ] || cv_fail "book with 1 copy not found in catalogue" $LINENO

# Cleanup
cv_step Cleanup "remove the book added with 1 copy" $LINENO
if [ -n "$BOOK_ID_1" ]; then
  cv_http DELETE "/books/$BOOK_ID_1" -H "Authorization: Bearer $ADMIN_TOKEN"
fi

echo "CODEVALID_TEST_ASSERTION_OK:api_42728860_4"
