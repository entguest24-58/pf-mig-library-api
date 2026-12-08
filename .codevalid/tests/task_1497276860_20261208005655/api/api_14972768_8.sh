#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
ADMIN_EMAIL="admin@library.test"
ADMIN_PASSWORD="admin-pass"

SUFFIX="$(date +%s%N 2>/dev/null || echo $$)_$RANDOM"
TERM_LOWER="caseinsensitive${SUFFIX}"
TERM_UPPER="CASEINSENSITIVE${SUFFIX}"
BOOK_TITLE="Book with $TERM_LOWER"
BOOK_AUTHOR="Some Author $SUFFIX"
BOOK_ID=""
ADMIN_TOKEN=""

# Given
cv_step Given "admin adds book with lowercase search term" $LINENO
cv_prereq "admin logs in" $LINENO
cv_http POST /auth/login "{\"email\":\"$ADMIN_EMAIL\",\"password\":\"$ADMIN_PASSWORD\"}" 200
ADMIN_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token // empty')
[ -n "$ADMIN_TOKEN" ] || cv_fail "failed to obtain admin token" $LINENO

cv_prereq "admin adds book" $LINENO
cv_http POST /books "{\"title\":\"$BOOK_TITLE\",\"author\":\"$BOOK_AUTHOR\",\"copies\":1}" 201 -H "Authorization: Bearer $ADMIN_TOKEN"
BOOK_ID=$(echo "$CV_HTTP_BODY" | jq -r '.id // empty')
[ -n "$BOOK_ID" ] || cv_fail "failed to create book" $LINENO

# When
cv_step When "user searches catalogue using uppercase term" $LINENO
cv_http GET "/books?q=$TERM_UPPER"

# Then
cv_step Then "matching book is returned despite case difference" $LINENO
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected HTTP 200 got $CV_HTTP_STATUS" $LINENO

has_book=$(echo "$CV_HTTP_BODY" | jq --argjson id "$BOOK_ID" '[.[] | select(.id == $id)] | length')
[ "$has_book" -eq 1 ] || cv_fail "book $BOOK_ID not found when searching with uppercase term" $LINENO

# Cleanup
cv_step Cleanup "remove test book" $LINENO
if [ -n "$BOOK_ID" ] && [ -n "$ADMIN_TOKEN" ]; then
  cv_http DELETE "/books/$BOOK_ID" "" -H "Authorization: Bearer $ADMIN_TOKEN"
fi

echo "CODEVALID_TEST_ASSERTION_OK:api_14972768_8"
