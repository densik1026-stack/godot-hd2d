#!/usr/bin/env python3
"""영상(URL 또는 파일)을 Claude가 Read로 볼 수 있는 시간표시 프레임 시트 + 자막 텍스트로 바꾼다.

  python3 watch.py <URL|파일> [--out DIR] [--start 초] [--end 초] [--fps N] [--cols 4] [--rows 3] [--width 480]
  python3 watch.py --selftest

기본: 영상 전체에서 약 48장을 고르게 뽑는다(훑어보기).
--start/--end/--fps: 구간을 촘촘히 뽑는다(동작·타이밍 분석).
필요: ffmpeg, ffprobe. URL이면 yt-dlp도.
"""
import argparse, glob, os, re, subprocess, sys, tempfile, time


def run(cmd, check=True):
    p = subprocess.run(cmd, capture_output=True, text=True)
    if check and p.returncode:
        sys.exit(f"실패: {' '.join(cmd[:3])} ...\n{p.stderr.strip()[-800:]}")
    return p


def vtt_to_text(vtt):
    """VTT를 '[mm:ss] 문장' 줄로. 자동 자막의 굴러가는 중복 줄은 버린다."""
    out, last, t = [], None, None
    for line in vtt.splitlines():
        m = re.match(r"(\d+):(\d\d):(\d\d)\.\d+ -->", line)
        if m:
            t = int(m[1]) * 3600 + int(m[2]) * 60 + int(m[3])
            continue
        text = re.sub(r"<[^>]+>", "", line).strip()
        if t is None or not text or text == last:
            continue
        out.append(f"[{t // 60:02d}:{t % 60:02d}] {text}")
        last = text
    return "\n".join(out)


def fetch(url, out):
    """yt-dlp로 영상(720p 이하)과 자막을 받는다. 반환: 영상 경로."""
    r = run(["yt-dlp", "-q", "--no-playlist", "-f", "bv*[height<=720]+ba/b[height<=720]/b",
             "--merge-output-format", "mp4", "--write-subs", "--write-auto-subs",
             "--sub-langs", "ko,en.*", "--sub-format", "vtt",
             "-o", os.path.join(out, "video.%(ext)s"), url], check=False)
    vids = [f for f in glob.glob(os.path.join(out, "video.*")) if not f.endswith(".vtt")]
    if not vids:
        # 영상은 막혀도 자막은 받아지는 때가 있다. 자막이라도 남긴다
        subs = []
        for _ in range(3):   # 같은 요청이 한 번은 거부되고 다음엔 되는 일이 있다
            run(["yt-dlp", "-q", "--no-playlist", "--skip-download", "--write-subs", "--write-auto-subs",
                 "--sub-langs", "ko,en.*", "--sub-format", "vtt", "-o", os.path.join(out, "video.%(ext)s"), url], check=False)
            subs = glob.glob(os.path.join(out, "*.vtt"))
            if subs:
                break
            time.sleep(8)
        for vtt in subs:
            txt = os.path.splitext(vtt)[0] + ".txt"
            open(txt, "w", encoding="utf-8").write(vtt_to_text(open(vtt, encoding="utf-8").read()))
            print("자막:", txt)
        sys.exit(("영상은 받지 못하고 자막만 받았다. 화면은 못 본 것이다: '자막만 확인'으로 적는다.\n" if subs else
                  "영상을 받지 못했다. 우회하지 말고 SKILL.md의 '받지 못할 때'를 따른다.\n")
                 + r.stderr.strip()[-600:])
    return vids[0]


def sheets(video, out, start, end, fps, cols, rows, width):
    dur = float(run(["ffprobe", "-v", "error", "-show_entries", "format=duration",
                     "-of", "csv=p=0", video]).stdout.strip())
    end = min(end or dur, dur)
    if fps is None:  # 훑어보기: 전체에서 약 48장, 최소 2초 간격
        fps = 1 / max(2.0, (end - start) / 48)
    label = (f",drawtext=text='%{{pts\\:hms\\:{start}}}':fontcolor=white:fontsize=20"
             ":box=1:boxcolor=black@0.6:x=4:y=4")
    for old in glob.glob(os.path.join(out, "sheet_*.jpg")):
        os.remove(old)
    for lab in (label, ""):  # drawtext가 안 되는 ffmpeg면 라벨 없이 다시
        # fps 필터는 가까운 프레임으로 반올림해 라벨이 간격의 절반까지 어긋난다. select 는 실제 프레임 시각을 그대로 둔다
        pick = f"select='isnan(prev_selected_t)+gte(t-prev_selected_t\\,{1 / fps - 0.001:.4f})'"
        vf = f"{pick},scale={width}:-2{lab},tile={cols}x{rows}"
        p = run(["ffmpeg", "-v", "error", "-y", "-ss", str(start), "-to", str(end), "-i", video,
                 "-vf", vf, "-fps_mode", "vfr", "-q:v", "3", os.path.join(out, "sheet_%03d.jpg")], check=False)
        if p.returncode == 0:
            break
    else:
        sys.exit("ffmpeg 프레임 추출 실패:\n" + p.stderr[-600:])
    made = sorted(glob.glob(os.path.join(out, "sheet_*.jpg")))
    step = 1 / fps
    print(f"영상 길이 {dur:.1f}s, 구간 {start:.1f}~{end:.1f}s, 프레임 간격 {step:.3f}s"
          f"{'' if lab else ' (시간 라벨 없음: 왼쪽 위부터 간격만큼 증가)'}")
    for i, f in enumerate(made):
        print(f"{f}  (시작 {start + i * cols * rows * step:.1f}s)")
    return made


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument("src", nargs="?")
    ap.add_argument("--out")
    ap.add_argument("--start", type=float, default=0)
    ap.add_argument("--end", type=float)
    ap.add_argument("--fps", type=float)
    ap.add_argument("--cols", type=int, default=4)
    ap.add_argument("--rows", type=int, default=3)
    ap.add_argument("--width", type=int, default=480)
    ap.add_argument("--selftest", action="store_true")
    a = ap.parse_args(argv)
    if a.selftest:
        return selftest()
    if not a.src:
        ap.error("URL 또는 파일 경로가 필요하다")
    out = a.out or tempfile.mkdtemp(prefix="watch_")
    os.makedirs(out, exist_ok=True)
    video = a.src if os.path.exists(a.src) else fetch(a.src, out)
    for vtt in glob.glob(os.path.join(out, "*.vtt")) + glob.glob(os.path.splitext(video)[0] + "*.vtt"):
        txt = os.path.splitext(vtt)[0] + ".txt"
        open(txt, "w", encoding="utf-8").write(vtt_to_text(open(vtt, encoding="utf-8").read()))
        print("자막:", txt)
    return sheets(video, out, a.start, a.end, a.fps, a.cols, a.rows, a.width)


def selftest():
    assert vtt_to_text("WEBVTT\n\n00:01:05.000 --> 00:01:07.000\n<c>hi</c> there\n\n"
                       "00:01:07.000 --> 00:01:09.000\nhi there\nnext") == "[01:05] hi there\n[01:07] next"
    d = tempfile.mkdtemp(prefix="watch_test_")
    v = os.path.join(d, "t.mp4")
    run(["ffmpeg", "-v", "error", "-y", "-f", "lavfi", "-i", "testsrc=duration=30:size=320x180:rate=30", v])
    assert len(main([v, "--out", d])) == 2            # 30s / 2s 간격 = 15장 -> 12 + 3
    assert len(main([v, "--out", d, "--start", "10", "--end", "11", "--fps", "30"])) == 3  # 30장
    print("selftest OK")


if __name__ == "__main__":
    main()
