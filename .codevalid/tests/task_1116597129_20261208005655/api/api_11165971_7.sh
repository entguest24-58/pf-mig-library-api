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
cv_step Given "Two members each have loans on distinct books" $LINENO
cv_http POST /auth/login '{"email":"admin@library.test","password":"admin-pass"}' 200
ADMIN_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token')

UNIQUE=$(date +%s%N)
cv_http POST /books "{\"title\":\"Book 7A $UNIQUE\",\"author\":\"Author A\",\"copies\":1}" 201 -H "Authorization: Bearer $ADMIN_TOKEN"
BOOK_A_ID=$(echo "$CV_HTTP_BODY" | jq -r '.id')

cv_http POST /books "{\"title\":\"Book 7B $UNIQUE\",\"author\":\"Author B\",\"copies\":1}" 201 -H "Authorization: Bearer $ADMIN_TOKEN"
BOOK_B_ID=$(echo "$CV_HTTP_BODY" | jq -r '.id')

cv_http POST /auth/login '{"email":"mia@library.test","password":"mia-pass"}' 200
MEMBER_A_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token')

cv_http POST /auth/login '{"email":"leo@library.test","password":"leo-pass"}' 200
MEMBER_B_TOKEN=$(echo "$CV_HTTP_BODY" | jq -r '.token')

cleanup_member_loans "$MEMBER_A_TOKEN"
cleanup_member_loans "$MEMBER_B_TOKEN"

cv_http POST /loans "{\"bookId\": $BOOK_A_ID}" 201 -H "Authorization: Bearer $MEMBER_A_TOKEN"
LOAN_A_ID=$(echo "$CV_HTTP_BODY" | jq -r '.id')

cv_http POST /loans "{\"bookId\": $BOOK_B_ID}" 201 -H "Authorization: Bearer $MEMBER_B_TOKEN"
LOAN_B_ID=$(echo "$CV_HTTP_BODY" | jq -r '.id')

# When
cv_step When "Member A views their loans" $LINENO
cv_http GET /loans 200 -H "Authorization: Bearer $MEMBER_A_TOKEN"
LOANS_RESP="$CV_HTTP_BODY"

# Then
cv_step Then "Only Member A's own loans are returned and none belonging to Member B" $LINENO
HAS_A=$(echo "$LOANS_RESP" | jq --argjson id "$LOAN_A_ID" '[.[] | select(.id == $id)] | length')
[ "$HAS_A" -ge 1 ] || cv_fail "expected Member A loan $LOAN_A_ID in list" $LINENO

HAS_B=$(echo "$LOANS_RESP" | jq --argjson id "$LOAN_B_ID" '[.[] | select(.id == $id)] | length')
[ "$HAS_B" -eq 0 ] || cv_fail "Member B loan $LOAN_B_ID found in Member A list" $LINENO

OTHER_USER_COUNT=$(echo "$LOANS_RESP" | jq '[.[] | select(.userId != 2)] | length')
[ "$OTHER_USER_COUNT" -eq 0 ] || cv_fail "found loans belonging to other users in Member A list" $LINENO

# Cleanup
cv_step Cleanup "Return both loans and delete the test books" $LINENO
cv_http POST "/loans/$LOAN_A_ID/return" "{}" 200 -H "Authorization: Bearer $MEMBER_A_TOKEN"
cv_http POST "/loans/$LOAN_B_ID/return" "{}" 200 -H "Authorization: Bearer $MEMBER_B_TOKEN"
cv_http DELETE "/books/$BOOK_A_ID" 204 -H "Authorization: Bearer $ADMIN_TOKEN"
cv_http DELETE "/books/$BOOK_B_ID" 204 -H "Authorization: Bearer $ADMIN_TOKEN"

echo "CODEVALID_TEST_ASSERTION_OK:api_11165971_7"
