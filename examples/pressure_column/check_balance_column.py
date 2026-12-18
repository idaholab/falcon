"""mass and energy balance of a pressure-column run with balance_addon.i

usage:  python check_balance_column.py <solution.csv> [out.png]
backward euler: each step must satisfy
  M_n - M_(n-1) - dt_n * (B_n - F_n) = 0     F = top outflow, B = bottom inflow  (kg/s per m)
  E_n - E_(n-1) - dt_n * (BH_n - Q_n) = 0    Q = top outflow, BH = bottom inflow (W per m)
the leftover is the balance error of that step
"""
import csv
import os
import sys

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np

CSV = sys.argv[1]
OUT = sys.argv[2] if len(sys.argv) > 2 else os.path.join(os.path.dirname(os.path.abspath(CSV)), "balance.png")
DAY = 86400.0
INK, MUTED, GRID, MASS_C, HEAT_C = "#222222", "#666666", "#e4e3df", "#2a78d6", "#eb6834"
plt.rcParams.update({"font.size": 9, "axes.edgecolor": MUTED, "axes.labelcolor": INK,
                     "xtick.color": MUTED, "ytick.color": MUTED, "axes.titlesize": 10})

rows = list(csv.DictReader(open(CSV)))
c = {k: np.array([float(r[k]) for r in rows]) for k in rows[0]}
t = c["time"]
M = c["liquid_mass"] + c["vapor_mass"]
E = c["total_energy"]
F = c["mass_out_l"] + c["mass_out_v"]
Q = c["heat_out_l"] + c["heat_out_v"]
B = c["bot_mass_storage"] + c["bot_mass_advection"]
BH = c["bot_energy_storage"] + c["bot_heat_advection"] + c["bot_heat_conduction"]

dt = np.diff(t)
dM, dE = np.diff(M), np.diff(E)
inM, outM = dt * B[1:], dt * F[1:]
inE, outE = dt * BH[1:], dt * Q[1:]
errM, errE = dM - inM + outM, dE - inE + outE

print("%s: %d steps, 0 to %.2f d" % (os.path.basename(CSV), len(dt), t[-1] / DAY))
print("mass   start %.6e kg/m, end %.6e kg/m, in through bottom %.6e kg/m, out through top %.6e kg/m"
      % (M[0], M[-1], inM.sum(), outM.sum()))
print("       per-step error: max |err| %.3e kg/m, max |err|/(dt x top outflow) %.3e"
      % (np.abs(errM).max(), (np.abs(errM) / np.maximum(np.abs(outM), 1e-300)).max()))
print("       summed error %.3e kg/m = %.3e of the mass out through the top" % (errM.sum(), errM.sum() / outM.sum()))
print("energy start %.6e J/m, end %.6e J/m, in through bottom %.6e J/m, out through top %.6e J/m"
      % (E[0], E[-1], inE.sum(), outE.sum()))
print("       per-step error: max |err| %.3e J/m, max |err|/(dt x top outflow) %.3e"
      % (np.abs(errE).max(), (np.abs(errE) / np.maximum(np.abs(outE), 1e-300)).max()))
print("       summed error %.3e J/m = %.3e of the energy out through the top" % (errE.sum(), errE.sum() / outE.sum()))

fig, axs = plt.subplots(1, 2, figsize=(11, 4), facecolor="white")
for ax, out, d, err, col, lab in [(axs[0], outM, dM, errM, MASS_C, "mass"), (axs[1], outE, dE, errE, HEAT_C, "energy")]:
    td = t[1:] / DAY
    ax.semilogy(td, np.abs(out), color=INK, lw=1.2, label="out through the top per step")
    ax.semilogy(td, np.abs(d), color=MUTED, lw=1.0, ls="--", label="|change in storage| per step")
    ax.semilogy(td, np.maximum(np.abs(err), 1e-30), "o", ms=3, color=col, label="|balance error| per step")
    ax.set_xlabel("time [d]")
    ax.set_ylabel("kg/m" if lab == "mass" else "J/m")
    ax.set_title(lab, loc="left", color=INK)
    ax.grid(True, color=GRID, lw=0.6)
    for s in ("top", "right"):
        ax.spines[s].set_visible(False)
    ax.legend(frameon=False, fontsize=8)
fig.suptitle("pressure column: balance error (storage change - dt x (bottom inflow - top outflow)) each step",
             x=0.06, ha="left", fontsize=11, color=INK)
fig.tight_layout()
fig.savefig(OUT, dpi=160)
print("wrote", OUT)
