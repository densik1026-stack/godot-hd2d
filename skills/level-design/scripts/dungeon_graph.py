#!/usr/bin/env python3
"""던전 그래프 검사 (level-design 03 문서). 그레이박스 전에 종이 설계를 검증한다.

  python3 dungeon_graph.py dungeon.json
  python3 dungeon_graph.py --selftest

JSON:
{
  "start": "entrance", "boss": "boss",
  "rooms": {"entrance": {"save": true}, "east": {"key": "red"}, "nook": {"reward": "potion"}, ...},
  "edges": [["entrance", "hall"],
            ["hall", "vault", {"lock": "red"}],          # 열쇠 red 가 있어야 통과(한번 열면 계속 열림)
            ["ledge", "hall", {"one_way": true}],        # ledge -> hall 로만 (뛰어내림)
            ["boss", "entrance", {"opens_from": "boss"}]]  # boss 쪽에서 열어야 양방향이 되는 지름길
}
shortcut: 열쇠는 이름 있는 비소모 열쇠만 다룬다. 젤다식 소모형 작은 열쇠(아무 문에나 쓰는)를 쓰면 사용 순서 탐색이 필요하다.
"""
import json
import sys
from collections import deque

MAX_RETURN_ROOMS = 4  # 보스 뒤 입구까지 방 수. 넘으면 지름길/워프를 넣는다(경험칙)


def _passable(a, b, opt, keys, seen):
    """a->b 로 지금 지나갈 수 있는가 (간선은 [x, y, opt]로 선언됨: opt 기준 x가 앞)."""
    x, y = opt["_ends"]
    if opt.get("lock") and opt["lock"] not in keys:
        return False
    if opt.get("one_way") and (a, b) != (x, y):
        return False
    if opt.get("opens_from") and opt["opens_from"] not in seen and a != opt["opens_from"]:
        return False
    return True


def _edges(d):
    out = []
    for e in d["edges"]:
        opt = dict(e[2]) if len(e) > 2 else {}
        opt["_ends"] = (e[0], e[1])
        out.append(opt)
    return out


def _reach(d, edges, src, keys, seen_all):
    """src 에서 갈 수 있는 방. 열쇠를 주우면 다시 넓힌다(고정점)."""
    keys, seen = set(keys), {src}
    changed = True
    while changed:
        changed = False
        for r in list(seen):
            k = d["rooms"].get(r, {}).get("key")
            if k and k not in keys:
                keys.add(k)
                changed = True
        for opt in edges:
            x, y = opt["_ends"]
            for a, b in ((x, y), (y, x)):
                if a in seen and b not in seen and _passable(a, b, opt, keys, seen | seen_all):
                    seen.add(b)
                    changed = True
    return seen, keys


def _dist(edges, src, dst, keys, seen):
    q, dist = deque([src]), {src: 0}
    while q:
        a = q.popleft()
        if a == dst:
            return dist[a]
        for opt in edges:
            x, y = opt["_ends"]
            for p, n in ((x, y), (y, x)):
                if p == a and n not in dist and _passable(p, n, opt, keys, seen):
                    dist[n] = dist[a] + 1
                    q.append(n)
    return None


def check(d):
    """(errors, warnings) 를 돌려준다."""
    errors, warns = [], []
    rooms, start, boss = d["rooms"], d["start"], d["boss"]
    edges = _edges(d)
    for opt in edges:
        for r in opt["_ends"]:
            if r not in rooms:
                errors.append(f"간선에 정의 안 된 방: {r}")
    if errors:
        return errors, warns
    seen, keys = _reach(d, edges, start, set(), set())
    for r in rooms:
        if r not in seen:
            errors.append(f"도달 불가: {r} (열쇠가 자기 자물쇠 뒤에 있거나 연결이 없다)")
    # 소프트락: 갈 수 있는 모든 방에서 입구로 돌아올 수 있어야 한다
    for r in sorted(seen):
        if start not in _reach(d, edges, r, keys, seen)[0]:
            errors.append(f"소프트락: {r} 에서 입구로 못 돌아온다")
    # 빈 막다른 길
    deg = {r: 0 for r in rooms}
    for opt in edges:
        for r in opt["_ends"]:
            deg[r] += 1
    for r, n in deg.items():
        info = rooms[r]
        if n == 1 and r not in (start, boss) and not (info.get("reward") or info.get("key") or info.get("save")):
            warns.append(f"보상 없는 막다른 방: {r}")
    if boss in seen:
        back = _dist(edges, boss, start, keys, seen)
        if back is not None and back > MAX_RETURN_ROOMS:
            warns.append(f"보스 뒤 귀환 {back}방 > {MAX_RETURN_ROOMS}: 입구로 가는 지름길/워프를 넣는다")
        saves = [r for r in rooms if rooms[r].get("save")]
        near = [x for x in (_dist(edges, s, boss, keys, seen) for s in saves) if x is not None]
        if not near or min(near) > 1:
            warns.append("보스 방 바로 앞(1방 이내)에 세이브 포인트가 없다")
    return errors, warns


def _selftest():
    good = {
        "start": "in", "boss": "boss",
        "rooms": {"in": {}, "hall": {}, "east": {"key": "red"}, "nook": {"reward": "potion"},
                  "vault": {"save": True}, "boss": {}},
        "edges": [["in", "hall"], ["hall", "east"], ["hall", "nook"],
                  ["hall", "vault", {"lock": "red"}], ["vault", "boss"],
                  ["boss", "in", {"opens_from": "boss"}]],
    }
    assert check(good) == ([], []), check(good)
    bad = json.loads(json.dumps(good))
    bad["rooms"]["east"] = {}
    bad["rooms"]["vault"] = {"key": "red", "save": True}  # 열쇠가 자기 자물쇠 뒤
    e, w = check(bad)
    assert any("도달 불가: vault" in x for x in e) and any("도달 불가: boss" in x for x in e)
    assert any("막다른 방: east" in x for x in w)
    pit = json.loads(json.dumps(good))
    pit["rooms"]["pit"] = {"reward": "gem"}
    pit["edges"].append(["hall", "pit", {"one_way": True}])  # 내려가면 못 올라온다
    assert any("소프트락: pit" in x for x in check(pit)[0])
    nosave = json.loads(json.dumps(good))
    nosave["rooms"]["vault"] = {}
    nosave["edges"].pop()  # 지름길 제거: boss->in = 3방, 경고는 세이브만
    assert check(nosave) == ([], ["보스 방 바로 앞(1방 이내)에 세이브 포인트가 없다"])
    print("selftest OK")


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    if sys.argv[1] == "--selftest":
        return _selftest()
    with open(sys.argv[1], encoding="utf-8") as f:
        errors, warns = check(json.load(f))
    for x in errors:
        print("ERROR", x)
    for x in warns:
        print("WARN ", x)
    print("OK" if not errors and not warns else f"{len(errors)} errors, {len(warns)} warnings")
    sys.exit(1 if errors else 0)


if __name__ == "__main__":
    main()
