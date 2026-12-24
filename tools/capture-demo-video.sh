#!/usr/bin/env bash
# Records the README demo video on an iOS simulator.
#
# Usage: tools/capture-demo-video.sh <simulator-udid>
#
# DemoVideoTests walks the app at a human pace and writes `start` and `stop` files. This script
# records the simulator between the two with `xcrun simctl io recordVideo`, then uses ffmpeg to write:
#   docs/demo/noticeboard-demo.mp4  H.264, 720 px tall, for the link in the README
#   docs/demo/noticeboard-demo.gif  320 px wide, shown inline in the README
# Set DERIVED_DATA to reuse an existing build folder.
set -euo pipefail

udid="${1:?Pass the simulator UDID}"
command -v ffmpeg >/dev/null || { echo "ffmpeg is required" >&2; exit 1; }

root="$(cd "$(dirname "$0")/.." && pwd)"
out_dir="$root/docs/demo"
work_dir="$(mktemp -d)"
derived_data="${DERIVED_DATA:-$work_dir/DerivedData}"
raw="$work_dir/raw.mp4"
watcher=""
cleanup() {
  [ -f "$work_dir/recorder.pid" ] && kill -INT "$(cat "$work_dir/recorder.pid")" 2>/dev/null || true
  [ -n "$watcher" ] && kill "$watcher" 2>/dev/null || true
  rm -rf "$work_dir"
}
trap cleanup EXIT

mkdir -p "$out_dir"

build_args=(
  -project "$root/Noticeboard.xcodeproj" -scheme Noticeboard
  -destination "platform=iOS Simulator,id=$udid"
  -derivedDataPath "$derived_data" CODE_SIGNING_ALLOWED=NO
)
xcodebuild build-for-testing "${build_args[@]}" -quiet

xcrun simctl status_bar "$udid" override --time 9:41 --batteryState charged --batteryLevel 100
# So the recording shows the calendar permission being asked for.
xcrun simctl privacy "$udid" reset calendar com.brasslanternstudios.noticeboard 2>/dev/null || true

(
  until [ -e "$work_dir/start" ]; do sleep 0.1; done
  xcrun simctl io "$udid" recordVideo --codec=h264 --force "$raw" 2>"$work_dir/recorder.log" &
  recorder=$!
  echo "$recorder" >"$work_dir/recorder.pid"
  # Wait for the recorder to say it has started (at most ten seconds).
  for _ in $(seq 100); do
    grep -q "Recording started" "$work_dir/recorder.log" && break
    sleep 0.1
  done
  touch "$work_dir/recording"
  until [ -e "$work_dir/stop" ]; do sleep 0.1; done
  kill -INT "$recorder"
  wait "$recorder" || true
  rm -f "$work_dir/recorder.pid"
  touch "$work_dir/done"
) &
watcher=$!

TEST_RUNNER_RECORD_DIR="$work_dir" xcodebuild test-without-building "${build_args[@]}" \
  -only-testing:NoticeboardUITests/DemoVideoTests

ffmpeg -y -loglevel error -i "$raw" \
  -vf "scale=-2:720,fps=30" -c:v libx264 -pix_fmt yuv420p -crf 26 \
  -movflags +faststart -an "$out_dir/noticeboard-demo.mp4"

ffmpeg -y -loglevel error -i "$raw" \
  -vf "fps=10,scale=320:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=128:stats_mode=diff[p];[b][p]paletteuse=dither=sierra2_4a:diff_mode=rectangle" \
  "$out_dir/noticeboard-demo.gif"

ls -lh "$out_dir"
