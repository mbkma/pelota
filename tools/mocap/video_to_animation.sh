#!/usr/bin/env bash
# Turns a video of a filmed motion (e.g. a serve) into a baked animation of the player's game rig:
#   1. resamples the video to 30 fps (GVHMR assumes 30 fps); a slow motion video (one whose capture
#      frame rate, from the Android com.android.capture.fps tag or CAPTURE_FPS, exceeds its playback
#      frame rate) is turned back into real time when the motion is converted,
#   2. runs GVHMR (~/opt/GVHMR) to recover the 3D body motion (SMPL-X) in world space,
#   3. converts it into a motion .npz (gvhmr_to_npz.py),
#   4. retargets it onto game-rig in player_djokovic.blend (tools/blender/import_mocap_animation.py).
#
# Usage (from anywhere):
#   tools/mocap/video_to_animation.sh <video> <action name, e.g. g_serve_mocap> <start> <end> [import options]
#
# start/end are the first and last frame of the clip (frames of the 30 fps video). Import options are
# passed to import_mocap_animation.py, e.g. --reference g_serve --save. Without --save the .blend is not
# changed (dry run). Assumes a static camera (tripod); set GVHMR_ARGS="--f_mm 50" to give the lens focal
# length, or GVHMR_ARGS="" to drop -s for a moving camera.
#
# Then take the markers the animation viewer (scenes/tools/animation_viewer) suggests for the new clip
# into the animation set's import spec and export it (tools/blender/export_player_assets.py).
#
# Results stay in ~/opt/GVHMR/outputs/demo/<video name>/ (incl. 1_incam.mp4 / 2_global.mp4 previews of the
# recovered body) and <video name>.npz next to them.

set -euo pipefail

VIDEO=$(realpath "$1")
ACTION=$2
START=$3
END=$4
shift 4
GVHMR=${GVHMR:-$HOME/opt/GVHMR}
BLENDER=${BLENDER:-$HOME/opt/blender-5.2.2-linux-x64/blender}
GVHMR_ARGS=${GVHMR_ARGS--s}
PROJECT=$(realpath "$(dirname "$0")/../..")
NAME=$(basename "${VIDEO%.*}")
OUT=$GVHMR/outputs/demo/$NAME

mkdir -p "$GVHMR/inputs/demo"
INPUT=$GVHMR/inputs/demo/$NAME.mp4
ffmpeg -loglevel error -y -i "$VIDEO" -an -vf fps=30 "$INPUT"
PLAYBACK_FPS=$(ffprobe -v error -select_streams v:0 -show_entries stream=r_frame_rate -of default=nw=1:nk=1 "$VIDEO")
CAPTURE_FPS=${CAPTURE_FPS:-$(ffprobe -v error -show_entries format_tags=com.android.capture.fps -of default=nw=1:nk=1 "$VIDEO")}
CAPTURE_FPS=${CAPTURE_FPS:-$PLAYBACK_FPS}
MOTION_FPS=$(python3 -c "from fractions import Fraction as F; print(float(30 * F('$CAPTURE_FPS') / F('$PLAYBACK_FPS')))")
echo "capture $CAPTURE_FPS fps, playback $PLAYBACK_FPS fps: motion at $MOTION_FPS fps"

cd "$GVHMR"
# shellcheck disable=SC2086
.venv/bin/python tools/demo/demo.py --video "$INPUT" $GVHMR_ARGS
.venv/bin/python "$PROJECT/tools/mocap/gvhmr_to_npz.py" "$OUT/hmr4d_results.pt" "$OUT/$NAME.npz" --fps "$MOTION_FPS"

cd "$PROJECT"
"$BLENDER" -b ../pelota-files/player/player_djokovic.blend \
    --python tools/blender/import_mocap_animation.py -- "$OUT/$NAME.npz" "$ACTION" --start "$START" --end "$END" "$@"
