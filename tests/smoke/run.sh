#!/usr/bin/env bash
# 스킬 scripts/ 를 임시 Godot 프로젝트로 모아 런타임 스모크 테스트를 돌린다.
#   tests/smoke/run.sh /path/to/godot      (화면 없는 리눅스: xvfb-run -a tests/smoke/run.sh godot)
# 종료 코드 = 실패 수. Compatibility 렌더러로 돈다(Forward+ 전용 셰이더는 여기서 검사하지 않는다).
set -euo pipefail
GODOT=${1:-godot}
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
P=$(mktemp -d)
trap 'rm -rf "$P"' EXIT
for d in "$ROOT"/skills/*/scripts; do
	n=$(basename "$(dirname "$d")")
	mkdir -p "$P/$n"
	cp "$d"/*.gd "$d"/*.gdshader "$d"/*.gdshaderinc "$P/$n/" 2>/dev/null || true
done
cp "$ROOT"/skills/combat-math/scripts/{battle_systems,crit_roll}.gd "$P/turn-battle/"   # battle_loop.gd preloads its siblings
cp "$ROOT"/tests/smoke/{smoke.gd,a.tscn,b.tscn} "$P/"
cat > "$P/project.godot" <<'CFG'
config_version=5
[application]
config/name="skill-smoke"
run/main_scene="res://a.tscn"
[autoload]
SceneRouter="*res://level-design/scene_router.gd"
Audio="*res://game-audio/audio_manager.gd"
Transition="*res://game-polish/scene_transition.gd"
InputPrompts="*res://game-ui-design/input_prompts.gd"
Smoke="*res://smoke.gd"
CFG
timeout 120 "$GODOT" --path "$P" --rendering-driver opengl3 2>&1 | grep -E "^(PASS|FAIL|SMOKE)|SCRIPT ERROR|SHADER ERROR"
exit "${PIPESTATUS[0]}"
