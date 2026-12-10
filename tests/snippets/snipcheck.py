"""Extract ```gdscript blocks from skill docs into a Godot project dir (argv[1]) / report (argv[2]=godot log)."""
import re, glob, os, json, sys, textwrap
DECL = re.compile(r'^(func |static func |var |const |@|extends |class_name |signal |enum |class |#|$)')
def extract(P):
    idx = {}; n = 0
    for f in sorted(glob.glob('skills/*/**/*.md', recursive=True)):
        if re.search(r'kill-game-slop|bettermakegame|game-vfx', f): continue
        txt = open(f, encoding='utf-8').read()
        for m in re.finditer(r'```gdscript\n(.*?)```', txt, re.S):
            body = textwrap.dedent(m.group(1)); line = txt[:m.start()].count('\n') + 2
            lines = body.split('\n')
            top = [l for l in lines if l and l[0] not in '\t ']
            if all(DECL.match(l) for l in top):
                has = re.search(r'^(extends |class_name \w+ extends )', body, re.M)
                src = body if has else 'extends CharacterBody3D\n' + body; off = 0 if has else 1
            else:
                ind = '    ' if re.search(r'^ +\S', body, re.M) else '\t'   # 조각의 들여쓰기 문자에 맞춘다
                src = 'extends CharacterBody3D\nfunc _snip():\n' + '\n'.join(ind + l for l in lines) + '\n' + ind + 'pass\n'; off = 2
            n += 1; name = f's{n:03d}.gd'
            open(os.path.join(P, name), 'w', encoding='utf-8').write(src)
            idx[name] = [f, line, off]
    json.dump(idx, open(P + '/index.json', 'w')); print(n, 'snippets')
def report(P, logf):
    idx = json.load(open(P + '/index.json')); log = open(logf).read().split('\n'); seen = set()
    for i, l in enumerate(log):
        m = re.search(r'Error: (.*)', l)
        if not m or 'not declared' in l or 'Cannot infer' in l or 'Preload file' in l: continue
        mm = re.search(r'res://snip/(s\d+\.gd):(\d+)', log[i + 1] if i + 1 < len(log) else '')
        if not mm or (mm.group(1), mm.group(2), m.group(1)) in seen: continue
        seen.add((mm.group(1), mm.group(2), m.group(1)))
        f, line, off = idx[mm.group(1)]
        src = open(f'{P}/{mm.group(1)}').read().split('\n')[int(mm.group(2)) - 1].strip()
        print(f"{f}:{line + int(mm.group(2)) - 1 - off}  {m.group(1)}\n     > {src[:120]}")
    print(len(seen), 'non-context errors')
if __name__ == '__main__':
    extract(sys.argv[1]) if len(sys.argv) == 2 else report(sys.argv[1], sys.argv[2])
