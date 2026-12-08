#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"

SUFFIX="$(date +%s%N)_$RANDOM"
TITLE="Member Added Book $SUFFIX"
AUTHOR="Member Author $SUFFIX"
COPIES=3

# Given
cv_step Given "member and admin sign in" $LINENO
cv_prereq "login as member" $LINENO
cv_http POST /auth/login '{"email":"mia@library.test","password":"mia-pass"}' 200
MEMBER_TOKEN="$(echo "$CV_HTTP_BODY" | jq -r '.token // empty')"
[ -n "$MEMBER_TOKEN" ] || cv_fail "failed to obtain member token" $LINENO

cv_prereq "login as admin" $LINENO
cv_http POST /auth/login '{"email":"admin@library.test","password":"admin-pass"}' 200
ADMIN_TOKEN="$(echo "$CV_HTTP_BODY" | jq -r '.token // empty')"
[ -n "$ADMIN_TOKEN" ] || cv_fail "failed to obtain admin token" $LINENO

PAYLOAD="$(jq -n --arg t "$TITLE" --arg a "$AUTHOR" --argjson c "$COPIES" '{title: $t, author: $a, copies: $c}')"

# When
cv_step When "member tries to add a book with valid details" $LINENO
cv_http POST /books "$PAYLOAD" -H "Authorization: Bearer $MEMBER_TOKEN"
STATUS="$CV_HTTP_STATUS"
BODY="$CV_HTTP_BODY"

# Then
cv_step Then "request is refused as forbidden and no book appears in catalogue" $LINENO
[ "$STATUS" = "403" ] || cv_fail "expected HTTP 403 Forbidden for member add got $STATUS" $LINENO

cv_http GET /books 200
FOUND="$(echo "$CV_HTTP_BODY" | jq --arg t "$TITLE" 'any(.[]; .title == $t)')"
[ "$FOUND" = "false" ] || cv_fail "book added by member was found in catalogue" $LINENO

# Cleanup
cv_step Cleanup "clean up book if unexpectedly created" $LINENO
CREATED_ID="$(echo "$BODY" | jq -r '.id // empty')"
if [ -n "$CREATED_ID" ]; then
  cv_http DELETE "/books/$CREATED_ID" -H "Authorization: Bearer $ADMIN_TOKEN"
fi

echo "CODEVALID_TEST_ASSERTION_OK:api_42728860_6"
