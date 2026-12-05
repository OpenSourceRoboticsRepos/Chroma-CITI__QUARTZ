#!/usr/bin/env python3
"""Summarize a QUARTZ headless mission: per-drone workload, coverage over time, map outputs."""
import glob, os, re, sys, statistics

log, n, name = sys.argv[1], int(sys.argv[2]), sys.argv[3]
ok = True
print("=" * 70)
print("[demo] QUARTZ mission summary (%s)" % log)

# Flown distance per drone from Gazebo ground-truth odometry (docker/demo/odom_logger.py)
fd = os.path.join(log, "flown_distance.txt")
if os.path.exists(fd):
    flown = [(l.split()[0], float(l.split()[1])) for l in open(fd) if l.strip()]
    for nm, d in flown:
        print("[demo] %s: flown distance (ground truth odom) = %.1f m" % (nm, d))
    ds = [d for _, d in flown]
    if ds and max(ds) > 0:
        mean = statistics.mean(ds)
        print("[demo] flown-distance balance: total=%.1f m mean=%.1f m min/max=%.2f CV=%.2f" % (
            sum(ds), mean, min(ds) / max(ds), statistics.pstdev(ds) / mean))
    if not ds or min(ds) <= 0:
        ok = False

# Workload per drone (mav_local_planner trajectory logs, same regex as scripts/generate_trajectories_metrics.py)
dists = []
for i in range(n):
    ns = "%s_%d" % (name, i)
    files = glob.glob(os.path.join(log, "trajectories", "*_%s.txt" % ns))
    lens, final = [], None
    for f in files:
        for line in open(f, errors="ignore"):
            m = re.search(r"Total length =\s*([0-9]*\.?[0-9]+)\s*m", line)
            if m:
                lens.append(float(m.group(1)))
            m = re.search(r"distance traveled: ([0-9.]+) m", line)
            if m:
                final = float(m.group(1))
    planned = sum(lens)
    dists.append(planned)
    print("[demo] %s: published trajectories (incl. replans)=%d planned_length=%.1f m%s" % (
        ns, len(lens), planned, "" if final is None else " (planner total %.1f m)" % final))
    if not lens:
        ok = False
if dists and max(dists) > 0:
    mean = statistics.mean(dists)
    cv = statistics.pstdev(dists) / mean if mean > 0 else float("nan")
    print("[demo] planned-length balance (incl. replans): total=%.1f m  mean=%.1f m  min/max=%.2f  CV=%.2f" % (
        sum(dists), mean, min(dists) / max(dists), cv))

# NBV / coordination events from the map-frontiers console
mf = os.path.join(log, "console", "map_frontiers.log")
if os.path.exists(mf):
    txt = open(mf, errors="ignore").read()
    reps = [float(x) for x in re.findall(r"Current repartition value is ([-0-9.eE+]+)", txt)]
    print("[demo] NBV: goals published=%d, imbalance-correction replanning triggered=%d, planning status changes=%d" % (
        len(re.findall(r"PUBLISHING GOAL NOW", txt)),
        len(re.findall(r"Entering replanning for robot", txt)),
        len(re.findall(r"planning status changed", txt))))
    if reps:
        print("[demo] NBV: view repartition value (allocation balance) n=%d mean=%.3f last=%.3f" % (
            len(reps), sum(reps) / len(reps), reps[-1]))

# Crashed nodes (roslaunch "process has died")
died = []
post = []
for lf in glob.glob(os.path.join(log, "console", "*.log")):
    end = int(open(lf + ".mission_end").read()) if os.path.exists(lf + ".mission_end") else 10 ** 9
    for k, line in enumerate(open(lf, errors="ignore")):
        m = re.search(r"\[([^\]\[]+)\] process has died", line)
        if m:
            (died if k < end else post).append(m.group(1))
print("[demo] nodes crashed during the mission: %s" % (", ".join(died) if died else "none"))
if post:
    print("[demo] nodes crashed after the mission (shutdown / LogResults service): %s" % ", ".join(post))
m = re.findall(r"Surface voxels in the map are ([0-9.]+)", open(mf, errors="ignore").read()) if os.path.exists(mf) else []
if m:
    print("[demo] NBV_Selector LogResults: surface voxels in map (|sdf|<0.5 m) = %s" % m[-1])
if any("NBV_selector" in d or "mav_local_planner" in d or "voxblox_node" in d for d in died):
    ok = False

# Coverage over time (ExplorationTracker: surface voxels with weight >= 1/d_max^2)
csvs = glob.glob(os.path.join(log, "csv", "explored_voxels_overtime_*.csv"))
rows = []
for c in csvs:
    for line in open(c):
        p = line.strip().split(",")
        if len(p) == 2 and p[0][0].isdigit():
            rows.append((float(p[0]), float(p[1])))
if rows:
    rows.sort()
    step = max(1, len(rows) // 8)
    print("[demo] coverage (time_s, high-quality surface voxels): " +
          ", ".join("(%.0f, %.0f)" % r for r in rows[::step] + [rows[-1]]))
    if rows[-1][1] <= 0:
        ok = False
else:
    print("[demo] no ExplorationTracker csv")
    ok = False

ev = os.path.join(log, "maps", "explored_voxels.txt")
if os.path.exists(ev):
    blocks = open(ev).read().strip().split("\n\n")
    print("[demo] NBV_Selector LogResults (last): " + blocks[-1].replace("\n", "; "))

for ext in ("tsdf", "ply"):
    for f in glob.glob(os.path.join(log, "maps", "*." + ext)):
        extra = ""
        if ext == "ply":
            with open(f, "rb") as fh:
                head = fh.read(400).decode("latin1")
            m = re.search(r"element vertex (\d+)", head)
            extra = " vertices=%s" % (m.group(1) if m else "?")
        print("[demo] %s: %s (%.1f kB)%s" % (ext, f, os.path.getsize(f) / 1024, extra))
print("[demo] RESULT: %s" % ("PASS" if ok else "FAIL"))
sys.exit(0 if ok else 1)
