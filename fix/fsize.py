# fsize.py <a> <b>: functions whose size differs between two builds
import subprocess, sys
def f(p):
    r = [l.split(' ', 2) for l in subprocess.run(['nm', '-n', p], capture_output=True, text=True).stdout.splitlines()]
    r = [(int(x[0], 16), x[2]) for x in r if len(x) == 3 and x[1] in 'tT']; return {r[i][1]: r[i + 1][0] - r[i][0] for i in range(len(r) - 1)}
a, b = f(sys.argv[1]), f(sys.argv[2]); d = [(k, a.get(k), b.get(k)) for k in sorted(set(a) | set(b)) if a.get(k) != b.get(k)]
print(sys.argv[1].split('/')[-1], len(a), sys.argv[2], len(b), 'differ', len(d)); [print(*x) for x in d]
