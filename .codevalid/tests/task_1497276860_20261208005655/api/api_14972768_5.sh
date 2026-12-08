#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
NON_EXISTENT_ID="999999"

# Given
cv_step Given "non-existent book id determined" $LINENO
cv_prereq "verify non-existent id configured" $LINENO
[ -n "$NON_EXISTENT_ID" ] || cv_fail "non-existent id not set" $LINENO

# When
cv_step When "user requests non-existent book" $LINENO
cv_http GET "/books/$NON_EXISTENT_ID"

# Then
cv_step Then "response is 404 not found and contains no book data" $LINENO
[ "$CV_HTTP_STATUS" = "404" ] || cv_fail "expected HTTP 404 got $CV_HTTP_STATUS" $LINENO

has_title=$(echo "$CV_HTTP_BODY" | jq 'has("title")')
[ "$has_title" = "false" ] || cv_fail "expected no title field in 404 response" $LINENO

has_author=$(echo "$CV_HTTP_BODY" | jq 'has("author")')
[ "$has_author" = "false" ] || cv_fail "expected no author field in 404 response" $LINENO

has_copies=$(echo "$CV_HTTP_BODY" | jq 'has("copies")')
[ "$has_copies" = "false" ] || cv_fail "expected no copies field in 404 response" $LINENO

# Cleanup
cv_step Cleanup "no resources to clean up" $LINENO
# No resources created in Given

echo "CODEVALID_TEST_ASSERTION_OK:api_14972768_5"
