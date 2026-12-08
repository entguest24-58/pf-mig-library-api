#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
ADMIN_EMAIL="admin@library.test"
ADMIN_PASSWORD="admin-pass"
MEMBER_EMAIL="mia@library.test"
MEMBER_PASSWORD="mia-pass"

SUFFIX="$(date +%s%N 2>/dev/null || echo $$)_$RANDOM"
BOOK_TITLE="Privacy Book $SUFFIX"
BOOK_AUTHOR="Privacy Author $SUFFIX"
BOOK_COPIES=2
BOOK_ID=""
LOAN_ID=""
ADMIN_TOKEN=""
MEMBER_TOKEN=""

# Given
cv_step Given "book created and borrowed by member" $LINENO
cv_prereq "admin logs in" $LINENO
cv_http POST /auth/login "{\"email\":\"$ADMIN_EMAIL\",\"password\":\"$ADMIN_PASSWORD\"}" 200
ADMIN_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token // empty')
[ -n "$ADMIN_TOKEN" ] || cv_fail "failed to obtain admin token" $LINENO

cv_prereq "admin creates book" $LINENO
cv_http POST /books "{\"title\":\"$BOOK_TITLE\",\"author\":\"$BOOK_AUTHOR\",\"copies\":$BOOK_COPIES}" 201 -H "Authorization: Bearer $ADMIN_TOKEN"
BOOK_ID=$(echo "$CV_HTTP_BODY" | jq -r '.id // empty')
[ -n "$BOOK_ID" ] || cv_fail "failed to create book" $LINENO

cv_prereq "member logs in" $LINENO
cv_http POST /auth/login "{\"email\":\"$MEMBER_EMAIL\",\"password\":\"$MEMBER_PASSWORD\"}" 200
MEMBER_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token // empty')
[ -n "$MEMBER_TOKEN" ] || cv_fail "failed to obtain member token" $LINENO

cv_prereq "member borrows book" $LINENO
cv_http POST /loans "{\"bookId\":$BOOK_ID}" 201 -H "Authorization: Bearer $MEMBER_TOKEN"
LOAN_ID=$(echo "$CV_HTTP_BODY" | jq -r '.id // empty')
[ -n "$LOAN_ID" ] || cv_fail "failed to borrow book" $LINENO

# When
cv_step When "anonymous visitor reads book with copies on loan" $LINENO
cv_http GET "/books/$BOOK_ID"

# Then
cv_step Then "response shows counts only and reveals no borrower data" $LINENO
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected HTTP 200 got $CV_HTTP_STATUS" $LINENO

# Assert borrower identity is not leaked in the read response
if echo "$CV_HTTP_BODY" | grep -qi "mia@library.test"; then
  cv_fail "security finding: borrower email exposed in book response" $LINENO
fi
if echo "$CV_HTTP_BODY" | grep -qi "Mia Member"; then
  cv_fail "security finding: borrower name exposed in book response" $LINENO
fi

# Assert no borrower property exists in the JSON object
has_borrower_props=$(echo "$CV_HTTP_BODY" | jq 'has("borrower") or has("borrowers") or has("userId") or has("user") or has("loans")')
[ "$has_borrower_props" = "false" ] || cv_fail "security finding: borrower fields leaked in book response" $LINENO

# Also verify search response does not reveal borrower
cv_prereq "anonymous visitor searches for the book" $LINENO
cv_http GET "/books?q=$SUFFIX"
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected HTTP 200 from search got $CV_HTTP_STATUS" $LINENO
if echo "$CV_HTTP_BODY" | grep -qi "mia@library.test"; then
  cv_fail "security finding: borrower email exposed in search response" $LINENO
fi
if echo "$CV_HTTP_BODY" | grep -qi "Mia Member"; then
  cv_fail "security finding: borrower name exposed in search response" $LINENO
fi

# Cleanup
cv_step Cleanup "return loan and remove test book" $LINENO
if [ -n "$LOAN_ID" ] && [ -n "$ADMIN_TOKEN" ]; then
  cv_http POST "/loans/$LOAN_ID/return" "" -H "Authorization: Bearer $ADMIN_TOKEN"
fi
if [ -n "$BOOK_ID" ] && [ -n "$ADMIN_TOKEN" ]; then
  cv_http DELETE "/books/$BOOK_ID" "" -H "Authorization: Bearer $ADMIN_TOKEN"
fi

echo "CODEVALID_TEST_ASSERTION_OK:api_14972768_13"
