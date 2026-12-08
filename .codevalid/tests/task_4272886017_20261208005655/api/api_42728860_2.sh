#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"

SUFFIX="$(date +%s%N)_$RANDOM"
TITLE="Book To Remove $SUFFIX"
AUTHOR="Author $SUFFIX"
COPIES=2
BOOK_ID=""

# Given
cv_step Given "admin signs in and creates a book with no copies on loan" $LINENO
cv_prereq "login as admin" $LINENO
cv_http POST /auth/login '{"email":"admin@library.test","password":"admin-pass"}' 200
ADMIN_TOKEN="$(echo "$CV_HTTP_BODY" | jq -r '.token // empty')"
[ -n "$ADMIN_TOKEN" ] || cv_fail "failed to obtain admin token" $LINENO

cv_prereq "create book without loans" $LINENO
ADD_PAYLOAD="$(jq -n --arg t "$TITLE" --arg a "$AUTHOR" --argjson c "$COPIES" '{title: $t, author: $a, copies: $c}')"
cv_http POST /books "$ADD_PAYLOAD" 201 -H "Authorization: Bearer $ADMIN_TOKEN"
BOOK_ID="$(echo "$CV_HTTP_BODY" | jq -r '.id // empty')"
[ -n "$BOOK_ID" ] || cv_fail "failed to create book in Given" $LINENO

# When
cv_step When "admin removes the book" $LINENO
cv_http DELETE "/books/$BOOK_ID" -H "Authorization: Bearer $ADMIN_TOKEN"
DEL_STATUS="$CV_HTTP_STATUS"

# Then
cv_step Then "book no longer appears in the catalogue" $LINENO
[ "$DEL_STATUS" = "204" ] || cv_fail "expected HTTP 204 from DELETE /books/$BOOK_ID got $DEL_STATUS" $LINENO

cv_http GET "/books/$BOOK_ID"
[ "$CV_HTTP_STATUS" = "404" ] || cv_fail "expected HTTP 404 from GET /books/$BOOK_ID got $CV_HTTP_STATUS" $LINENO

cv_http GET /books 200
FOUND="$(echo "$CV_HTTP_BODY" | jq --argjson id "$BOOK_ID" 'any(.[]; .id == $id)')"
[ "$FOUND" = "false" ] || cv_fail "removed book still found in GET /books list" $LINENO

# Cleanup
cv_step Cleanup "clean up book if still present" $LINENO
if [ -n "$BOOK_ID" ]; then
  cv_http GET "/books/$BOOK_ID"
  if [ "$CV_HTTP_STATUS" = "200" ]; then
    cv_http DELETE "/books/$BOOK_ID" -H "Authorization: Bearer $ADMIN_TOKEN"
  fi
fi

echo "CODEVALID_TEST_ASSERTION_OK:api_42728860_2"
