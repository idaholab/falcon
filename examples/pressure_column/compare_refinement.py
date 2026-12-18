"""mesh refinement of the pressure column: 1 m wide columns at several resolutions

usage:  python compare_refinement.py <out.png> <run folder> [...]
each run folder holds solution.e and solution.csv from
  falcon-opt -i pressure_column.i balance_addon.i Mesh/gen/ny=<n>
"""
import csv
import os
import re
import sys

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
from scipy.io import netcdf_file

OUT, RUNS = sys.argv[1], sys.argv[2:]
DAY = 86400.0
# profile times: during the boiling-front descent, end of the pressure ramp, end of the run
DAYS = [3, 6, 11.6, 365]
INK, MUTED, GRID = "#222222", "#666666", "#e4e3df"
SEQ = ["#9ec5f0", "#5a9be0", "#2a78d6", "#0d3f80"]  # light -> dark = coarse -> fine
plt.rcParams.update({"font.size": 9, "axes.edgecolor": MUTED, "axes.labelcolor": INK,
                     "xtick.color": MUTED, "ytick.color": MUTED, "axes.titlesize": 10})


def load(path):
    # element vapor saturation by row at each of DAYS, linear in time between outputs
    f = netcdf_file(path, "r", mmap=False)
    nm = lambda k: [b"".join(r).decode().strip("\x00") for r in f.variables[k].data]
    ev = nm("name_elem_var")
    t = f.variables["time_whole"].data.copy() / DAY
    y = f.variables["coordy"].data.copy()
    conn = f.variables["connect1"].data.copy() - 1
    yc = y[conn].mean(1)
    sv_all = f.variables["vals_elem_var%deb1" % (ev.index("vapor_saturation") + 1)].data
    rows = np.unique(np.round(yc, 6))
    prof = {}
    for d in DAYS:
        if t[-1] < d - 0.5:
            continue  # run ended before this time
        k = min(max(int(np.searchsorted(t, d)), 1), len(t) - 1)
        w = (d - t[k - 1]) / (t[k] - t[k - 1])
        sv = (1 - w) * np.array(sv_all[k - 1]) + w * np.array(sv_all[k])
        prof[d] = (d, rows, np.array([sv[np.abs(yc - r) < 1e-6].mean() for r in rows]))
    f.close()
    return prof


def series(csvpath):
    rows = list(csv.DictReader(open(csvpath)))
    c = {k: np.array([float(r[k]) for r in rows]) for k in rows[0]}
    return c["time"] / DAY, c["vapor_mass"], c["liquid_mass"]


def front(rows, sv, level):
    # depth where vapor saturation drops below level, from the top down
    o = np.argsort(-rows)
    dep, s = 300 - rows[o], sv[o]
    i = np.where(s < level)[0]
    if not i.size or i[0] == 0:
        return np.nan
    j = i[0]
    return np.interp(level, [s[j], s[j - 1]], [dep[j], dep[j - 1]])


cols = []
for run in RUNS:
    ny = int(re.search(r"ny(\d+)", os.path.basename(run.rstrip("/"))).group(1))
    t, mv, ml = series(os.path.join(run, "solution.csv"))
    cols.append(dict(name="%d cells (%.3g m)" % (ny, 300.0 / ny), ny=ny, t=t, mv=mv, ml=ml,
                     prof=load(os.path.join(run, "solution.e"))))
cols.sort(key=lambda c: c["ny"])

ok = lambda c, d: c["t"][-1] >= d - 0.5
print("vapor mass [kg/m] at %s d" % DAYS)
for c in cols:
    print("  %-20s %s" % (c["name"], " ".join(("%9.4f" % np.interp(d, c["t"], c["mv"])) if ok(c, d) else "        -" for d in DAYS)))
print("liquid mass [kg/m] at %s d" % DAYS)
for c in cols:
    print("  %-20s %s" % (c["name"], " ".join(("%10.2f" % np.interp(d, c["t"], c["ml"])) if ok(c, d) else "         -" for d in DAYS)))
for lev in (0.1, 1e-6):
    print("depth [m] where S_v drops below %g at %s d" % (lev, DAYS))
    for c in cols:
        print("  %-20s %s" % (c["name"], " ".join(("%8.2f" % front(*c["prof"][d][1:], lev)) if d in c["prof"] else "       -" for d in DAYS)))

fig, axs = plt.subplots(1, len(DAYS) + 1, figsize=(15, 4.4), facecolor="white",
                        gridspec_kw=dict(width_ratios=[1] * len(DAYS) + [1.4]))
for ax, d in zip(axs, DAYS):
    for c, col in zip(cols, SEQ[-len(cols):]):
        if d not in c["prof"]:
            continue
        tk, rows, sv = c["prof"][d]
        ax.plot(sv, 300 - rows, "-", color=col, lw=1.6, label=c["name"])
    ax.set_title("%g d" % d, loc="left", color=INK)
    ax.set_xlabel("vapor saturation")
    ax.set_xlim(-0.02, 0.7)
    ax.set_ylim(150, 0)
    ax.grid(True, color=GRID, lw=0.6)
    for s in ("top", "right"):
        ax.spines[s].set_visible(False)
    if ax is not axs[0]:
        ax.set_yticklabels([])
axs[0].set_ylabel("depth [m]")
h, l = axs[0].get_legend_handles_labels()
axs[0].legend(h, l, frameon=False, fontsize=8, loc="lower right")
ax = axs[-1]
for c, col in zip(cols, SEQ[-len(cols):]):
    ax.plot(c["t"], c["mv"], "-", color=col, lw=1.6, label=c["name"])
ax.set_title("vapor mass, first 40 d", loc="left", color=INK)
ax.set_xlabel("time [d]")
ax.set_ylabel("kg per m out of plane")
ax.set_xlim(0, 40)
ax.grid(True, color=GRID, lw=0.6)
for s in ("top", "right"):
    ax.spines[s].set_visible(False)
fig.suptitle("pressure column: mesh refinement, vapor saturation profiles (top 150 m) and vapor mass",
             x=0.06, ha="left", fontsize=11, color=INK)
fig.tight_layout()
fig.savefig(OUT, dpi=160)
print("wrote", OUT)
