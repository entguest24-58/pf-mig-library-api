#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
ADMIN_EMAIL="admin@library.test"
ADMIN_PASSWORD="admin-pass"
MEMBER_EMAIL="mia@library.test"
MEMBER_PASSWORD="mia-pass"

SUFFIX="$(date +%s%N 2>/dev/null || echo $$)_$RANDOM"
BOOK_TITLE="UserList Book $SUFFIX"
BOOK_AUTHOR="UserList Author $SUFFIX"
BOOK_COPIES=4
BOOK_ID=""
ADMIN_TOKEN=""
MEMBER_TOKEN=""

# Given
cv_step Given "admin sets up book and member signs in" $LINENO
cv_prereq "admin logs in" $LINENO
cv_http POST /auth/login "{\"email\":\"$ADMIN_EMAIL\",\"password\":\"$ADMIN_PASSWORD\"}" 200
ADMIN_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token // empty')
[ -n "$ADMIN_TOKEN" ] || cv_fail "failed to obtain admin token" $LINENO

cv_prereq "admin adds book" $LINENO
cv_http POST /books "{\"title\":\"$BOOK_TITLE\",\"author\":\"$BOOK_AUTHOR\",\"copies\":$BOOK_COPIES}" 201 -H "Authorization: Bearer $ADMIN_TOKEN"
BOOK_ID=$(echo "$CV_HTTP_BODY" | jq -r '.id // empty')
[ -n "$BOOK_ID" ] || cv_fail "failed to create book" $LINENO

cv_prereq "member logs in" $LINENO
cv_http POST /auth/login "{\"email\":\"$MEMBER_EMAIL\",\"password\":\"$MEMBER_PASSWORD\"}" 200
MEMBER_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token // empty')
[ -n "$MEMBER_TOKEN" ] || cv_fail "failed to obtain member token" $LINENO

# When
cv_step When "signed-in user lists catalogue" $LINENO
cv_http GET /books "" -H "Authorization: Bearer $MEMBER_TOKEN"

# Then
cv_step Then "catalogue returns books with title, author, copies and available" $LINENO
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected HTTP 200 got $CV_HTTP_STATUS" $LINENO

echo "$CV_HTTP_BODY" | jq -e 'type == "array"' >/dev/null || cv_fail "expected catalogue to be JSON array" $LINENO

BOOK_JSON=$(echo "$CV_HTTP_BODY" | jq -e --argjson id "$BOOK_ID" '.[] | select(.id == $id)' 2>/dev/null) || cv_fail "created book $BOOK_ID not found in catalogue" $LINENO

title=$(echo "$BOOK_JSON" | jq -r '.title // empty')
author=$(echo "$BOOK_JSON" | jq -r '.author // empty')
copies=$(echo "$BOOK_JSON" | jq -r '.copies // empty')
available=$(echo "$BOOK_JSON" | jq -r '.available // empty')

[ "$title" = "$BOOK_TITLE" ] || cv_fail "expected title '$BOOK_TITLE' got '$title'" $LINENO
[ "$author" = "$BOOK_AUTHOR" ] || cv_fail "expected author '$BOOK_AUTHOR' got '$author'" $LINENO
[ "$copies" = "$BOOK_COPIES" ] || cv_fail "expected copies $BOOK_COPIES got $copies" $LINENO
[ "$available" = "$BOOK_COPIES" ] || cv_fail "expected available $BOOK_COPIES got $available" $LINENO

missing_fields=$(echo "$CV_HTTP_BODY" | jq '[.[] | select(.title == null or .author == null or .copies == null or .available == null)] | length')
[ "$missing_fields" -eq 0 ] || cv_fail "found $missing_fields books missing required fields" $LINENO

# Cleanup
cv_step Cleanup "remove test book" $LINENO
if [ -n "$BOOK_ID" ] && [ -n "$ADMIN_TOKEN" ]; then
  cv_http DELETE "/books/$BOOK_ID" "" -H "Authorization: Bearer $ADMIN_TOKEN"
fi

echo "CODEVALID_TEST_ASSERTION_OK:api_14972768_2"
