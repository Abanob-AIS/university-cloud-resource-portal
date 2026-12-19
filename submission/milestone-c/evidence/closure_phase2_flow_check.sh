#!/usr/bin/env bash
set -u
BASE="${BASE_URL:?}"; ADMIN_PASSWORD="${ADMIN_PASSWORD:?}"; FAIL=0
pass(){ echo "[PASS] $1"; }; fail(){ echo "[FAIL] $1"; FAIL=1; }
d=$(mktemp -d); trap 'rm -rf "$d"' EXIT
tok(){ curl -s -b "$2" -c "$2" "$1" | tr '\n' ' ' | grep -o 'name="csrf_token"[^>]*value="[^"]*"' | head -1 | sed 's/.*value="//;s/"$//'; }
code(){ curl -s -b "$2" -c "$2" -o "$3" -w '%{http_code}' "$1"; }

c=$(curl -s -o /dev/null -w '%{http_code}' "$BASE/healthz"); [ "$c" = 200 ] && pass "/healthz 200" || fail "healthz $c"

JA=$d/a; t=$(tok "$BASE/login" "$JA")
c=$(curl -s -b "$JA" -c "$JA" -o /dev/null -w '%{http_code}' --data-urlencode "csrf_token=$t" --data-urlencode "email=admin@example.edu" --data-urlencode "password=$ADMIN_PASSWORD" "$BASE/login")
[ "$c" = 302 ] && pass "admin login 302" || fail "admin login $c"

EMAIL="p2chk.$RANDOM@gmail.com"; t=$(tok "$BASE/admin/users" "$JA")
c=$(curl -s -b "$JA" -c "$JA" -o "$d/create.html" -w '%{http_code}' --data-urlencode "csrf_token=$t" --data-urlencode "name=Phase Two Check" --data-urlencode "email=$EMAIL" "$BASE/admin/users")
TEMP=$(grep -A2 'user-select-all' "$d/create.html" | tail -n 2 | head -1 | tr -d ' \r')
[ -n "$TEMP" ] && pass "student created, one-time temp password shown" || fail "no temp password"

curl -s -b "$JA" -c "$JA" -o "$d/again.html" "$BASE/admin/users"
grep -q -- "$TEMP" "$d/again.html" && fail "temp password shown again" || pass "temp password not shown again after refresh"

JB=$d/s; t=$(tok "$BASE/login" "$JB")
LOC=$(curl -s -b "$JB" -c "$JB" -D - -o "$d/login.html" --data-urlencode "csrf_token=$t" --data-urlencode "email=$EMAIL" --data-urlencode "password=$TEMP" "$BASE/login" | tr -d '\r' | grep -i '^location:')
echo "$LOC" | grep -qi change-password && pass "first login -> /change-password" || fail "first login $LOC"
c=$(curl -s -b "$JB" -o /dev/null -w '%{http_code}' "$BASE/student/dashboard")
[ "$c" = 302 ] && pass "guard blocks dashboard before change (302)" || fail "guard $c"

t=$(tok "$BASE/change-password" "$JB")
c=$(curl -s -b "$JB" -c "$JB" -o /dev/null -w '%{http_code}' --data-urlencode "csrf_token=$t" --data-urlencode "current_password=$TEMP" --data-urlencode "new_password=Phase2Pass2026" --data-urlencode "confirm_password=Phase2Pass2026" "$BASE/change-password")
c2=$(curl -s -b "$JB" -o /dev/null -w '%{http_code}' "$BASE/student/dashboard")
[ "$c2" = 200 ] && pass "password changed ($c), dashboard 200" || fail "dashboard after change $c2"

t=$(tok "$BASE/student/bookings/new/2" "$JB")
LOC=$(curl -s -b "$JB" -c "$JB" -D - -o /dev/null --data-urlencode "csrf_token=$t" --data-urlencode "server_id=2" --data-urlencode "start_time=2026-04-05T09:00" --data-urlencode "end_time=2026-04-05T12:00" --data-urlencode "purpose=Phase two flow check" "$BASE/student/bookings/new/2" | tr -d '\r' | grep -i '^location:')
BID=$(echo "$LOC" | sed -n 's~.*bookings/\([0-9]\{1,\}\).*~\1~p')
t=$(tok "$BASE/admin/bookings/$BID" "$JA")
c=$(curl -s -b "$JA" -c "$JA" -o /dev/null -w '%{http_code}' --data-urlencode "csrf_token=$t" --data-urlencode "note=approved" "$BASE/admin/bookings/$BID/approve")
[ -n "$BID" ] && [ "$c" = 302 ] && pass "booking #$BID created and approved" || fail "booking $BID approve $c"

SID=$(grep -o 'users/[0-9]*/deactivate' "$d/again.html" | head -1 | grep -o '[0-9]*')
SID=$(curl -s -b "$JA" "$BASE/admin/users?q=$EMAIL" | grep -o 'users/[0-9]*/deactivate' | head -1 | grep -o '[0-9]*')
t=$(tok "$BASE/admin/users" "$JA")
c=$(curl -s -b "$JA" -c "$JA" -o /dev/null -w '%{http_code}' --data-urlencode "csrf_token=$t" "$BASE/admin/users/$SID/deactivate")
JC=$d/x; t=$(tok "$BASE/login" "$JC")
c=$(curl -s -b "$JC" -c "$JC" -o /dev/null -w '%{http_code}' --data-urlencode "csrf_token=$t" --data-urlencode "email=$EMAIL" --data-urlencode "password=Phase2Pass2026" "$BASE/login")
[ "$c" = 403 ] && pass "deactivated student login rejected (403)" || fail "deactivated login $c"

c=$(curl -s -b "$JA" -o "$d/search.html" -w '%{http_code}' "$BASE/admin/bookings?student=$EMAIL")
[ "$c" = 200 ] && grep -q "bookings/$BID" "$d/search.html" && pass "booking $BID preserved, admin search works" || fail "search after deactivation $c"
echo; [ "$FAIL" = 0 ] && echo "PHASE 2 FLOW: ALL CHECKS PASSED" || echo "PHASE 2 FLOW: FAILURES"
exit "$FAIL"
