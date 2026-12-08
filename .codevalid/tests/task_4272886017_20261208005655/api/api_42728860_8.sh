#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"

SUFFIX="$(date +%s%N)_$RANDOM"
EXISTING_TITLE="Existing Book $SUFFIX"
EXISTING_AUTHOR="Existing Author $SUFFIX"
NEW_TITLE="Anon New Book $SUFFIX"
NEW_AUTHOR="Anon New Author $SUFFIX"
EXISTING_BOOK_ID=""

# Given
cv_step Given "admin signs in and creates an existing book" $LINENO
cv_prereq "login as admin" $LINENO
cv_http POST /auth/login '{"email":"admin@library.test","password":"admin-pass"}' 200
ADMIN_TOKEN="$(echo "$CV_HTTP_BODY" | jq -r '.token // empty')"
[ -n "$ADMIN_TOKEN" ] || cv_fail "failed to obtain admin token" $LINENO

cv_prereq "admin creates existing book" $LINENO
ADD_PAYLOAD="$(jq -n --arg t "$EXISTING_TITLE" --arg a "$EXISTING_AUTHOR" '{title: $t, author: $a, copies: 2}')"
cv_http POST /books "$ADD_PAYLOAD" 201 -H "Authorization: Bearer $ADMIN_TOKEN"
EXISTING_BOOK_ID="$(echo "$CV_HTTP_BODY" | jq -r '.id // empty')"
[ -n "$EXISTING_BOOK_ID" ] || cv_fail "failed to create existing book in Given" $LINENO

ANON_ADD_PAYLOAD="$(jq -n --arg t "$NEW_TITLE" --arg a "$NEW_AUTHOR" '{title: $t, author: $a, copies: 3}')"

# When
cv_step When "caller without valid token tries to add a book and remove existing book" $LINENO
cv_http POST /books "$ANON_ADD_PAYLOAD"
STATUS_ADD="$CV_HTTP_STATUS"
BODY_ADD="$CV_HTTP_BODY"

cv_http DELETE "/books/$EXISTING_BOOK_ID"
STATUS_DEL="$CV_HTTP_STATUS"
BODY_DEL="$CV_HTTP_BODY"

# Then
cv_step Then "both requests are refused as unauthorised and catalogue does not change" $LINENO
[ "$STATUS_ADD" = "401" ] || cv_fail "expected HTTP 401 for unauthorised add got $STATUS_ADD" $LINENO
[ "$STATUS_DEL" = "401" ] || cv_fail "expected HTTP 401 for unauthorised delete got $STATUS_DEL" $LINENO

cv_http GET /books 200
FOUND_NEW="$(echo "$CV_HTTP_BODY" | jq --arg t "$NEW_TITLE" 'any(.[]; .title == $t)')"
[ "$FOUND_NEW" = "false" ] || cv_fail "book was added by unauthenticated caller" $LINENO

cv_http GET "/books/$EXISTING_BOOK_ID" 200
TITLE_CHECK="$(echo "$CV_HTTP_BODY" | jq -r '.title')"
[ "$TITLE_CHECK" = "$EXISTING_TITLE" ] || cv_fail "expected existing book title '$EXISTING_TITLE' got '$TITLE_CHECK'" $LINENO

# Cleanup
cv_step Cleanup "admin deletes existing book and any unexpectedly created book" $LINENO
if [ -n "$EXISTING_BOOK_ID" ]; then
  cv_http DELETE "/books/$EXISTING_BOOK_ID" -H "Authorization: Bearer $ADMIN_TOKEN"
fi
CREATED_NEW_ID="$(echo "$BODY_ADD" | jq -r '.id // empty')"
if [ -n "$CREATED_NEW_ID" ]; then
  cv_http DELETE "/books/$CREATED_NEW_ID" -H "Authorization: Bearer $ADMIN_TOKEN"
fi

echo "CODEVALID_TEST_ASSERTION_OK:api_42728860_8"
