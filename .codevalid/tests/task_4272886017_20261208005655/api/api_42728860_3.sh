#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"

SUFFIX="$(date +%s%N)_$RANDOM"
AUTHOR_NO_TITLE="AuthorNoTitle $SUFFIX"
TITLE_NO_AUTHOR="TitleNoAuthor $SUFFIX"
TITLE_NO_COPIES="TitleNoCopies $SUFFIX"

# Given
cv_step Given "admin signs in and prepares payloads with missing required fields" $LINENO
cv_prereq "login as admin" $LINENO
cv_http POST /auth/login '{"email":"admin@library.test","password":"admin-pass"}' 200
ADMIN_TOKEN="$(echo "$CV_HTTP_BODY" | jq -r '.token // empty')"
[ -n "$ADMIN_TOKEN" ] || cv_fail "failed to obtain admin token" $LINENO

PAYLOAD_NO_TITLE="$(jq -n --arg a "$AUTHOR_NO_TITLE" '{author: $a, copies: 3}')"
PAYLOAD_NO_AUTHOR="$(jq -n --arg t "$TITLE_NO_AUTHOR" '{title: $t, copies: 3}')"
PAYLOAD_NO_COPIES="$(jq -n --arg t "$TITLE_NO_COPIES" --arg a "Valid Author $SUFFIX" '{title: $t, author: $a}')"

# When
cv_step When "admin tries to add a book with no title, no author, and no copies" $LINENO
cv_http POST /books "$PAYLOAD_NO_TITLE" -H "Authorization: Bearer $ADMIN_TOKEN"
STATUS_NO_TITLE="$CV_HTTP_STATUS"
BODY_NO_TITLE="$CV_HTTP_BODY"

cv_http POST /books "$PAYLOAD_NO_AUTHOR" -H "Authorization: Bearer $ADMIN_TOKEN"
STATUS_NO_AUTHOR="$CV_HTTP_STATUS"
BODY_NO_AUTHOR="$CV_HTTP_BODY"

cv_http POST /books "$PAYLOAD_NO_COPIES" -H "Authorization: Bearer $ADMIN_TOKEN"
STATUS_NO_COPIES="$CV_HTTP_STATUS"
BODY_NO_COPIES="$CV_HTTP_BODY"

# Then
cv_step Then "requests are rejected naming the missing field and no book is added" $LINENO
[ "$STATUS_NO_TITLE" = "400" ] || cv_fail "expected HTTP 400 for missing title got $STATUS_NO_TITLE" $LINENO
echo "$BODY_NO_TITLE" | grep -qi "title" || cv_fail "expected error mentioning 'title' got $BODY_NO_TITLE" $LINENO

[ "$STATUS_NO_AUTHOR" = "400" ] || cv_fail "expected HTTP 400 for missing author got $STATUS_NO_AUTHOR" $LINENO
echo "$BODY_NO_AUTHOR" | grep -qi "author" || cv_fail "expected error mentioning 'author' got $BODY_NO_AUTHOR" $LINENO

[ "$STATUS_NO_COPIES" = "400" ] || cv_fail "expected HTTP 400 for missing copies got $STATUS_NO_COPIES" $LINENO
echo "$BODY_NO_COPIES" | grep -qi "copies" || cv_fail "expected error mentioning 'copies' got $BODY_NO_COPIES" $LINENO

cv_http GET /books 200
FOUND_1="$(echo "$CV_HTTP_BODY" | jq --arg a "$AUTHOR_NO_TITLE" 'any(.[]; .author == $a)')"
[ "$FOUND_1" = "false" ] || cv_fail "book without title was added to catalogue" $LINENO

FOUND_2="$(echo "$CV_HTTP_BODY" | jq --arg t "$TITLE_NO_AUTHOR" 'any(.[]; .title == $t)')"
[ "$FOUND_2" = "false" ] || cv_fail "book without author was added to catalogue" $LINENO

FOUND_3="$(echo "$CV_HTTP_BODY" | jq --arg t "$TITLE_NO_COPIES" 'any(.[]; .title == $t)')"
[ "$FOUND_3" = "false" ] || cv_fail "book without copies was added to catalogue" $LINENO

# Cleanup
cv_step Cleanup "clean up any unexpected created books" $LINENO
for id in $(echo "$CV_HTTP_BODY" | jq -r --arg a "$AUTHOR_NO_TITLE" --arg t1 "$TITLE_NO_AUTHOR" --arg t2 "$TITLE_NO_COPIES" '.[] | select(.author == $a or .title == $t1 or .title == $t2) | .id'); do
  cv_http DELETE "/books/$id" -H "Authorization: Bearer $ADMIN_TOKEN"
done

echo "CODEVALID_TEST_ASSERTION_OK:api_42728860_3"
