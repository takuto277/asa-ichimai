#!/usr/bin/env bash
set -euo pipefail
qa_root="$PWD"
work="$RUNNER_TEMP/asa-source"
out="$RUNNER_TEMP/asa-out"
mkdir -p "$out"
xcodebuild -version | tee "$out/toolchain.txt"
grep -qx 'Xcode 27.1' "$out/toolchain.txt"
xcrun simctl list devices available -j > "$out/devices.json"
uid="$(python3 -c 'import json,sys; x=json.load(open(sys.argv[1]))["devices"]["com.apple.CoreSimulator.SimRuntime.iOS-27-1"]; print(next(y["udid"] for y in x if y["name"]=="iPhone Duo" and y["isAvailable"]))' "$out/devices.json")"
git worktree add --detach "$work" "$REF"
cd "$work"
test "$(git rev-parse HEAD)" = "$REF"
printf '%s\n' "$REF" > "$out/exact-head.txt"
test -z "$(git status --porcelain)"
for config in Debug Release; do
    xcodebuild -project AsaIchimai.xcodeproj -scheme AsaIchimai -configuration "$config" \
        -destination 'generic/platform=iOS Simulator' -derivedDataPath "$RUNNER_TEMP/exact-build" \
        CODE_SIGNING_ALLOWED=NO build 2>&1 | tee "$out/exact-$config.log"
    test -d "$RUNNER_TEMP/exact-build/Build/Products/$config-iphonesimulator/AsaIchimai.app"
done
test -z "$(git status --porcelain)"
if test -f Tests/run.sh; then
    bash Tests/run.sh 2>&1 | tee "$out/pure-swift.log"
elif test -f Tests/GoalRecordingTests.swift; then
    swiftc Shared/Goal.swift Tests/GoalRecordingTests.swift -o "$RUNNER_TEMP/goal-recording"
    "$RUNNER_TEMP/goal-recording" | tee "$out/pure-swift.log"
else
    printf '%s\n' '基準コミットには自動テストなし' > "$out/pure-swift.log"
fi
# ここから一時checkoutだけの見本データとUIテスト。先ほどのexact buildは一切加工していない。
python3 "$qa_root/QAStack/fixture.py" "$work" "$NAME" | tee "$out/fixture.log"
git diff --stat > "$out/fixture-diff-stat.txt"
git diff -- AsaIchimai/AppStore.swift AsaIchimai/AsaIchimaiApp.swift Shared/Goal.swift AsaIchimai.xcodeproj/project.pbxproj > "$out/fixture-only.diff"
xcrun simctl boot "$uid" || true
xcrun simctl bootstatus "$uid" -b
xcrun simctl status_bar "$uid" override --time "9:41" || true
set +e
xcodebuild -project AsaIchimai.xcodeproj -scheme QAReview -configuration Debug \
    -destination "platform=iOS Simulator,id=$uid" -derivedDataPath "$RUNNER_TEMP/fixture-build" \
    -parallel-testing-enabled NO -resultBundlePath "$RUNNER_TEMP/qa-results.xcresult" \
    CODE_SIGNING_ALLOWED=NO test 2>&1 | tee "$out/ui-tests.log"
test_status=${PIPESTATUS[0]}
set -e
if test -d "$RUNNER_TEMP/qa-results.xcresult"; then
    mkdir -p "$out/screenshots"
    xcrun xcresulttool export attachments --path "$RUNNER_TEMP/qa-results.xcresult" --output-path "$out/screenshots" > "$out/export.log" 2>&1 || true
    xcrun xcresulttool get test-results summary --path "$RUNNER_TEMP/qa-results.xcresult" > "$out/ui-summary.json" 2>/dev/null || true
fi
printf '%s\n' "$test_status" > "$out/ui-exit.txt"
test "$test_status" -eq 0
test -n "$(find "$out/screenshots" -type f -name '*.png' -print -quit)"
