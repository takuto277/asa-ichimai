#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
work="$(mktemp -d)"
trap 'rm -f "$work/goal-recording" "$work/goal-storage" "$work/starter-goal"; rmdir "$work"' EXIT
swiftc Shared/Goal.swift Tests/GoalRecordingTests.swift -o "$work/goal-recording"
"$work/goal-recording"
swiftc Shared/Goal.swift Shared/GoalStorage.swift Tests/GoalStorageTests.swift -o "$work/goal-storage"
"$work/goal-storage"
swiftc Shared/Goal.swift AsaIchimai/StarterGoal.swift Tests/StarterGoalTests.swift -o "$work/starter-goal"
"$work/starter-goal"
