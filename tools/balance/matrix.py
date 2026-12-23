# tools/balance_matrix.sh 가 부른다.
#   pairs [무기,무기]  붙일 짝을 한 줄에 하나씩
#   table 기록파일     무기마다 승률(시간이 다 되면 0.5승), 상대별 승률 표
import collections, re, sys

ORDER = re.findall(r'"(\w+)"', re.search(r'const ORDER := \[(.*?)\]', open("scripts/combat/weapons.gd").read(), re.S).group(1))


def pairs(only):
    pick = [w for w in only.split(",") if w]
    for i, a in enumerate(ORDER):
        for b in ORDER[i + 1:]:
            if not pick or a in pick or b in pick:
                print(a, b)


def table(path):
    won = collections.defaultdict(float)
    n = collections.Counter()
    secs = collections.defaultdict(list)
    for line in open(path):
        m = re.match(r"SIM (\w+):(\w+) win=(\w+) a_hp=\S+ b_hp=\S+ t=(\S+)", line)
        if not m:
            print("??", line.strip()[:200])
            continue
        a, b, w, t = m.groups()
        s = {"a": 1.0, "b": 0.0}.get(w, 0.5)
        won[a, b] += s
        won[b, a] += 1.0 - s
        for p in ((a, b), (b, a)):
            n[p] += 1
            secs[p[0]].append(float(t))
    ws = [w for w in ORDER if secs[w]]
    rate = {w: sum(won[w, o] for o in ws) / sum(n[w, o] for o in ws) for w in ws}
    print("%-11s %5s %4s %5s  " % ("", "승률", "판", "초") + " ".join(o[:5].rjust(5) for o in ws))
    for w in sorted(ws, key=lambda w: -rate[w]):
        cells = ["%4.0f%%" % (100 * won[w, o] / n[w, o]) if n[w, o] else "    ." for o in ws]
        print("%-11s %4.0f%% %5d %5.1f  " % (w, 100 * rate[w], len(secs[w]), sum(secs[w]) / len(secs[w])) + " ".join(cells))


if sys.argv[1] == "pairs":
    pairs(sys.argv[2] if len(sys.argv) > 2 else "")
else:
    table(sys.argv[2])
