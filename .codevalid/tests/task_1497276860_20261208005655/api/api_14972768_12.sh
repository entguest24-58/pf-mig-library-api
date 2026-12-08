#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
ADMIN_EMAIL="admin@library.test"
ADMIN_PASSWORD="admin-pass"

SUFFIX="$(date +%s%N 2>/dev/null || echo $$)_$RANDOM"
BOOK_TITLE="Perf Book $SUFFIX"
BOOK_AUTHOR="Perf Author $SUFFIX"
BOOK_COPIES=1
BOOK_ID=""
ADMIN_TOKEN=""

# Given
cv_step Given "catalogue has items" $LINENO
cv_prereq "admin logs in" $LINENO
cv_http POST /auth/login "{\"email\":\"$ADMIN_EMAIL\",\"password\":\"$ADMIN_PASSWORD\"}" 200
ADMIN_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token // empty')
[ -n "$ADMIN_TOKEN" ] || cv_fail "failed to obtain admin token" $LINENO

cv_prereq "admin creates book" $LINENO
cv_http POST /books "{\"title\":\"$BOOK_TITLE\",\"author\":\"$BOOK_AUTHOR\",\"copies\":$BOOK_COPIES}" 201 -H "Authorization: Bearer $ADMIN_TOKEN"
BOOK_ID=$(echo "$CV_HTTP_BODY" | jq -r '.id // empty')
[ -n "$BOOK_ID" ] || cv_fail "failed to create book" $LINENO

# When
cv_step When "user requests catalogue list" $LINENO
cv_http GET /books

# Then
cv_step Then "catalogue list answers within 300 ms" $LINENO
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected HTTP 200 got $CV_HTTP_STATUS" $LINENO
[ -n "$CV_HTTP_MS" ] || cv_fail "expected CV_HTTP_MS to be recorded" $LINENO
[ "$CV_HTTP_MS" -le 300 ] || cv_fail "catalogue list took ${CV_HTTP_MS}ms, expected <= 300ms" $LINENO

# Cleanup
cv_step Cleanup "remove test book" $LINENO
if [ -n "$BOOK_ID" ] && [ -n "$ADMIN_TOKEN" ]; then
  cv_http DELETE "/books/$BOOK_ID" "" -H "Authorization: Bearer $ADMIN_TOKEN"
fi

echo "CODEVALID_TEST_ASSERTION_OK:api_14972768_12"
