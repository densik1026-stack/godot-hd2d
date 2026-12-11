#!/usr/bin/env python3
"""Godot 게임을 실행해 입력 계획대로 조작하고, 녹화하고, 오류를 모아 보고서를 만든다.

  python3 playtest.py <프로젝트 폴더> <plan.json> [--out DIR] [--godot PATH] [--fps 30] [--timeout 300]
  python3 playtest.py <프로젝트 폴더> --inspect      # 조작 키와 씬 트리, 첫 화면만 뽑는다(계획을 쓰기 전에)
  python3 playtest.py --selftest [--godot PATH]

출력(DIR): report.md, log.txt, run.avi(녹화), sheets/(시간표시 프레임 시트), shots/(스크린샷), dump.txt
종료 코드: 0 = 문제 없음, 1 = 오류·실패·충돌·멈춤 중 하나라도 있음.
게임 프로젝트는 고치지 않는다. 필요: Godot 4 실행 파일, ffmpeg(시트용). 화면 없는 리눅스면 xvfb-run.
"""
import argparse, json, os, re, shutil, subprocess, sys, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
DRIVER = os.path.join(HERE, "playtest_driver.gd")
WATCH = os.path.join(HERE, "..", "..", "watch-video", "scripts", "watch.py")
# 하네스(가상 화면·소리 없음) 때문에 나는 줄. 게임 문제가 아니다.
NOISE = re.compile(r"ALSA|audio_driver|audio drivers failed|init_output_device|V-Sync|gl_manager|"
                   r"PagedAllocator|leaked|instance_notify_deleted|Vulkan|VK_KHR|rendering_context_driver|"
                   r"ObjectDB instances|RID allocations|~Utilities|~Dependency|cleanup \(core")


def find_godot(given):
    for c in (given, os.environ.get("GODOT"), "godot", "godot4"):
        if c and shutil.which(c):
            return shutil.which(c)
    sys.exit("Godot 실행 파일을 찾지 못했다. --godot 경로를 주거나 GODOT 환경 변수를 정한다.")


def run_game(project, plan_path, out, godot, fps, timeout, movie=True):
    os.makedirs(out, exist_ok=True)
    cmd = []
    if sys.platform.startswith("linux") and not os.environ.get("DISPLAY") and shutil.which("xvfb-run"):
        cmd += ["xvfb-run", "-a", "-s", "-screen 0 1920x1080x24"]
    cmd += [godot, "--path", project]
    if movie:
        cmd += ["--write-movie", os.path.join(out, "run.avi"), "--fixed-fps", str(fps)]
    cmd += ["--script", DRIVER, "--", os.path.abspath(plan_path), os.path.abspath(out), str(fps)]
    try:
        p = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
                           errors="replace", timeout=timeout)
        log, code = p.stdout, p.returncode
    except subprocess.TimeoutExpired as e:
        log = (e.stdout or b"").decode("utf-8", "replace") if isinstance(e.stdout, bytes) else (e.stdout or "")
        log += f"\n[playtest] TIMEOUT {timeout}s\n"
        code = 124
    open(os.path.join(out, "log.txt"), "w", encoding="utf-8").write(log)
    return log, code


def analyze(log):
    """로그 -> {issues:[{kind,msg,where,step,t,count}], done, fallback, orphans}"""
    issues, index = [], {}
    step, t, done, orphans = "(시작 전)", "0.00", False, 0
    lines = log.split("\n")
    for i, line in enumerate(lines):
        m = re.match(r"\[playtest\] t=([\d.]+) (.*)", line)
        if m:
            t, rest = m.group(1), m.group(2)
            if rest.startswith("step "):
                step = rest[5:]
            elif rest.startswith("DONE"):
                done = True
            elif rest.startswith("orphans "):
                orphans = int(rest.split()[1])
            elif rest.startswith("FAIL "):
                issues.append({"kind": "FAIL", "msg": rest[5:], "where": "", "step": step, "t": t, "count": 1})
            continue
        if line.startswith("[playtest] TIMEOUT"):
            issues.append({"kind": "HANG", "msg": line[11:] + " 안에 끝나지 않았다(멈춤 또는 계획이 너무 김)",
                           "where": "", "step": step, "t": t, "count": 1})
            continue
        m = re.match(r"\s*(SCRIPT ERROR|USER SCRIPT ERROR|SHADER ERROR|USER ERROR|ERROR|USER WARNING|WARNING): (.*)", line)
        if not m or done:      # DONE 뒤는 종료 과정의 줄
            continue
        where = lines[i + 1].strip() if i + 1 < len(lines) and lines[i + 1].strip().startswith("at:") else ""
        if NOISE.search(line) or NOISE.search(where):
            continue
        key = (m.group(1), m.group(2), where)
        if key in index:
            index[key]["count"] += 1
        else:
            index[key] = {"kind": m.group(1), "msg": m.group(2), "where": where, "step": step, "t": t, "count": 1}
            issues.append(index[key])
    if not done and not any(x["kind"] == "HANG" for x in issues):
        issues.append({"kind": "CRASH", "msg": "계획이 끝나기 전에 게임이 종료됐다(충돌 또는 게임이 스스로 quit)",
                       "where": "", "step": step, "t": t, "count": 1})
    return {"issues": issues, "done": done, "orphans": orphans,
            "fallback": "switching to OpenGL" in log}


def bad(issue):
    return "WARNING" not in issue["kind"]


def report(out, res, sheets):
    L = ["# 플레이테스트 보고", ""]
    errs = [x for x in res["issues"] if bad(x)]
    warns = [x for x in res["issues"] if not bad(x)]
    L.append(f"결과: {'문제 ' + str(len(errs)) + '건' if errs else '로그상 문제 없음'}"
             f"{', 경고 ' + str(len(warns)) + '건' if warns else ''}. 화면 문제는 아래 시트를 직접 봐야 한다.")
    if res["fallback"]:
        L.append("주의: 이 기기에 Vulkan이 없어 OpenGL(Compatibility)로 돌았다. Forward+ 전용 효과(SDFGI, 볼류메트릭 포그 등)는 화면에 없다.")
    if res["orphans"]:
        L.append(f"주의: 종료 시 트리 밖에 남은 노드 {res['orphans']}개(queue_free 누락 의심).")
    for title, items in (("## 오류", errs), ("## 경고", warns)):
        if items:
            L += ["", title, "", "| 종류 | 영상 시각 | 직전 단계 | 내용 | 횟수 |", "|---|---|---|---|---|"]
            for x in items:
                msg = (x["msg"] + (" — " + x["where"] if x["where"] else "")).replace("|", "\\|")
                L.append(f"| {x['kind']} | {x['t']}s | `{x['step'][:60]}` | {msg[:300]} | {x['count']} |")
    shots = sorted(os.listdir(os.path.join(out, "shots"))) if os.path.isdir(os.path.join(out, "shots")) else []
    L += ["", "## 볼 것", ""]
    L += [f"- 시트: {s}" for s in sheets] or ["- 시트 없음(녹화 실패 또는 ffmpeg 없음)"]
    L += [f"- 스크린샷: {os.path.join(out, 'shots', s)}" for s in shots]
    if os.path.exists(os.path.join(out, "dump.txt")):
        L.append(f"- 조작 키·씬 트리: {os.path.join(out, 'dump.txt')}")
    L.append(f"- 전체 로그: {os.path.join(out, 'log.txt')}")
    text = "\n".join(L) + "\n"
    open(os.path.join(out, "report.md"), "w", encoding="utf-8").write(text)
    return text


def make_sheets(out):
    avi = os.path.join(out, "run.avi")
    if not (os.path.exists(avi) and os.path.getsize(avi) > 0 and os.path.exists(WATCH) and shutil.which("ffmpeg")):
        return []
    sd = os.path.join(out, "sheets")
    p = subprocess.run([sys.executable, WATCH, avi, "--out", sd], capture_output=True, text=True)
    return [l.split("  ")[0] for l in p.stdout.split("\n") if "sheet_" in l]


def playtest(project, plan_path, out, godot, fps=30, timeout=300):
    log, _ = run_game(project, plan_path, out, godot, fps, timeout)
    res = analyze(log)
    text = report(out, res, make_sheets(out))
    return res, text


def selftest(godot):
    d = tempfile.mkdtemp(prefix="playtest_self_")
    proj = os.path.join(d, "proj"); os.makedirs(proj)
    w = lambda name, s: open(os.path.join(proj, name), "w", encoding="utf-8").write(s)
    w("project.godot", 'config_version=5\n[application]\nconfig/name="self"\nrun/main_scene="res://main.tscn"\n'
      '[autoload]\nG="*res://g.gd"\n[display]\nwindow/size/viewport_width=640\nwindow/size/viewport_height=360\n'
      '[input]\nmove_right={"deadzone":0.5,"events":[]}\nbug={"deadzone":0.5,"events":[]}\n'
      '[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
    w("g.gd", "extends Node\nvar speed := 200.0\n")
    w("main.gd", "extends Node2D\nvar clicked := false\n"
      "func _ready() -> void:\n\t$B.pressed.connect(func() -> void: clicked = true)\n"
      "func _process(delta: float) -> void:\n\tif Input.is_action_pressed(&\"move_right\"):\n\t\t$P.position.x += G.speed * delta\n"
      "func _unhandled_input(e: InputEvent) -> void:\n\tif e.is_action_pressed(&\"bug\"):\n\t\tvar n: Node = null\n\t\tn.queue_free()\n")
    w("main.tscn", '[gd_scene load_steps=2 format=3]\n[ext_resource type="Script" path="res://main.gd" id="1"]\n'
      '[node name="Main" type="Node2D"]\nscript = ExtResource("1")\n'
      '[node name="P" type="ColorRect" parent="."]\noffset_right = 40.0\noffset_bottom = 40.0\n'
      '[node name="B" type="Button" parent="."]\noffset_left = 300.0\noffset_top = 200.0\noffset_right = 400.0\noffset_bottom = 240.0\ntext = "OK"\n')
    plan = os.path.join(d, "plan.json")
    json.dump({"steps": [
        {"dump": True}, {"shot": "start"},
        {"press": "move_right", "for": 1.0},
        {"expect": {"node": "/root/Main/P", "prop": "position:x", "op": ">", "value": 150}},
        {"click": [350, 220]},
        {"expect": {"node": "/root/Main", "prop": "clicked", "op": "==", "value": True}},
        {"tap": "bug"},
        {"expect": {"node": "/root/Main/P", "prop": "position:x", "op": "<", "value": 0}},
        {"tap": "no_such_action"},
        {"monkey": 1.0, "seed": 3, "actions": ["move_right"]},
        {"shot": "end"}]}, open(plan, "w"))
    out = os.path.join(d, "out")
    res, text = playtest(proj, plan, out, godot, 30, 120)
    print(text)
    kinds = [(x["kind"], x["msg"]) for x in res["issues"]]
    def has(kind, frag): return any(k == kind and frag in m for k, m in kinds)
    assert res["done"], "계획이 끝까지 돌지 않았다"
    assert has("SCRIPT ERROR", "queue_free"), f"스크립트 오류를 못 잡았다: {kinds}"
    script_err = next(x for x in res["issues"] if x["kind"] == "SCRIPT ERROR")
    assert '"tap":"bug"' in script_err["step"].replace(" ", ""), f"오류를 엉뚱한 단계에 붙였다: {script_err['step']}"
    assert has("FAIL", "position:x < 0"), "틀린 expect 를 못 잡았다"
    assert has("FAIL", "no_such_action"), "없는 액션을 못 잡았다"
    assert not has("FAIL", "> 150") and not has("FAIL", "clicked"), f"맞는 expect 가 실패했다(입력·클릭이 안 들어감): {kinds}"
    assert len([k for k, _ in kinds if k == "FAIL"]) == 2, kinds
    for f in ("shots/start.png", "shots/end.png", "dump.txt", "run.avi", "report.md"):
        assert os.path.getsize(os.path.join(out, f)) > 0, f + " 없음"
    assert "move_right" in open(os.path.join(out, "dump.txt"), encoding="utf-8").read()
    assert os.path.isdir(os.path.join(out, "sheets")) and os.listdir(os.path.join(out, "sheets")), "프레임 시트 없음"
    print("selftest OK  (산출물:", out + ")")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("project", nargs="?")
    ap.add_argument("plan", nargs="?")
    ap.add_argument("--out", default="playtest-out")
    ap.add_argument("--godot")
    ap.add_argument("--fps", type=int, default=30)
    ap.add_argument("--timeout", type=int, default=300)
    ap.add_argument("--inspect", action="store_true")
    ap.add_argument("--selftest", action="store_true")
    a = ap.parse_args()
    godot = find_godot(a.godot)
    if a.selftest:
        return selftest(godot)
    if not a.project or not os.path.exists(os.path.join(a.project, "project.godot")):
        ap.error("project.godot 이 있는 폴더를 준다")
    plan = a.plan
    if a.inspect:
        os.makedirs(a.out, exist_ok=True)
        plan = os.path.join(a.out, "inspect_plan.json")
        json.dump({"steps": [{"wait": 1.0}, {"dump": True}, {"shot": "first_screen"}]}, open(plan, "w"))
    if not plan:
        ap.error("plan.json 또는 --inspect 가 필요하다")
    res, text = playtest(os.path.abspath(a.project), plan, a.out, godot, a.fps, a.timeout)
    print(text)
    sys.exit(1 if any(bad(x) for x in res["issues"]) else 0)


if __name__ == "__main__":
    main()
