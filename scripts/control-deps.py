import re, sys, pathlib
root = pathlib.Path(sys.argv[1]) / "debian"
projects = sys.argv[2].split()
own, bdeps, rdeps = set(), {}, {}
def fields(text):
    out, cur = {}, None
    for line in text.splitlines():
        if re.match(r"^[A-Za-z-]+:", line):
            cur, val = line.split(":", 1); out.setdefault(cur, []).append(val)
        elif line.startswith((" ", "\t")) and cur:
            out[cur][-1] += " " + line
        else:
            cur = None
    return out
for p in projects:
    t = (root / p / "debian/control").read_text(encoding="utf-8")
    own.update(re.findall(r"^Package:\s*(\S+)", t, re.M))
for p in projects:
    f = fields((root / p / "debian/control").read_text(encoding="utf-8"))
    for key, store in (("Build-Depends", bdeps), ("Build-Depends-Indep", bdeps), ("Depends", rdeps), ("Recommends", rdeps), ("Pre-Depends", rdeps)):
        for val in f.get(key, []):
            for alt in val.split(","):
                alt = re.sub(r"\[[^]]*\]|<[^>]*>", "", alt).strip()
                if not alt or "${" in alt: continue
                names = [re.sub(r"\(.*?\)", "", a).strip() for a in alt.split("|")]
                if any(n in own for n in names): continue
                store.setdefault(" | ".join(names), set()).add(f"{p}:{key}")
mode = sys.argv[3]
out = sorted(bdeps if mode == "build" else rdeps)
sys.stdout.buffer.write(("\n".join(out) + "\n").encode())  # always LF, even on Windows
