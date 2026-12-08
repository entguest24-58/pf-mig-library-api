#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"

# Given
cv_step Given "Admin creates a book with 1 copy and member signs in with faked timestamps prepared" $LINENO
cv_http POST /auth/login '{"email":"admin@library.test","password":"admin-pass"}' 200
ADMIN_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token')

UNIQUE=$(date +%s%N)
cv_http POST /books "{\"title\":\"Book 15 $UNIQUE\",\"author\":\"Author $UNIQUE\",\"copies\":1}" 201 -H "Authorization: Bearer $ADMIN_TOKEN"
BOOK_ID=$(echo "$CV_HTTP_BODY" | jq -r '.id')

cv_http POST /auth/login '{"email":"mia@library.test","password":"mia-pass"}' 200
MEMBER_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token')

FAKE_BORROWED_AT="2010-01-01T00:00:00.000Z"
FAKE_RETURNED_AT="2010-01-02T00:00:00.000Z"

# When
cv_step When "Member borrows supplying faked borrowing/return times, then returns supplying faked return time" $LINENO
cv_http POST /loans "{\"bookId\": $BOOK_ID, \"borrowedAt\": \"$FAKE_BORROWED_AT\", \"borrowingTime\": \"$FAKE_BORROWED_AT\", \"returnedAt\": \"$FAKE_RETURNED_AT\", \"returnTime\": \"$FAKE_RETURNED_AT\"}" 201 -H "Authorization: Bearer $MEMBER_TOKEN"
BORROW_RESP="$CV_HTTP_BODY"
LOAN_ID=$(echo "$BORROW_RESP" | jq -r '.id')

cv_http POST "/loans/$LOAN_ID/return" "{\"returnedAt\": \"$FAKE_RETURNED_AT\", \"returnTime\": \"$FAKE_RETURNED_AT\"}" 200 -H "Authorization: Bearer $MEMBER_TOKEN"
RETURN_RESP="$CV_HTTP_BODY"

# Then
cv_step Then "Stored borrowing time and return time are set by system, not taken from request" $LINENO
ACTUAL_BORROWED_AT=$(echo "$BORROW_RESP" | jq -r '.borrowedAt')
INIT_RETURNED_AT=$(echo "$BORROW_RESP" | jq -r '.returnedAt')
ACTUAL_RETURNED_AT=$(echo "$RETURN_RESP" | jq -r '.returnedAt')

[ "$ACTUAL_BORROWED_AT" != "$FAKE_BORROWED_AT" ] || cv_fail "borrowing time accepted client value $FAKE_BORROWED_AT" $LINENO
[ "$INIT_RETURNED_AT" = "null" ] || cv_fail "return time was set on borrow: $INIT_RETURNED_AT" $LINENO
[ "$ACTUAL_RETURNED_AT" != "$FAKE_RETURNED_AT" ] || cv_fail "return time accepted client value $FAKE_RETURNED_AT" $LINENO

if ! echo "$ACTUAL_BORROWED_AT" | grep -qE '^[0-9]{4}-[0-9]{2}-[0-9]{2}T'; then
  cv_fail "invalid borrow timestamp format $ACTUAL_BORROWED_AT" $LINENO
fi

if ! echo "$ACTUAL_RETURNED_AT" | grep -qE '^[0-9]{4}-[0-9]{2}-[0-9]{2}T'; then
  cv_fail "invalid return timestamp format $ACTUAL_RETURNED_AT" $LINENO
fi

# Cleanup
cv_step Cleanup "Delete the test book" $LINENO
cv_http DELETE "/books/$BOOK_ID" 204 -H "Authorization: Bearer $ADMIN_TOKEN"

echo "CODEVALID_TEST_ASSERTION_OK:api_11165971_15"
