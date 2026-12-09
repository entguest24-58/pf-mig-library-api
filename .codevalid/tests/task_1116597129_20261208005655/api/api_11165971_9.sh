#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"

cleanup_member_loans() {
  local token="$1"
  cv_http GET /loans 200 -H "Authorization: Bearer $token"
  local open_loans
  open_loans=$(echo "$CV_HTTP_BODY" | jq -r '.[] | select(.returnedAt == null) | .id')
  for lid in $open_loans; do
    cv_http POST "/loans/$lid/return" "{}" 200 -H "Authorization: Bearer $token"
  done
}

# Given
cv_step Given "Admin creates a book with 1 copy, member borrows it and returns it once" $LINENO
cv_http POST /auth/login '{"email":"admin@library.test","password":"admin-pass"}' 200
ADMIN_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token')

UNIQUE=$(date +%s%N)
cv_http POST /books "{\"title\":\"Book 9 $UNIQUE\",\"author\":\"Author $UNIQUE\",\"copies\":1}" 201 -H "Authorization: Bearer $ADMIN_TOKEN"
BOOK_ID=$(echo "$CV_HTTP_BODY" | jq -r '.id')

cv_http POST /auth/login '{"email":"mia@library.test","password":"mia-pass"}' 200
MEMBER_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token')

cleanup_member_loans "$MEMBER_TOKEN"

cv_http POST /loans "{\"bookId\": $BOOK_ID}" 201 -H "Authorization: Bearer $MEMBER_TOKEN"
LOAN_ID=$(echo "$CV_HTTP_BODY" | jq -r '.id')

cv_http POST "/loans/$LOAN_ID/return" "{}" 200 -H "Authorization: Bearer $MEMBER_TOKEN"
ORIG_RETURNED_AT=$(echo "$CV_HTTP_BODY" | jq -r '.returnedAt')

cv_http GET "/books/$BOOK_ID" 200
AVAIL_FIRST=$(echo "$CV_HTTP_BODY" | jq -r '.available')
[ "$AVAIL_FIRST" -eq 1 ] || cv_fail "expected availability 1" $LINENO

# When
cv_step When "Member tries to return the same already returned loan again" $LINENO
cv_http POST "/loans/$LOAN_ID/return" "{}" -H "Authorization: Bearer $MEMBER_TOKEN"

# Then
cv_step Then "Request is refused as conflict (409), return time is unchanged, availability stays the same" $LINENO
[ "$CV_HTTP_STATUS" = "409" ] || cv_fail "expected 409 conflict got $CV_HTTP_STATUS" $LINENO

cv_http GET /loans 200 -H "Authorization: Bearer $MEMBER_TOKEN"
STORED_RETURN_TIME=$(echo "$CV_HTTP_BODY" | jq -r --argjson lid "$LOAN_ID" '.[] | select(.id == $lid) | .returnedAt')
[ "$STORED_RETURN_TIME" = "$ORIG_RETURNED_AT" ] || cv_fail "return time changed: was $ORIG_RETURNED_AT now $STORED_RETURN_TIME" $LINENO

cv_http GET "/books/$BOOK_ID" 200
AVAIL_SECOND=$(echo "$CV_HTTP_BODY" | jq -r '.available')
[ "$AVAIL_SECOND" -eq "$AVAIL_FIRST" ] || cv_fail "expected availability unchanged ($AVAIL_FIRST) got $AVAIL_SECOND" $LINENO

# Cleanup
cv_step Cleanup "Delete the test book" $LINENO
cv_http DELETE "/books/$BOOK_ID" 204 -H "Authorization: Bearer $ADMIN_TOKEN"

echo "CODEVALID_TEST_ASSERTION_OK:api_11165971_9"
