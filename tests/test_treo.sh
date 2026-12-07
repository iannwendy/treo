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
  if [[ -d "${TEST_TMP}/state" ]]; then
    TREO_STATE_DIR="${TEST_TMP}/state" \
    TREO_PMSET_BIN="${MOCK_DIR}/pmset" \
    TREO_SUDO_BIN="${MOCK_DIR}/sudo" \
    TREO_OSASCRIPT_BIN="${MOCK_DIR}/osascript" \
    TREO_NO_NOTIFY="1" \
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

# Controllable mock pmset, sudo, and osascript (zero real display sleep / audio / power mutations)
MOCK_PMSET_LOG="${TEST_TMP}/pmset.log"
MOCK_SUDO_LOG="${TEST_TMP}/sudo.log"
MOCK_OSASCRIPT_LOG="${TEST_TMP}/osascript.log"
MOCK_PMSET_BATT_FILE="${TEST_TMP}/mock_batt.txt"
MOCK_PMSET_ASSERT_FILE="${TEST_TMP}/mock_assert.txt"
MOCK_PMSET_CUSTOM_FILE="${TEST_TMP}/mock_custom.txt"
MOCK_PMSET_LIVE_FILE="${TEST_TMP}/mock_live.txt"
MOCK_PMSET_CAP_FILE="${TEST_TMP}/mock_cap.txt"
MOCK_SUDO_ALLOW="${TEST_TMP}/mock_sudo_allow.txt"
MOCK_MUTED_STATE="${TEST_TMP}/mock_muted.txt"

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

cat > "${MOCK_DIR}/osascript" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >> "${MOCK_OSASCRIPT_LOG}"
script="${2:-}"
case "$script" in
  *"output muted of"*)
    cat "${MOCK_MUTED_STATE}"
    ;;
  *"set volume with output muted"*)
    echo "true" > "${MOCK_MUTED_STATE}"
    ;;
  *"set volume without output muted"*)
    echo "false" > "${MOCK_MUTED_STATE}"
    ;;
esac
exit 0
EOF
chmod +x "${MOCK_DIR}/osascript"

reset_mocks() {
  : > "$MOCK_PMSET_LOG"
  : > "$MOCK_SUDO_LOG"
  : > "$MOCK_OSASCRIPT_LOG"
  echo "1" > "$MOCK_SUDO_ALLOW"
  echo "false" > "$MOCK_MUTED_STATE"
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
  MOCK_OSASCRIPT_LOG="$MOCK_OSASCRIPT_LOG" \
  MOCK_PMSET_BATT_FILE="$MOCK_PMSET_BATT_FILE" \
  MOCK_PMSET_ASSERT_FILE="$MOCK_PMSET_ASSERT_FILE" \
  MOCK_PMSET_CUSTOM_FILE="$MOCK_PMSET_CUSTOM_FILE" \
  MOCK_PMSET_LIVE_FILE="$MOCK_PMSET_LIVE_FILE" \
  MOCK_PMSET_CAP_FILE="$MOCK_PMSET_CAP_FILE" \
  MOCK_SUDO_ALLOW="$MOCK_SUDO_ALLOW" \
  MOCK_MUTED_STATE="$MOCK_MUTED_STATE" \
  TREO_STATE_DIR="${TEST_TMP}/state" \
  TREO_PMSET_BIN="${MOCK_DIR}/pmset" \
  TREO_SUDO_BIN="${MOCK_DIR}/sudo" \
  TREO_OSASCRIPT_BIN="${MOCK_DIR}/osascript" \
  TREO_SUDOERS_FILE="${TEST_TMP}/fake-sudoers" \
  TREO_BATT_POLL_INTERVAL="${TREO_BATT_POLL_INTERVAL:-1}" \
  TREO_PID_POLL_INTERVAL="${TREO_PID_POLL_INTERVAL:-1}" \
  TREO_NO_NOTIFY="${TREO_TEST_NO_NOTIFY:-0}" \
  "$TREO_BIN" "$@"
}

echo "=== 1. Syntax checks (Bash 3.2, Zsh completion, Ruby Formula) ==="
/bin/bash -n "$TREO_BIN" "${REPO_ROOT}/install.sh" "${REPO_ROOT}/uninstall.sh" "${REPO_ROOT}/tests/test_treo.sh" \
  "${REPO_ROOT}"/integrations/raycast/*.sh "${REPO_ROOT}"/integrations/swiftbar/*.sh
pass "bash -n passes on all scripts and integrations"
if command -v zsh >/dev/null 2>&1; then
  zsh -n "${REPO_ROOT}/completions/_treo"
  pass "zsh -n passes on completions/_treo"
fi
if command -v ruby >/dev/null 2>&1; then
  ruby -c "${REPO_ROOT}/Formula/treo.rb" >/dev/null
  pass "ruby -c passes on Formula/treo.rb"
fi

echo "=== 2. Help, Version & CLI Argument Validation ==="
reset_mocks
out="$(run_treo --help)"
assert_contains "$out" "treo <thời_lượng>" "--help prints usage"
assert_contains "$out" "--min-battery" "--help documents --min-battery"
assert_contains "$out" "--until" "--help documents --until"
assert_contains "$out" "treo log" "--help documents treo log"

out="$(run_treo --version)"
assert_contains "$out" "treo 2.0.0" "--version prints 2.0.0"

for bad_args in \
  "abc" "-3" "1h2h" "30m1h" "." "0.00001" "721" "--unknown" \
  "stop 3" "status -n" "status -L" "3 4" "--delay 99 3" "--delay -1 3" \
  "--help 3" "--no-off" "--no-low-power" "setup-lowpower 3" "remove-lowpower -n" \
  "25:00" "12:99" "--until 99:00" "-b 0 3" "-b 99 3" "-b abc 3" \
  "+" "+abc" "--pid 999999" "lowpower bad" "lowpower on -z" "log 0" "log 999" "log foo"; do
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

: > "$MOCK_PMSET_LOG"
out="$(run_treo 0)"
assert_contains "$out" "Đã dừng chế độ treo" "treo 0 stops active session"
assert_eq "" "$(grep 'lowpowermode 0' "$MOCK_PMSET_LOG" || true)" "Default treo stop keeps Low Power Mode"

out="$(run_treo stop)"
assert_contains "$out" "không có phiên treo" "treo stop is idempotent when idle"

echo "=== 4. Until Clock (HH:MM) & Quick Extend (+1, +30m) ==="
reset_mocks

if run_treo +1 --no-off >/dev/null 2>&1; then
  fail "treo +1 should fail when no active session exists"
else
  pass "treo +1 fails cleanly when idle"
fi

out="$(run_treo 23:59 --no-off)"
assert_contains "$out" "đến 23:59" "Shorthand HH:MM (treo 23:59) works"

out="$(run_treo --until 07:00 --no-off)"
assert_contains "$out" "đến 07:00" "Explicit --until 07:00 works"

run_treo 1 --no-off -r -b 15 -m >/dev/null
orig_start="$(awk -F= '$1=="START_EPOCH"{print $2}' "${TEST_TMP}/state/state")"
out="$(run_treo +30m --no-off)"
assert_contains "$out" "Đã gia hạn treo máy" "treo +30m extends active session"
ext_secs="$(awk -F= '$1=="SECONDS"{print $2}' "${TEST_TMP}/state/state")"
ext_start="$(awk -F= '$1=="START_EPOCH"{print $2}' "${TEST_TMP}/state/state")"
ext_restore="$(awk -F= '$1=="RESTORE_POWER"{print $2}' "${TEST_TMP}/state/state")"
ext_minb="$(awk -F= '$1=="MIN_BATTERY"{print $2}' "${TEST_TMP}/state/state")"
ext_muted="$(awk -F= '$1=="MUTED"{print $2}' "${TEST_TMP}/state/state")"
if (( ext_secs >= 5390 && ext_secs <= 5410 )); then
  pass "Extended duration is ~5400s (${ext_secs}s)"
else
  fail "Expected extended duration ~5400s, got ${ext_secs}s"
fi
assert_eq "$orig_start" "$ext_start" "Extend preserves original START_EPOCH"
assert_eq "1" "$ext_restore" "Extend preserves --restore-power"
assert_eq "15" "$ext_minb" "Extend preserves --min-battery"
assert_eq "1" "$ext_muted" "Extend preserves --mute"
run_treo stop >/dev/null

echo "=== 5. Low Power Mode Subcommands, Opt-Out & --restore-power ==="
reset_mocks

out="$(run_treo lowpower status)"
assert_contains "$out" "Chế độ nguồn hiện tại" "treo lowpower status works"
assert_contains "$out" "Khi dùng Pin (-b)" "treo lowpower status shows Battery profile"
assert_contains "$out" "Khi cắm Sạc  (-c)" "treo lowpower status shows AC profile"

: > "$MOCK_PMSET_LOG"
out="$(run_treo lowpower off -c)"
assert_contains "$out" "Đã TẮT Low Power Mode" "treo lowpower off -c succeeds"
assert_contains "$(cat "$MOCK_PMSET_LOG")" "-c lowpowermode 0" "treo lowpower off -c calls pmset -c lowpowermode 0"

: > "$MOCK_PMSET_LOG"
out="$(run_treo lowpower on -a)"
assert_contains "$out" "Đã BẬT Low Power Mode" "treo lowpower on -a succeeds"
assert_contains "$(cat "$MOCK_PMSET_LOG")" "-a lowpowermode 1" "treo lowpower on -a calls pmset -a lowpowermode 1"

# --restore-power restores previous Battery(1) & AC(0) on stop
reset_mocks
run_treo 1 --no-off -r >/dev/null
: > "$MOCK_PMSET_LOG"
out="$(run_treo stop)"
assert_contains "$out" "khôi phục chế độ nguồn" "treo stop announces power mode restore with -r"
assert_contains "$(cat "$MOCK_PMSET_LOG")" "-c lowpowermode 0" "-r restores AC lowpowermode 0"

# Natural timer expiry restores power mode & sends notification via watchdog
reset_mocks
run_treo 1s --no-off -r >/dev/null
LC_ALL=C sleep 2.5
if [[ -f "${TEST_TMP}/state/state" ]]; then
  fail "Watchdog did not clear state after natural expiry"
else
  pass "Watchdog finalized session & cleared state on natural expiry"
fi
assert_contains "$(cat "$MOCK_PMSET_LOG")" "-c lowpowermode 0" "Watchdog restored AC power mode on natural expiry"
assert_contains "$(cat "$MOCK_OSASCRIPT_LOG")" "display notification" "Watchdog sent macOS notification on natural expiry"

# Already enabled on both Battery & AC skips sudo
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

# -L opt-out
reset_mocks
out="$(run_treo 1 --no-off -L)"
assert_contains "$out" "--no-low-power" "-L / --no-low-power reports opt-out"
assert_eq "" "$(grep 'lowpowermode 1' "$MOCK_PMSET_LOG" || true)" "-L does not call pmset lowpowermode 1"
run_treo stop >/dev/null

# Graceful degradation when sudo fails
reset_mocks
echo "0" > "$MOCK_SUDO_ALLOW"
out="$(run_treo 1 --no-off </dev/null)"
assert_contains "$out" "setup-lowpower" "Prints setup-lowpower hint when sudo -n fails"
assert_contains "$out" "Đã bật treo máy" "Still keeps Mac awake when Low Power Mode sudo fails"
run_treo stop >/dev/null

echo "=== 6. Battery Protection Watchdog (--min-battery) ==="
reset_mocks

# Refuse start if battery already <= threshold on Battery Power
cat > "$MOCK_PMSET_BATT_FILE" <<'EOF'
Now drawing from 'Battery Power'
 -InternalBattery-0 (id=1)	14%; discharging; 0:30 remaining present: true
EOF
if run_treo 2 --no-off -b 15 >/dev/null 2>&1; then
  fail "Should refuse start when battery (14%) <= --min-battery (15%)"
else
  pass "Refuses start when battery already <= --min-battery"
fi

# Start at 40% battery, then drop to 12% -> watchdog must stop caffeinate & notify!
cat > "$MOCK_PMSET_BATT_FILE" <<'EOF'
Now drawing from 'Battery Power'
 -InternalBattery-0 (id=1)	40%; discharging; 2:00 remaining present: true
EOF
run_treo 2 --no-off -b 15 >/dev/null
batt_caff_pid="$(awk -F= '$1=="PID"{print $2}' "${TEST_TMP}/state/state")"
cat > "$MOCK_PMSET_BATT_FILE" <<'EOF'
Now drawing from 'Battery Power'
 -InternalBattery-0 (id=1)	12%; discharging; 0:25 remaining present: true
EOF
LC_ALL=C sleep 2.2
if kill -0 "$batt_caff_pid" 2>/dev/null; then
  fail "Watchdog did not stop caffeinate when battery dropped below --min-battery"
else
  pass "Watchdog automatically stopped caffeinate when battery dropped to 12% <= 15%"
fi
assert_contains "$(cat "$MOCK_OSASCRIPT_LOG")" "Bảo vệ pin" "Watchdog sent low-battery notification"
out="$(run_treo log 5)"
assert_contains "$out" "pin thấp" "treo log recorded low_battery stop reason"
assert_contains "$out" "40%→12%" "treo log recorded battery drain 40%→12%"

# Low battery threshold does NOT trip when on AC Power
reset_mocks
cat > "$MOCK_PMSET_BATT_FILE" <<'EOF'
Now drawing from 'AC Power'
 -InternalBattery-0 (id=1)	10%; charging; 1:00 remaining present: true
EOF
run_treo 1 --no-off -b 15 >/dev/null
LC_ALL=C sleep 1.5
out="$(run_treo status)"
assert_contains "$out" "Đang treo máy" "--min-battery does NOT trip while plugged into AC Power"
run_treo stop >/dev/null

echo "=== 7. Audio Mute (--mute) Preserve & Restore ==="
reset_mocks
echo "false" > "$MOCK_MUTED_STATE"
run_treo 1 --no-off -m >/dev/null
assert_eq "true" "$(cat "$MOCK_MUTED_STATE")" "--mute mutes audio output"
out="$(run_treo stop)"
assert_eq "false" "$(cat "$MOCK_MUTED_STATE")" "treo stop unmutes audio when previously unmuted"
assert_contains "$out" "bật lại âm thanh" "treo stop prints unmute notice"

# If already muted before treo, treo stop must NOT unmute
reset_mocks
echo "true" > "$MOCK_MUTED_STATE"
run_treo 1 --no-off -m >/dev/null
assert_eq "true" "$(cat "$MOCK_MUTED_STATE")" "--mute keeps audio muted"
run_treo stop >/dev/null
assert_eq "true" "$(cat "$MOCK_MUTED_STATE")" "treo stop does NOT unmute if already muted beforehand"

echo "=== 8. Process Tracking (--pid) & Command Wrapper (treo -- <cmd>) ==="
reset_mocks

sleep 2 &
watched_pid=$!
out="$(run_treo --pid "$watched_pid" --no-off)"
assert_contains "$out" "bám theo PID ${watched_pid}" "treo --pid starts tracking target PID"
out="$(run_treo status)"
assert_contains "$out" "Bám theo PID ${watched_pid}" "treo status reports PID tracking mode"

# Extend must be rejected in --pid mode
if run_treo +1 --no-off >/dev/null 2>&1; then
  fail "treo +1 should fail in --pid mode"
else
  pass "treo +1 cleanly rejected in --pid mode"
fi

wait "$watched_pid" || true
LC_ALL=C sleep 2.2
if [[ -f "${TEST_TMP}/state/state" ]]; then
  fail "Watchdog did not finalize session after tracked PID exited"
else
  pass "Watchdog auto-finalized session after tracked PID exited"
fi
assert_contains "$(run_treo log 5)" "PID xong" "treo log recorded pid_exited reason"

# Command wrapper: exit 0
reset_mocks
out="$(run_treo -- /bin/sh -c 'echo HELLO_FROM_CMD; exit 0')"
assert_contains "$out" "HELLO_FROM_CMD" "treo -- <cmd> forwards stdout"
assert_contains "$(run_treo log 5)" "lệnh xong" "treo log recorded cmd_done"

# Command wrapper: non-zero exit code preserved + mute restored
reset_mocks
echo "false" > "$MOCK_MUTED_STATE"
set +e
run_treo -m -- /bin/sh -c 'exit 42' >/dev/null 2>&1
cmd_rc=$?
set -e
assert_eq "42" "$cmd_rc" "treo -- <cmd> preserves exact non-zero exit code (42)"
assert_eq "false" "$(cat "$MOCK_MUTED_STATE")" "treo -- <cmd> restores audio mute even on non-zero exit"
assert_contains "$(run_treo log 5)" "lệnh lỗi" "treo log recorded cmd_failed"

echo "=== 9. Session Log Clear ==="
out="$(run_treo log clear)"
assert_contains "$out" "Đã xóa lịch sử" "treo log clear clears history"
out="$(run_treo log)"
assert_contains "$out" "Chưa có lịch sử" "treo log reports empty after clear"

echo "=== 10. Display Sleep Trigger & Ctrl+C / SIGTERM Countdown Rollback ==="
reset_mocks
run_treo 30s --delay 0.2 >/dev/null
assert_contains "$(cat "$MOCK_PMSET_LOG")" "displaysleepnow" "treo invokes pmset displaysleepnow after delay"
run_treo stop >/dev/null

reset_mocks
MOCK_PMSET_LOG="$MOCK_PMSET_LOG" \
MOCK_SUDO_LOG="$MOCK_SUDO_LOG" \
MOCK_OSASCRIPT_LOG="$MOCK_OSASCRIPT_LOG" \
MOCK_PMSET_BATT_FILE="$MOCK_PMSET_BATT_FILE" \
MOCK_PMSET_ASSERT_FILE="$MOCK_PMSET_ASSERT_FILE" \
MOCK_PMSET_CUSTOM_FILE="$MOCK_PMSET_CUSTOM_FILE" \
MOCK_PMSET_LIVE_FILE="$MOCK_PMSET_LIVE_FILE" \
MOCK_PMSET_CAP_FILE="$MOCK_PMSET_CAP_FILE" \
MOCK_SUDO_ALLOW="$MOCK_SUDO_ALLOW" \
MOCK_MUTED_STATE="$MOCK_MUTED_STATE" \
TREO_STATE_DIR="${TEST_TMP}/state" \
TREO_PMSET_BIN="${MOCK_DIR}/pmset" \
TREO_SUDO_BIN="${MOCK_DIR}/sudo" \
TREO_OSASCRIPT_BIN="${MOCK_DIR}/osascript" \
"$TREO_BIN" 1 --delay 5 >"${TEST_TMP}/sigterm.out" 2>&1 &
treo_bg_pid=$!
wait_ready=0
while (( wait_ready < 40 )); do
  if grep -q "Ctrl+C" "${TEST_TMP}/sigterm.out" 2>/dev/null; then
    break
  fi
  LC_ALL=C sleep 0.1
  wait_ready=$(( wait_ready + 1 ))
done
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

if command -v python3 >/dev/null 2>&1; then
  reset_mocks
  set +e
  MOCK_PMSET_LOG="$MOCK_PMSET_LOG" \
  MOCK_SUDO_LOG="$MOCK_SUDO_LOG" \
  MOCK_OSASCRIPT_LOG="$MOCK_OSASCRIPT_LOG" \
  MOCK_PMSET_BATT_FILE="$MOCK_PMSET_BATT_FILE" \
  MOCK_PMSET_ASSERT_FILE="$MOCK_PMSET_ASSERT_FILE" \
  MOCK_PMSET_CUSTOM_FILE="$MOCK_PMSET_CUSTOM_FILE" \
  MOCK_PMSET_LIVE_FILE="$MOCK_PMSET_LIVE_FILE" \
  MOCK_PMSET_CAP_FILE="$MOCK_PMSET_CAP_FILE" \
  MOCK_SUDO_ALLOW="$MOCK_SUDO_ALLOW" \
  MOCK_MUTED_STATE="$MOCK_MUTED_STATE" \
  TREO_STATE_DIR="${TEST_TMP}/state" \
  TREO_PMSET_BIN="${MOCK_DIR}/pmset" \
  TREO_SUDO_BIN="${MOCK_DIR}/sudo" \
  TREO_OSASCRIPT_BIN="${MOCK_DIR}/osascript" \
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

echo "=== 11. Safety: Corrupted State, PID Reuse Guard, Stale Lock & Warnings ==="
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
SESSION_ID=fake
PID=$$
START_EPOCH=$(date +%s)
END_EPOCH=$(( $(date +%s) + 3600 ))
SECONDS=3600
MODE=timer
LABEL=1 giờ
EOF
out="$(run_treo stop)"
assert_contains "$out" "không có phiên treo" "PID reuse guard refuses to kill non-caffeinate PID"

mkdir -p "${TEST_TMP}/state/lock.d"
printf '999999\n' > "${TEST_TMP}/state/lock.d/pid"
run_treo 15s --no-off >/dev/null
pass "Recovered stale lock directory owned by dead PID"
run_treo stop >/dev/null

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

echo "=== 12. Integrations (SwiftBar & Raycast) + Installer/Uninstaller ==="
reset_mocks

out="$(TREO_STATE_DIR="${TEST_TMP}/state" "${REPO_ROOT}/integrations/swiftbar/treo.10s.sh")"
assert_contains "$out" "💤" "SwiftBar plugin renders idle state"
out="$(TREO_STATE_DIR="${TEST_TMP}/state" "${REPO_ROOT}/integrations/raycast/treo-status.sh")"
assert_contains "$out" "Không treo" "Raycast inline status renders idle state"

run_treo 2 --no-off >/dev/null
out="$(TREO_STATE_DIR="${TEST_TMP}/state" "${REPO_ROOT}/integrations/swiftbar/treo.10s.sh")"
assert_contains "$out" "☕" "SwiftBar plugin renders active countdown"
out="$(TREO_STATE_DIR="${TEST_TMP}/state" "${REPO_ROOT}/integrations/raycast/treo-status.sh")"
assert_contains "$out" "☕ Còn" "Raycast inline status renders active countdown"
run_treo stop >/dev/null

PREFIX_LINK="${TEST_TMP}/prefix-link"
PREFIX_COPY="${TEST_TMP}/prefix-copy"
COMP_LINK="${TEST_TMP}/comp-link"
COMP_COPY="${TEST_TMP}/comp-copy"

"${REPO_ROOT}/install.sh" --prefix "$PREFIX_LINK" --completions-dir "$COMP_LINK" >/dev/null
if [[ -L "${PREFIX_LINK}/treo" ]]; then pass "install.sh --link creates binary symlink"; else fail "install.sh --link binary failed"; fi
if [[ -L "${COMP_LINK}/_treo" ]]; then pass "install.sh --link creates zsh completion symlink"; else fail "install.sh --link completion failed"; fi

"${REPO_ROOT}/install.sh" --copy --prefix "$PREFIX_COPY" --completions-dir "$COMP_COPY" >/dev/null
if [[ -f "${PREFIX_COPY}/treo" && ! -L "${PREFIX_COPY}/treo" && -x "${PREFIX_COPY}/treo" ]]; then
  pass "install.sh --copy installs executable copy"
else
  fail "install.sh --copy failed"
fi
if [[ -f "${COMP_COPY}/_treo" && ! -L "${COMP_COPY}/_treo" ]]; then
  pass "install.sh --copy installs zsh completion copy"
else
  fail "install.sh --copy completion failed"
fi

TREO_STATE_DIR="${TEST_TMP}/state-uninst" TREO_SUDOERS_FILE="${TEST_TMP}/no-such-sudoers" \
  "${REPO_ROOT}/uninstall.sh" --prefix "$PREFIX_LINK" --completions-dir "$COMP_LINK" >/dev/null
if [[ ! -e "${PREFIX_LINK}/treo" && ! -L "${PREFIX_LINK}/treo" ]]; then
  pass "uninstall.sh removes binary"
else
  fail "uninstall.sh failed to remove binary"
fi
if [[ ! -e "${COMP_LINK}/_treo" && ! -L "${COMP_LINK}/_treo" ]]; then
  pass "uninstall.sh removes zsh completion"
else
  fail "uninstall.sh failed to remove completion"
fi

echo ""
echo "========================================"
printf 'PASSED: %d | FAILED: %d\n' "$PASS_COUNT" "$FAIL_COUNT"
echo "========================================"
(( FAIL_COUNT == 0 ))
