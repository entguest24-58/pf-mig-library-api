#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
ADMIN_EMAIL="admin@library.test"
ADMIN_PASSWORD="admin-pass"

SUFFIX="$(date +%s%N 2>/dev/null || echo $$)_$RANDOM"
SEARCH_TERM="AuthorWord${SUFFIX}"
BOOK_A_TITLE="Regular Book Title $SUFFIX"
BOOK_A_AUTHOR="Author With $SEARCH_TERM In Name"
BOOK_B_TITLE="Another Book Title $SUFFIX"
BOOK_B_AUTHOR="Different Person $SUFFIX"
BOOK_A_ID=""
BOOK_B_ID=""
ADMIN_TOKEN=""

# Given
cv_step Given "admin sets up books with and without search term in author" $LINENO
cv_prereq "admin logs in" $LINENO
cv_http POST /auth/login "{\"email\":\"$ADMIN_EMAIL\",\"password\":\"$ADMIN_PASSWORD\"}" 200
ADMIN_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token // empty')
[ -n "$ADMIN_TOKEN" ] || cv_fail "failed to obtain admin token" $LINENO

cv_prereq "admin creates matching book with term in author only" $LINENO
cv_http POST /books "{\"title\":\"$BOOK_A_TITLE\",\"author\":\"$BOOK_A_AUTHOR\",\"copies\":1}" 201 -H "Authorization: Bearer $ADMIN_TOKEN"
BOOK_A_ID=$(echo "$CV_HTTP_BODY" | jq -r '.id // empty')
[ -n "$BOOK_A_ID" ] || cv_fail "failed to create matching book" $LINENO

cv_prereq "admin creates non-matching book" $LINENO
cv_http POST /books "{\"title\":\"$BOOK_B_TITLE\",\"author\":\"$BOOK_B_AUTHOR\",\"copies\":1}" 201 -H "Authorization: Bearer $ADMIN_TOKEN"
BOOK_B_ID=$(echo "$CV_HTTP_BODY" | jq -r '.id // empty')
[ -n "$BOOK_B_ID" ] || cv_fail "failed to create non-matching book" $LINENO

# When
cv_step When "user searches catalogue by term appearing only in author" $LINENO
cv_http GET "/books?q=$SEARCH_TERM"

# Then
cv_step Then "matching book with term in author is included in results" $LINENO
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected HTTP 200 got $CV_HTTP_STATUS" $LINENO

has_book_a=$(echo "$CV_HTTP_BODY" | jq --argjson id "$BOOK_A_ID" '[.[] | select(.id == $id)] | length')
[ "$has_book_a" -eq 1 ] || cv_fail "expected matching book $BOOK_A_ID in search results" $LINENO

has_book_b=$(echo "$CV_HTTP_BODY" | jq --argjson id "$BOOK_B_ID" '[.[] | select(.id == $id)] | length')
[ "$has_book_b" -eq 0 ] || cv_fail "non-matching book $BOOK_B_ID unexpectedly found in search results" $LINENO

# Cleanup
cv_step Cleanup "remove test books" $LINENO
if [ -n "$ADMIN_TOKEN" ]; then
  if [ -n "$BOOK_A_ID" ]; then
    cv_http DELETE "/books/$BOOK_A_ID" "" -H "Authorization: Bearer $ADMIN_TOKEN"
  fi
  if [ -n "$BOOK_B_ID" ]; then
    cv_http DELETE "/books/$BOOK_B_ID" "" -H "Authorization: Bearer $ADMIN_TOKEN"
  fi
fi

echo "CODEVALID_TEST_ASSERTION_OK:api_14972768_7"
