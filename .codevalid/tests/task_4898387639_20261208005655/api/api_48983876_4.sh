#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"

# Given
cv_step Given "Sign in admin and member accounts" $LINENO
cv_http POST /auth/login '{"email":"admin@library.test","password":"admin-pass"}' 200
ADMIN_TOKEN=$(printf '%s' "$CV_HTTP_BODY" | jq -r '.token // empty')
[ -n "$ADMIN_TOKEN" ] || cv_fail "Failed to obtain admin token" $LINENO

cv_http POST /auth/login '{"email":"mia@library.test","password":"mia-pass"}' 200
MEMBER_TOKEN=$(printf '%s' "$CV_HTTP_BODY" | jq -r '.token // empty')
[ -n "$MEMBER_TOKEN" ] || cv_fail "Failed to obtain member token" $LINENO

# When
cv_step When "Request profile for admin and member" $LINENO
cv_http GET /auth/me 200 -H "Authorization: Bearer $ADMIN_TOKEN"
ADMIN_BODY="$CV_HTTP_BODY"

cv_http GET /auth/me 200 -H "Authorization: Bearer $MEMBER_TOKEN"
MEMBER_BODY="$CV_HTTP_BODY"

# Then
cv_step Then "Verify profile responses contain correct id, email, name, and role" $LINENO
ADMIN_ID=$(printf '%s' "$ADMIN_BODY" | jq -r '.id // empty')
ADMIN_EMAIL=$(printf '%s' "$ADMIN_BODY" | jq -r '.email // empty')
ADMIN_NAME=$(printf '%s' "$ADMIN_BODY" | jq -r '.name // empty')
ADMIN_ROLE=$(printf '%s' "$ADMIN_BODY" | jq -r '.role // empty')

[ "$ADMIN_ID" = "1" ] || cv_fail "Expected admin id 1, got $ADMIN_ID" $LINENO
[ "$ADMIN_EMAIL" = "admin@library.test" ] || cv_fail "Expected admin email admin@library.test, got $ADMIN_EMAIL" $LINENO
[ "$ADMIN_NAME" = "Ada Admin" ] || cv_fail "Expected admin name Ada Admin, got $ADMIN_NAME" $LINENO
[ "$ADMIN_ROLE" = "admin" ] || cv_fail "Expected admin role admin, got $ADMIN_ROLE" $LINENO

MEMBER_ID=$(printf '%s' "$MEMBER_BODY" | jq -r '.id // empty')
MEMBER_EMAIL=$(printf '%s' "$MEMBER_BODY" | jq -r '.email // empty')
MEMBER_NAME=$(printf '%s' "$MEMBER_BODY" | jq -r '.name // empty')
MEMBER_ROLE=$(printf '%s' "$MEMBER_BODY" | jq -r '.role // empty')

[ "$MEMBER_ID" = "2" ] || cv_fail "Expected member id 2, got $MEMBER_ID" $LINENO
[ "$MEMBER_EMAIL" = "mia@library.test" ] || cv_fail "Expected member email mia@library.test, got $MEMBER_EMAIL" $LINENO
[ "$MEMBER_NAME" = "Mia Member" ] || cv_fail "Expected member name Mia Member, got $MEMBER_NAME" $LINENO
[ "$MEMBER_ROLE" = "member" ] || cv_fail "Expected member role member, got $MEMBER_ROLE" $LINENO

# Cleanup
cv_step Cleanup "No resources to clean up" $LINENO
:

echo "CODEVALID_TEST_ASSERTION_OK:api_48983876_4"
