#!/usr/bin/env bash
# 스킬 문서의 ```gdscript 조각을 전부 뽑아 Godot에서 컴파일해 본다(엔진 버전을 올릴 때 돌린다).
#   tests/snippets/run.sh /path/to/godot      (화면 없는 리눅스: xvfb-run -a ...)
# 조각은 문맥(변수·노드)이 없으므로 "선언 안 된 식별자" 오류는 무시하고, 엔진 API 오류만 보고한다.
# 한계: 타입을 모르는 변수의 멤버 호출은 검사되지 않는다. 사용자 정의 함수가 없다는 오류는 정상이다.
set -euo pipefail
GODOT=${1:-godot}
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
P=$(mktemp -d); trap 'rm -rf "$P"' EXIT
mkdir -p "$P/snip"
(cd "$ROOT" && python3 tests/snippets/snipcheck.py "$P/snip")
cat > "$P/c.gd" <<'GD'
extends Node
func _ready() -> void:
	for f in DirAccess.get_files_at("res://snip"):
		if f.ends_with(".gd"):
			load("res://snip/" + f)
	get_tree().quit()
GD
printf '[gd_scene load_steps=2 format=3]\n[ext_resource type="Script" path="res://c.gd" id="1"]\n[node name="C" type="Node"]\nscript = ExtResource("1")\n' > "$P/c.tscn"
printf 'config_version=5\n[application]\nconfig/name="snip"\nrun/main_scene="res://c.tscn"\n' > "$P/project.godot"
timeout 200 "$GODOT" --path "$P" --rendering-driver opengl3 > "$P/log" 2>&1 || true
(cd "$ROOT" && python3 tests/snippets/snipcheck.py "$P/snip" "$P/log")
