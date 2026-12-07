#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TREO_BIN="${REPO_ROOT}/bin/treo"

PASS_COUNT=0
FAIL_COUNT=0

TEST_TMP="$(mktemp -d "${TMPDIR:-/tmp}/treo-test.XXXXXX")"
MOCK_DIR="${TEST_TMP}/mocks"
mkdir -p "$MOCK_DIR"

cleanup() {
  # Stop any leftover test caffeinate in our isolated state dir
  if [[ -d "${TEST_TMP}/state" ]]; then
    TREO_STATE_DIR="${TEST_TMP}/state" \
    TREO_PMSET_BIN="${MOCK_DIR}/pmset" \
    TREO_SUDO_BIN="${MOCK_DIR}/sudo" \
      "$TREO_BIN" stop >/dev/null 2>&1 || true
  fi
  rm -rf "$TEST_TMP"
}
trap cleanup EXIT

pass() {
  PASS_COUNT=$(( PASS_COUNT + 1 ))
  printf '  ✅ %s\n' "$1"
}

fail() {
  FAIL_COUNT=$(( FAIL_COUNT + 1 ))
  printf '  ❌ %s\n' "$1" >&2
}

assert_eq() {
  local expected="$1"
  local actual="$2"
  local label="$3"
  if [[ "$expected" == "$actual" ]]; then
    pass "$label"
  else
    fail "${label} (expected='${expected}', actual='${actual}')"
  fi
}

assert_contains() {
  local haystack="$1"
  local needle="$2"
  local label="$3"
  if [[ "$haystack" == *"$needle"* ]]; then
    pass "$label"
  else
    fail "${label} (missing '${needle}' in output)"
  fi
}

assert_not_contains() {
  local haystack="$1"
  local needle="$2"
  local label="$3"
  if [[ "$haystack" != *"$needle"* ]]; then
    pass "$label"
  else
    fail "${label} (unexpected '${needle}' in output)"
  fi
}

# Create controllable mock pmset + mock sudo so tests NEVER sleep display or touch real power mode
MOCK_PMSET_LOG="${TEST_TMP}/pmset.log"
MOCK_SUDO_LOG="${TEST_TMP}/sudo.log"
MOCK_PMSET_BATT_FILE="${TEST_TMP}/mock_batt.txt"
MOCK_PMSET_ASSERT_FILE="${TEST_TMP}/mock_assert.txt"
MOCK_PMSET_CUSTOM_FILE="${TEST_TMP}/mock_custom.txt"
MOCK_PMSET_LIVE_FILE="${TEST_TMP}/mock_live.txt"
MOCK_PMSET_CAP_FILE="${TEST_TMP}/mock_cap.txt"
MOCK_SUDO_ALLOW="${TEST_TMP}/mock_sudo_allow.txt"

cat > "${MOCK_DIR}/pmset" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >> "${MOCK_PMSET_LOG}"
if [[ "${1:-}" == "-g" && "${2:-}" == "batt" ]]; then
  cat "${MOCK_PMSET_BATT_FILE}"
  exit 0
fi
if [[ "${1:-}" == "-g" && "${2:-}" == "assertions" ]]; then
  cat "${MOCK_PMSET_ASSERT_FILE}"
  exit 0
fi
if [[ "${1:-}" == "-g" && "${2:-}" == "custom" ]]; then
  cat "${MOCK_PMSET_CUSTOM_FILE}"
  exit 0
fi
if [[ "${1:-}" == "-g" && "${2:-}" == "cap" ]]; then
  cat "${MOCK_PMSET_CAP_FILE}"
  exit 0
fi
if [[ "${1:-}" == "-g" && $# -eq 1 ]]; then
  cat "${MOCK_PMSET_LIVE_FILE}"
  exit 0
fi
if [[ "${1:-}" == "-a" && "${2:-}" == "lowpowermode" && "${3:-}" == "1" ]]; then
  exit 0
fi
if [[ "${1:-}" == "displaysleepnow" ]]; then
  exit 0
fi
exit 0
EOF
chmod +x "${MOCK_DIR}/pmset"

cat > "${MOCK_DIR}/sudo" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >> "${MOCK_SUDO_LOG}"
allow="$(cat "${MOCK_SUDO_ALLOW}" 2>/dev/null || echo "1")"
if [[ "${1:-}" == "-n" ]]; then
  shift
fi
if [[ "$allow" != "1" ]]; then
  exit 1
fi
exec "$@"
EOF
chmod +x "${MOCK_DIR}/sudo"

reset_mocks() {
  : > "$MOCK_PMSET_LOG"
  : > "$MOCK_SUDO_LOG"
  echo "1" > "$MOCK_SUDO_ALLOW"
  cat > "$MOCK_PMSET_BATT_FILE" <<'EOF'
Now drawing from 'AC Power'
 -InternalBattery-0 (id=1)	85%; charged; 0:00 remaining present: true
EOF
  cat > "$MOCK_PMSET_ASSERT_FILE" <<'EOF'
Assertion status system-wide:
   PreventUserIdleDisplaySleep    0
EOF
  cat > "$MOCK_PMSET_CUSTOM_FILE" <<'EOF'
Battery Power:
 powermode            1
AC Power:
 powermode            0
EOF
  cat > "$MOCK_PMSET_LIVE_FILE" <<'EOF'
Currently in use:
 powermode            0
EOF
  cat > "$MOCK_PMSET_CAP_FILE" <<'EOF'
Capabilities for Battery Power:
 displaysleep
 lowpowermode
 highpowermode
EOF
}

run_treo() {
  MOCK_PMSET_LOG="$MOCK_PMSET_LOG" \
  MOCK_SUDO_LOG="$MOCK_SUDO_LOG" \
  MOCK_PMSET_BATT_FILE="$MOCK_PMSET_BATT_FILE" \
  MOCK_PMSET_ASSERT_FILE="$MOCK_PMSET_ASSERT_FILE" \
  MOCK_PMSET_CUSTOM_FILE="$MOCK_PMSET_CUSTOM_FILE" \
  MOCK_PMSET_LIVE_FILE="$MOCK_PMSET_LIVE_FILE" \
  MOCK_PMSET_CAP_FILE="$MOCK_PMSET_CAP_FILE" \
  MOCK_SUDO_ALLOW="$MOCK_SUDO_ALLOW" \
  TREO_STATE_DIR="${TEST_TMP}/state" \
  TREO_PMSET_BIN="${MOCK_DIR}/pmset" \
  TREO_SUDO_BIN="${MOCK_DIR}/sudo" \
  TREO_SUDOERS_FILE="${TEST_TMP}/fake-sudoers" \
  "$TREO_BIN" "$@"
}

echo "=== 1. Syntax checks (Bash 3.2) ==="
bash -n "$TREO_BIN" "${REPO_ROOT}/install.sh" "${REPO_ROOT}/uninstall.sh" "${REPO_ROOT}/tests/test_treo.sh"
pass "bash -n passes on all scripts"

echo "=== 2. Help, Version & CLI Argument Validation ==="
reset_mocks
out="$(run_treo --help)"
assert_contains "$out" "treo <thời_lượng>" "--help prints usage"
assert_contains "$out" "setup-lowpower" "--help documents setup-lowpower"

out="$(run_treo --version)"
assert_contains "$out" "treo 1.2.0" "--version prints 1.2.0"

for bad_args in "abc" "-3" "1h2h" "30m1h" "." "0.00001" "721" "--unknown" "stop 3" "status -n" "status -L" "3 4" "--delay 99 3" "--delay -1 3" "--help 3" "--no-off" "--no-low-power" "setup-lowpower 3" "remove-lowpower -n"; do
  # shellcheck disable=SC2086
  if run_treo $bad_args >/dev/null 2>&1; then
    fail "Expected failure for invalid args: '$bad_args'"
  else
    pass "Rejects invalid args: '$bad_args'"
  fi
done

echo "=== 3. Duration Parsing, Locale Resilience & Real caffeinate Assertions ==="
reset_mocks

out="$(run_treo 3 --no-off)"
assert_contains "$out" "3 giờ 00 phút" "treo 3 --no-off formats duration"
assert_contains "$out" "Low Power Mode (đã tự động bật" "treo 3 enables Low Power Mode automatically"
assert_contains "$(cat "$MOCK_PMSET_LOG")" "-a lowpowermode 1" "Calls pmset -a lowpowermode 1"
assert_eq "" "$(grep displaysleepnow "$MOCK_PMSET_LOG" || true)" "--no-off does not call displaysleepnow"

pid1="$(awk -F= '$1=="PID"{print $2}' "${TEST_TMP}/state/state")"
secs1="$(awk -F= '$1=="SECONDS"{print $2}' "${TEST_TMP}/state/state")"
assert_eq "10800" "$secs1" "treo 3 stores 10800 seconds"

real_asserts="$(/usr/bin/pmset -g assertions)"
assert_contains "$real_asserts" "pid ${pid1}(caffeinate)" "Real macOS pmset lists active caffeinate PID"
assert_contains "$real_asserts" "PreventUserIdleSystemSleep" "Real macOS pmset shows PreventUserIdleSystemSleep"

out="$(run_treo status)"
assert_contains "$out" "Đang treo máy" "treo status reports active"
assert_contains "$out" "PID ${pid1}" "treo status shows active PID"
assert_contains "$out" "Chế độ nguồn" "treo status displays current power mode"

out="$(LC_ALL=vi_VN.UTF-8 run_treo 1,5 --no-off)"
assert_contains "$out" "1 giờ 30 phút" "Vietnamese comma decimal 1,5 under vi_VN.UTF-8 works"
pid2="$(awk -F= '$1=="PID"{print $2}' "${TEST_TMP}/state/state")"
secs2="$(awk -F= '$1=="SECONDS"{print $2}' "${TEST_TMP}/state/state")"
assert_eq "5400" "$secs2" "treo 1,5 stores 5400 seconds"
if kill -0 "$pid1" 2>/dev/null; then
  fail "Previous PID ${pid1} was not stopped when replaced"
else
  pass "Previous PID ${pid1} cleanly stopped on replacement"
fi

run_treo 1h30m15s --no-off >/dev/null
assert_eq "5415" "$(awk -F= '$1=="SECONDS"{print $2}' "${TEST_TMP}/state/state")" "1h30m15s -> 5415s"

run_treo 08 --no-off >/dev/null
assert_eq "28800" "$(awk -F= '$1=="SECONDS"{print $2}' "${TEST_TMP}/state/state")" "08 (octal trap) -> 28800s"

run_treo .5 --no-off >/dev/null
assert_eq "1800" "$(awk -F= '$1=="SECONDS"{print $2}' "${TEST_TMP}/state/state")" ".5 -> 1800s"

run_treo 2H15M --no-off >/dev/null
assert_eq "8100" "$(awk -F= '$1=="SECONDS"{print $2}' "${TEST_TMP}/state/state")" "2H15M uppercase -> 8100s"

# Stop does NOT turn off Low Power Mode (keeps Low Power Mode as requested)
: > "$MOCK_PMSET_LOG"
out="$(run_treo 0)"
assert_contains "$out" "Đã dừng chế độ treo" "treo 0 stops active session"
assert_eq "" "$(grep 'lowpowermode 0' "$MOCK_PMSET_LOG" || true)" "treo stop preserves Low Power Mode (no auto-revert)"

out="$(run_treo stop)"
assert_contains "$out" "không có phiên treo" "treo stop is idempotent when idle"

echo "=== 4. Auto Low Power Mode Edge Cases ==="

# 4a. Already in Low Power Mode on both Battery & AC -> skips sudo pmset entirely!
reset_mocks
cat > "$MOCK_PMSET_CUSTOM_FILE" <<'EOF'
Battery Power:
 powermode            1
AC Power:
 powermode            1
EOF
cat > "$MOCK_PMSET_LIVE_FILE" <<'EOF'
Currently in use:
 powermode            1
EOF
out="$(run_treo 1 --no-off)"
assert_contains "$out" "đã bật sẵn" "Detects Low Power Mode already active on both Battery & AC"
assert_eq "" "$(cat "$MOCK_SUDO_LOG")" "Skips sudo when Low Power Mode is already enabled"
run_treo stop >/dev/null

# 4b. --no-low-power (-L) opt-out flag skips enabling Low Power Mode
reset_mocks
out="$(run_treo 1 --no-off -L)"
assert_contains "$out" "--no-low-power" "-L / --no-low-power reports opt-out"
assert_eq "" "$(grep 'lowpowermode 1' "$MOCK_PMSET_LOG" || true)" "-L does not call pmset lowpowermode 1"
run_treo stop >/dev/null

# 4c. Graceful degradation when non-interactive sudo fails
reset_mocks
echo "0" > "$MOCK_SUDO_ALLOW"
out="$(run_treo 1 --no-off </dev/null)"
assert_contains "$out" "setup-lowpower" "Prints setup-lowpower hint when sudo -n fails"
assert_contains "$out" "Đã bật treo máy" "Still keeps Mac awake when Low Power Mode sudo fails"
run_treo stop >/dev/null

# 4d. Unsupported Mac (no lowpowermode capability) handled cleanly
reset_mocks
cat > "$MOCK_PMSET_CUSTOM_FILE" <<'EOF'
AC Power:
 sleep 10
EOF
cat > "$MOCK_PMSET_LIVE_FILE" <<'EOF'
Currently in use:
 sleep 10
EOF
cat > "$MOCK_PMSET_CAP_FILE" <<'EOF'
Capabilities for AC Power:
 displaysleep
 sleep
EOF
out="$(run_treo 1 --no-off)"
assert_contains "$out" "Không hỗ trợ trên máy này" "Handles Macs without Low Power Mode capability"
assert_eq "" "$(cat "$MOCK_SUDO_LOG")" "Does not call sudo on Macs without Low Power Mode"
run_treo stop >/dev/null

echo "=== 5. Display Sleep Trigger & Ctrl+C Countdown Rollback ==="
reset_mocks
run_treo 30s --delay 0.2 >/dev/null
assert_contains "$(cat "$MOCK_PMSET_LOG")" "displaysleepnow" "treo invokes pmset displaysleepnow after delay"
run_treo stop >/dev/null

# SIGTERM during countdown must cancel caffeinate AND skip displaysleepnow
reset_mocks
MOCK_PMSET_LOG="$MOCK_PMSET_LOG" \
MOCK_SUDO_LOG="$MOCK_SUDO_LOG" \
MOCK_PMSET_BATT_FILE="$MOCK_PMSET_BATT_FILE" \
MOCK_PMSET_ASSERT_FILE="$MOCK_PMSET_ASSERT_FILE" \
MOCK_PMSET_CUSTOM_FILE="$MOCK_PMSET_CUSTOM_FILE" \
MOCK_PMSET_LIVE_FILE="$MOCK_PMSET_LIVE_FILE" \
MOCK_PMSET_CAP_FILE="$MOCK_PMSET_CAP_FILE" \
MOCK_SUDO_ALLOW="$MOCK_SUDO_ALLOW" \
TREO_STATE_DIR="${TEST_TMP}/state" \
TREO_PMSET_BIN="${MOCK_DIR}/pmset" \
TREO_SUDO_BIN="${MOCK_DIR}/sudo" \
"$TREO_BIN" 1 --delay 5 >"${TEST_TMP}/sigterm.out" 2>&1 &
treo_bg_pid=$!
LC_ALL=C sleep 0.4
kill -TERM "$treo_bg_pid" 2>/dev/null || true
set +e
wait "$treo_bg_pid"
rc=$?
set -e
assert_eq "130" "$rc" "SIGTERM during countdown exits 130"
assert_eq "" "$(grep displaysleepnow "$MOCK_PMSET_LOG" || true)" "SIGTERM skips displaysleepnow"
if [[ -f "${TEST_TMP}/state/state" ]]; then
  fail "State file still present after SIGTERM rollback"
else
  pass "SIGTERM cleanly rolled back caffeinate and removed state file"
fi

# Real interactive Ctrl+C (SIGINT in a PTY) during countdown
if command -v python3 >/dev/null 2>&1; then
  reset_mocks
  set +e
  MOCK_PMSET_LOG="$MOCK_PMSET_LOG" \
  MOCK_SUDO_LOG="$MOCK_SUDO_LOG" \
  MOCK_PMSET_BATT_FILE="$MOCK_PMSET_BATT_FILE" \
  MOCK_PMSET_ASSERT_FILE="$MOCK_PMSET_ASSERT_FILE" \
  MOCK_PMSET_CUSTOM_FILE="$MOCK_PMSET_CUSTOM_FILE" \
  MOCK_PMSET_LIVE_FILE="$MOCK_PMSET_LIVE_FILE" \
  MOCK_PMSET_CAP_FILE="$MOCK_PMSET_CAP_FILE" \
  MOCK_SUDO_ALLOW="$MOCK_SUDO_ALLOW" \
  TREO_STATE_DIR="${TEST_TMP}/state" \
  TREO_PMSET_BIN="${MOCK_DIR}/pmset" \
  TREO_SUDO_BIN="${MOCK_DIR}/sudo" \
  TREO_BIN="$TREO_BIN" \
  python3 - <<'PY'
import os, pty, select, sys, time

pid, fd = pty.fork()
if pid == 0:
    os.execv(os.environ["TREO_BIN"], [os.environ["TREO_BIN"], "1", "--delay", "5"])

buf = b""
deadline = time.time() + 3.0
sent_ctrl_c = False
while time.time() < deadline:
    r, _, _ = select.select([fd], [], [], 0.1)
    if r:
        try:
            chunk = os.read(fd, 4096)
            if not chunk:
                break
            buf += chunk
        except OSError:
            break
    if (not sent_ctrl_c) and (b"Ctrl+C" in buf):
        os.write(fd, b"\x03")
        sent_ctrl_c = True

_, status = os.waitpid(pid, 0)
os.close(fd)
if os.WIFEXITED(status):
    sys.exit(os.WEXITSTATUS(status))
sys.exit(128 + os.WTERMSIG(status))
PY
  pty_rc=$?
  set -e
  assert_eq "130" "$pty_rc" "Real PTY Ctrl+C (SIGINT) during countdown exits 130"
  assert_eq "" "$(grep displaysleepnow "$MOCK_PMSET_LOG" || true)" "Real PTY Ctrl+C skips displaysleepnow"
  if [[ -f "${TEST_TMP}/state/state" ]]; then
    fail "State file still present after PTY Ctrl+C rollback"
  else
    pass "Real PTY Ctrl+C cleanly rolled back caffeinate and removed state file"
  fi
fi

echo "=== 6. Safety: Corrupted State, PID Reuse Guard & Stale Lock Recovery ==="
reset_mocks
mkdir -p "${TEST_TMP}/state"

printf 'PID=notanumber\nEND_EPOCH=bogus\n' > "${TEST_TMP}/state/state"
out="$(run_treo status)"
assert_contains "$out" "Không có phiên treo" "Corrupted state file handled gracefully"
if [[ -f "${TEST_TMP}/state/state" ]]; then
  fail "Corrupted state file was not cleaned up"
else
  pass "Corrupted state file automatically cleaned up"
fi

cat > "${TEST_TMP}/state/state" <<EOF
PID=$$
START_EPOCH=$(date +%s)
END_EPOCH=$(( $(date +%s) + 3600 ))
SECONDS=3600
LABEL=1 giờ
EOF
out="$(run_treo stop)"
assert_contains "$out" "không có phiên treo" "PID reuse guard refuses to kill non-caffeinate PID"

mkdir -p "${TEST_TMP}/state/lock.d"
printf '999999\n' > "${TEST_TMP}/state/lock.d/pid"
run_treo 15s --no-off >/dev/null
pass "Recovered stale lock directory owned by dead PID"
run_treo stop >/dev/null

echo "=== 7. Battery & Display Assertion Warnings ==="
reset_mocks

cat > "$MOCK_PMSET_BATT_FILE" <<'EOF'
Now drawing from 'Battery Power'
 -InternalBattery-0 (id=1)	18%; discharging; 0:45 remaining present: true
EOF
out="$(run_treo 2 --no-off)"
assert_contains "$out" "Pin đang thấp (18%)" "Warns when battery < 25%"
run_treo stop >/dev/null

cat > "$MOCK_PMSET_BATT_FILE" <<'EOF'
Now drawing from 'Battery Power'
 -InternalBattery-0 (id=1)	42%; discharging; 2:10 remaining present: true
EOF
out="$(run_treo 6 --no-off)"
assert_contains "$out" "cân nhắc cắm sạc" "Hints plugging in for >=4h session when battery < 50%"
run_treo stop >/dev/null

cat > "$MOCK_PMSET_BATT_FILE" <<'EOF'
Now drawing from 'AC Power'
EOF
out="$(run_treo status)"
assert_contains "$out" "Đang dùng nguồn AC" "Handles desktop Mac without battery percentage"
assert_not_contains "$out" "(?)" "No '(?)' artifact on desktop Mac"

cat > "$MOCK_PMSET_ASSERT_FILE" <<'EOF'
Listed by owning process:
   pid 41150(Antigravity): [0x1] 01:00:00 NoDisplaySleepAssertion named: "Electron"
   pid 9999(Google Chrome): [0x2] 00:10:00 PreventUserIdleDisplaySleep named: "Video"
   pid 358(powerd): [0x3] 00:05:00 InternalPreventDisplaySleep named: "delay"
EOF
out="$(run_treo 1 --no-off)"
assert_contains "$out" "Antigravity đang bật 'Keep computer awake'" "Warns on Antigravity NoDisplaySleepAssertion"
assert_contains "$out" "Google Chrome" "Warns on third-party display sleep blocker"
assert_not_contains "$out" "powerd" "Ignores internal powerd entry"
run_treo stop >/dev/null

echo "=== 8. Installer & Uninstaller ==="
PREFIX_LINK="${TEST_TMP}/prefix-link"
PREFIX_COPY="${TEST_TMP}/prefix-copy"

"${REPO_ROOT}/install.sh" --prefix "$PREFIX_LINK" >/dev/null
[[ -L "${PREFIX_LINK}/treo" ]] && pass "install.sh --link creates symlink" || fail "install.sh --link did not create symlink"

"${REPO_ROOT}/install.sh" --copy --prefix "$PREFIX_COPY" >/dev/null
[[ -f "${PREFIX_COPY}/treo" && ! -L "${PREFIX_COPY}/treo" && -x "${PREFIX_COPY}/treo" ]] \
  && pass "install.sh --copy installs executable copy" || fail "install.sh --copy failed"

TREO_STATE_DIR="${TEST_TMP}/state-uninst" TREO_SUDOERS_FILE="${TEST_TMP}/no-such-sudoers" \
  "${REPO_ROOT}/uninstall.sh" --prefix "$PREFIX_LINK" >/dev/null
[[ ! -e "${PREFIX_LINK}/treo" && ! -L "${PREFIX_LINK}/treo" ]] \
  && pass "uninstall.sh removes installed binary" || fail "uninstall.sh failed to remove symlink"

echo ""
echo "========================================"
printf 'PASSED: %d | FAILED: %d\n' "$PASS_COUNT" "$FAIL_COUNT"
echo "========================================"
(( FAIL_COUNT == 0 ))
