#!/usr/bin/env bash
# Runs the GUT suite headless. Godot exits 0 when a test script fails to parse (GUT skips it),
# so this also fails on script errors and on any tests/**/test_*.gd missing from the run. It also
# fails when GUT reports orphan nodes, after any test, after any script or at the end of the run.
# The locale is forced to English, the source language, so tests read the English texts.
# With arguments, they replace the suite selection, e.g. ops/test.sh -gtest=res://tests/units/test_stats.gd,
# and the run is one Godot process.
#
# The whole suite (no arguments) runs as `TEST_SHARDS` Godot processes side by side (5 by default:
# six slowed a frame-timed test past its wait),
# then the files in `ALONE` one after another with nothing beside them: most of the suite's time is
# waiting on the game's clock, not computing, so the shards hardly slow each other; but the balance
# file's scripted fights, sped up twelvefold, play out differently with another process beside them
# (a run here and there, within their bars), so it runs alone and measures as its tables were
# measured. The other files are dealt to the shards longest first, by the seconds each took in a shard
# (`WEIGHTS`, about; any other file counts as 5), each to the shard with the least so far. Each
# process's output is printed whole once it is done, then the checks above run on each. Interrupted,
# it stops the shards too.
set -uo pipefail
cd "$(dirname "$0")/.."
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

gut() {
  godot --headless --path . --language en --log-file "$work/godot-$1.log" -s addons/gut/gut_cmdln.gd "${@:2}" -gexit
}

# Checks one shard's output; prints what is wrong, returns non-zero when anything is.
check() {
  local log="$1" status="$2" fail=0
  if [ "$status" -ne 0 ]; then
    echo "ops/test.sh: godot exited $status" >&2; fail=1
  fi
  if grep -qE 'SCRIPT ERROR|Parse Error|Failed to load script' "$log"; then
    echo "ops/test.sh: script errors in the output" >&2; fail=1
  fi
  if grep -qE '^Failing Tests +[1-9]' "$log"; then
    echo "ops/test.sh: failing tests" >&2; fail=1
  fi
  if grep -qE '[0-9]+ [Oo]rphans|Orphans +[1-9]' "$log"; then
    echo "ops/test.sh: orphan nodes reported" >&2; fail=1
  fi
  if ! grep -qE '^Passing Tests +[1-9]' "$log"; then
    echo "ops/test.sh: no passing tests reported" >&2; fail=1
  fi
  return $fail
}

if [ $# -gt 0 ]; then
  gut 0 "$@" 2>&1 | tee "$work/0.log"
  check "$work/0.log" "${PIPESTATUS[0]}"
  exit $?
fi

# Files run alone, after the shards.
ALONE="tests/story/test_fight_balance.gd"
# Seconds each slow file took in a shard of the whole suite on a quiet machine (the rest take under 8).
WEIGHTS="
tests/story/test_quarter.gd 175
tests/story/test_cave.gd 171
tests/story/test_last_lock.gd 170
tests/story/test_scene_calls.gd 88
tests/rooms/test_remembered_fights.gd 78
tests/rooms/test_inviolable_place.gd 49
tests/rooms/test_timed_fight.gd 45
tests/story/test_way_down.gd 40
tests/story/test_cave_walks.gd 40
tests/dialogue/test_conversations_es.gd 38
tests/units/test_rite_enemy.gd 33
tests/story/test_playability.gd 30
tests/ui/test_fight_marks.gd 26
tests/visual/test_cave_cast.gd 25
tests/core/test_standing_out.gd 25
tests/visual/test_unit_visual.gd 22
tests/story/test_hints.gd 19
tests/story/test_mortal.gd 19
tests/dialogue/test_conversations.gd 19
tests/visual/test_loose_ends.gd 19
tests/audio/test_sound_events.gd 18
tests/audio/test_audio_layer.gd 15
tests/rooms/test_doors.gd 15
tests/ui/test_party_hud.gd 15
tests/story/test_collapse_calls.gd 14
tests/units/test_follower.gd 13
tests/core/test_loose_ends.gd 13
tests/visual/test_quarter_look.gd 11
tests/visual/test_last_lock_look.gd 11
tests/visual/test_haven_look.gd 11
tests/visual/test_cave_look.gd 11
tests/story/test_scripted_fight.gd 11
tests/ui/test_portraits_and_theme.gd 10
tests/story/test_lines_by_place.gd 10
tests/story/test_haven.gd 9
tests/core/test_pause_and_selection_input.gd 9
tests/units/test_unit_movement.gd 9
tests/player/test_gift_input.gd 9
tests/core/test_vault_end_saves.gd 9
"
shards="${TEST_SHARDS:-5}"
[ "$shards" -ge 1 ] 2>/dev/null || shards=1
expected=$(find tests -name 'test_*.gd' | wc -l | tr -d ' ')

# Each file with its weight, heaviest first; then each dealt to the lightest shard.
export WEIGHTS
find tests -name 'test_*.gd' | sort | awk -v n="$shards" -v alone="$ALONE" '
  BEGIN { split(ENVIRON["WEIGHTS"], lines, "\n"); for (i in lines) if (split(lines[i], f, " ") == 2) w[f[1]] = f[2] }
  index(" " alone " ", " " $0 " ") > 0 { next }
  { files[++count] = $0; weight[$0] = ($0 in w) ? w[$0] : 5 }
  END {
    # Heaviest first (a simple selection sort: a hundred files).
    for (i = 1; i <= count; i++) for (j = i + 1; j <= count; j++)
      if (weight[files[j]] > weight[files[i]]) { t = files[i]; files[i] = files[j]; files[j] = t }
    for (s = 0; s < n; s++) load[s] = 0
    for (i = 1; i <= count; i++) {
      best = 0
      for (s = 1; s < n; s++) if (load[s] < load[best]) best = s
      list[best] = list[best] (list[best] == "" ? "" : ",") "res://" files[i]
      load[best] += weight[files[i]]
    }
    for (s = 0; s < n; s++) if (list[s] != "") print list[s]
  }' > "$work/shards"

pids=()
# An interrupt (Ctrl-C) or a kill stops the shards with the script: in a script, processes started in
# the background ignore the interrupt, so they would play on unseen. Each shard's Godot is the child of
# the subshell that runs it.
stop_shards() {
  # Guarded: before the first shard starts the list is empty, which bash 3.2 under `set -u` refuses.
  for pid in ${pids[@]+"${pids[@]}"}; do
    pkill -TERM -P "$pid" 2>/dev/null
    kill -TERM "$pid" 2>/dev/null
  done
}
trap 'stop_shards; rm -rf "$work"; exit 130' INT TERM
k=0
while IFS= read -r selection; do
  gut "$k" "-gtest=$selection" > "$work/$k.log" 2>&1 &
  pids+=("$!")
  k=$((k + 1))
done < "$work/shards"

fail=0
ran=0
report() {
  local k="$1" status="$2" title="$3"
  echo "======== ops/test.sh: $title ========"
  cat "$work/$k.log"
  check "$work/$k.log" "$status" || fail=1
  local shard_ran
  shard_ran=$(sed -nE 's/^Scripts +([0-9]+).*/\1/p' "$work/$k.log" | tail -1)
  ran=$((ran + ${shard_ran:-0}))
}
for k in "${!pids[@]}"; do
  wait "${pids[$k]}"
  report "$k" $? "shard $((k + 1)) of ${#pids[@]}"
done
k=${#pids[@]}
for file in $ALONE; do
  # In the background too, waited for, so that an interrupt stops it at once.
  gut "$k" "-gtest=res://$file" > "$work/$k.log" 2>&1 &
  pids+=("$!")
  wait "$!"
  report "$k" $? "$file, alone"
  k=$((k + 1))
done

echo "======== ops/test.sh: the whole suite ========"
for what in Scripts Tests 'Passing Tests' 'Failing Tests' 'Pending'; do
  total=$(cat "$work"/[0-9]*.log | sed -nE "s/^$what +([0-9]+).*/\1/p" | awk '{s += $1} END {print s + 0}')
  printf '%-18s %s\n' "$what" "$total"
done
if [ "$ran" != "$expected" ]; then
  echo "ops/test.sh: ran $ran of $expected test scripts" >&2; fail=1
fi
exit $fail
