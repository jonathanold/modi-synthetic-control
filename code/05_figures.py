#!/usr/bin/env python
"""
05_figures.py -- the six figures in the blog post, and nothing else.

    fig1_headline.png   the paper's own result, drawn large
    fig2_pools.png      the same result across three donor pools
    fig3_weights.png    what each Frankenstein India is made of
    fig4_growth.png     fitting the growth rate instead of the level
    fig5_concepts.png   India minus Frankenstein India, both GDP concepts
    fig6_placebos.png   India treated in 2008; Pakistan treated in 2014

Input is the keep-files 03_estimate.do writes to output/gaps/, the panels
02_build.do writes to data/, and the raw PWT file 01_getdata.do downloads
(used only for country names).  Run it after 03_estimate.do has finished:

    python code/05_figures.py

Requires pandas and matplotlib.  One encoding is used everywhere and never
varies: the real country is black and solid, its synthetic counterpart red and
dashed.
"""

from pathlib import Path

import numpy as np
import pandas as pd
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

# Everything is relative to the repository root, so the script runs from any
# working directory and needs no editing.
ROOT = Path(__file__).resolve().parent.parent
DATA = ROOT / "data"
GAPS = ROOT / "output" / "gaps"
PWT = ROOT / "data" / "raw" / "pwt110.dta"
OUT = ROOT / "output" / "figures"
OUT.mkdir(parents=True, exist_ok=True)

plt.rcParams.update({"font.family": "serif", "font.size": 9,
                     "axes.spines.top": False, "axes.spines.right": False,
                     "axes.edgecolor": "#555555", "axes.labelcolor": "#222222",
                     "text.color": "#222222", "xtick.color": "#555555",
                     "ytick.color": "#555555",
                     "figure.dpi": 200, "savefig.bbox": "tight"})

IND_C, FRK_C = "#1a1a1a", "#c0392b"
ANCHOR, END = 2013, 2023

POOLS = [("Authors' 14", "p14", "lvl14_e", "lvl14_na"),
         ("Population only (53)", "p53", "lvl53_e", "lvl53_na"),
         ("Everyone (129)", "p129", "lvl129_e", "lvl129_na")]

# Distinct in hue, dash pattern and weight, so the lines survive greyscale.
POOL_STYLE = {"Authors' 14": ("#1f2d5a", "-", 2.2),
              "Population only (53)": ("#2e8b6b", (0, (5, 2)), 1.8),
              "Everyone (129)": ("#d08c1a", (0, (1.5, 1.5)), 2.0)}


def isomap(panel, drop=None):
    """Panel id -> ISO3.  `egen id = group(iso3code)` numbers alphabetically."""
    s = set(pd.read_stata(DATA / f"{panel}.dta").iso3code.str.strip().unique())
    if drop:
        s -= {drop}
    return {i + 1: c for i, c in enumerate(sorted(s))}


def read(stub, panel, drop=None):
    d = pd.read_stata(GAPS / f"{stub}.dta")
    g = (d[["_time", "_Y_treated", "_Y_synthetic"]].dropna()
         .rename(columns={"_time": "year"}).sort_values("year"))
    g["gap"] = g._Y_treated - g._Y_synthetic
    w = d[["_Co_Number", "_W_Weight"]].dropna()
    w.columns = ["id", "wt"]
    w["iso"] = w.id.astype(int).map(isomap(panel, drop))
    w = w[w.wt >= 0.005].sort_values("wt", ascending=False)
    return {"g": g, "w": w, "eff": float(g.loc[g.year == END, "gap"].iloc[0])}


def names():
    """ISO3 -> country name, from PWT, for the weights figure.  This is a blog
    post, so the bars carry names rather than ISO codes."""
    d = pd.read_stata(PWT, columns=["countrycode", "country"]).drop_duplicates()
    m = dict(zip(d.countrycode.str.strip(), d.country.str.strip()))
    # PWT's official long forms do not fit inside a bar segment.
    m.update({"IRN": "Iran", "VNM": "Vietnam", "SYR": "Syria", "TZA": "Tanzania",
              "KOR": "South Korea", "EGY": "Egypt", "BOL": "Bolivia",
              "LAO": "Laos", "VEN": "Venezuela", "CIV": "Côte d'Ivoire"})
    return m


NAMES = names()


def money(x):
    return ("−$" if x < 0 else "+$") + f"{abs(x):,.0f}"


def mark_2014(ax, label="Modi elected, 2014", y=0.98, ha="right", dx=-0.7, fs=9):
    ax.axvline(ANCHOR + 0.5, color="#555555", lw=1.0, ls=(0, (4, 3)), zorder=1)
    ax.annotate(label, xy=(ANCHOR + 0.5 + dx, y),
                xycoords=("data", "axes fraction"), ha=ha, va="top",
                fontsize=fs, color="#555555")


def gap_bracket(ax, g, text=None, x=2023.6, fs=9.5):
    """Draw the 2023 gap where the 2023 gap is, and label it."""
    yt = float(g.loc[g.year == END, "_Y_treated"].iloc[0])
    ys = float(g.loc[g.year == END, "_Y_synthetic"].iloc[0])
    # When the two series end within a few hundred dollars of each other the
    # double-headed arrow is shorter than its own arrowheads and renders as a
    # blob sitting on the data.  In that case mark the point with a single
    # leader instead and let the number carry the magnitude.
    if abs(yt - ys) < 0.04 * (g._Y_treated.max() - g._Y_treated.min()):
        ax.plot([END, x], [(yt + ys) / 2] * 2, color="#222222", lw=0.6, zorder=4)
        ax.plot([x], [(yt + ys) / 2], marker="o", ms=2.6, color="#222222",
                zorder=4)
    else:
        ax.annotate("", xy=(x, yt), xytext=(x, ys),
                    arrowprops=dict(arrowstyle="<->", color="#222222", lw=1.1,
                                    shrinkA=0, shrinkB=0))
        for y in (yt, ys):
            ax.plot([END, x], [y, y], color="#222222", lw=0.6, zorder=4)
    ax.annotate(text if text is not None else money(yt - ys),
                xy=(x + 0.7, (yt + ys) / 2), ha="left", va="center", fontsize=fs,
                fontweight="bold", linespacing=1.3,
                color=FRK_C if yt < ys else "#2e8b6b")
    return yt, ys


# =============================================================================
def fig_original(r):
    """F1: the authors' own result, drawn so the reader can see the machinery."""
    g = r["g"]
    fig, ax = plt.subplots(figsize=(7.4, 4.4))
    ax.plot(g.year, g._Y_treated, color=IND_C, lw=2.4, zorder=3)
    ax.plot(g.year, g._Y_synthetic, color=FRK_C, lw=2.2, ls=(0, (5, 2)), zorder=3)
    mark_2014(ax, "Modi elected, 2014", y=0.995, fs=11)
    yt, ys = gap_bracket(ax, g, text=f"2023 gap\n{money(r['eff'])}\nper person",
                         x=2023.8, fs=11)
    # Direct labels sit in the empty wedge each line opens up after 2014.
    ax.annotate("Frankenstein India", xy=(2016.8, ys - 1150), ha="right",
                va="center", fontsize=13, color=FRK_C, fontweight="bold")
    ax.annotate("India", xy=(2020.2, yt - 2500), ha="center", va="center",
                fontsize=13, color=IND_C, fontweight="bold")
    ax.set_xlim(1984, 2035)
    ax.set_xticks([1990, 2000, 2010, 2020])
    ax.set_ylabel("Real income per capita (2021 USD)", fontsize=10.5)
    ax.set_xlabel("Year", fontsize=10.5)
    ax.grid(axis="y", color="#dddddd", lw=0.6)
    ax.set_axisbelow(True)
    ax.tick_params(labelsize=10)
    fig.tight_layout()
    fig.savefig(OUT / "fig1_headline.png")
    plt.close(fig)


def fig_levels(res):
    """F2: one panel per donor pool, expenditure-side series only."""
    fig, axes = plt.subplots(1, 3, figsize=(9.4, 3.2), sharex=True, sharey=True)
    for ax, (lab, _, _, _) in zip(axes, POOLS):
        g = res[lab]["g"]
        ax.plot(g.year, g._Y_treated, color=IND_C, lw=1.8, label="India", zorder=3)
        ax.plot(g.year, g._Y_synthetic, color=FRK_C, lw=1.8, ls=(0, (5, 2)),
                label="Frankenstein India", zorder=3)
        mark_2014(ax, "2014", y=0.99, fs=8.5)
        gap_bracket(ax, g, x=2024.5, fs=9.5)
        ax.set_title(lab, fontsize=10.5)
        ax.set_xlim(1984, 2038)
        ax.set_xticks([1990, 2005, 2020])
        ax.set_xlabel("Year", fontsize=9)
        ax.grid(axis="y", color="#dddddd", lw=0.6)
        ax.set_axisbelow(True)
        ax.tick_params(labelsize=8.5)
    axes[0].set_ylabel("Real income per capita\n(2021 USD)", fontsize=9)
    axes[0].legend(frameon=False, fontsize=9, loc="upper left")
    fig.tight_layout()
    fig.savefig(OUT / "fig2_pools.png")
    plt.close(fig)


def fig_weights(res):
    """F4: what each Frankenstein India is made of."""
    bars = [(lab, res[lab]["w"]) for lab, _, _, _ in reversed(POOLS)]
    fig, ax = plt.subplots(figsize=(7.0, 0.85 * len(bars) + 0.9))
    # A segment is labelled only if it is wide enough to hold a name.  Those are
    # the countries the reader is asked to track across bars, so they get the
    # distinct colours, assigned once by largest weight so the mapping is stable
    # and identical in every bar.  Everything below the threshold is one neutral
    # grey: with a wrapping palette the tail collides with the named countries,
    # and two same-coloured segments side by side read as a single segment.
    LABEL_MIN = 0.09
    palette = ["#2e8b6b", "#c0392b", "#d08c1a", "#1f2d5a", "#6b4c9a",
               "#4a90c4", "#8c5a3c", "#a8437a"]
    TAIL = "#b8b3a8"
    peak = {}
    for _, w in bars:
        for c, v in zip(w.iso, w.wt):
            peak[c] = max(peak.get(c, 0.0), v)
    named = [c for c, v in sorted(peak.items(), key=lambda kv: -kv[1])
             if v >= LABEL_MIN]
    assert len(named) <= len(palette), \
        f"{len(named)} countries need a distinct colour, palette has {len(palette)}"
    seen = {c: palette[i] for i, c in enumerate(named)}
    for i, (_, w) in enumerate(bars):
        left = 0.0
        for c, v in zip(w.iso, w.wt):
            ax.barh(i, v, left=left, height=0.72, color=seen.get(c, TAIL),
                    edgecolor="white", lw=1.0)
            if v >= LABEL_MIN:
                nm = NAMES.get(c, c).replace(" ", "\n")
                # Shrink the label to fit its segment: the axis is ~6.2in wide,
                # and bold serif runs about 0.62 em per character.
                widest = max(len(s) for s in nm.split("\n"))
                fs = min(7.5, max(4.8, 355 * v / (0.62 * widest)))
                ax.text(left + v / 2, i, f"{nm}\n{100 * v:.0f}%", ha="center",
                        va="center", fontsize=fs, color="white",
                        fontweight="bold", linespacing=1.15)
            left += v
    ax.set_yticks(range(len(bars)))
    ax.set_yticklabels([lab for lab, _ in bars], fontsize=9)
    ax.set_xlim(0, 1)
    ax.set_xticks([0, .25, .5, .75, 1])
    ax.set_xticklabels(["0", "25%", "50%", "75%", "100%"])
    ax.set_xlabel("Share of Frankenstein India", fontsize=8.5)
    ax.spines["left"].set_visible(False)
    ax.spines["bottom"].set_visible(False)
    ax.tick_params(axis="y", length=0)
    ax.tick_params(axis="x", length=0, labelsize=8)
    fig.tight_layout()
    fig.savefig(OUT / "fig3_weights.png")
    plt.close(fig)


def fig_gaps(res_e, res_na):
    """F3: India minus Frankenstein India, under each real-GDP concept."""
    titles = ["Expenditure-side GDP per capita:\nwhat Indians can afford",
              "National accounts GDP per capita:\nwhat India produces"]
    fig, axes = plt.subplots(1, 2, figsize=(8.0, 3.5), sharey=True)
    for ax, res, t in zip(axes, [res_e, res_na], titles):
        for lab, _, _, _ in POOLS:
            c, ls, lw = POOL_STYLE[lab]
            g = res[lab]["g"]
            ax.plot(g.year, g.gap, color=c, ls=ls, lw=lw, label=lab, zorder=3)
        ax.axhline(0, color="#555555", lw=0.9)
        mark_2014(ax, "2014", y=0.99)
        ax.set_title(t, fontsize=9)
        ax.set_xlabel("Year", fontsize=8)
        ax.tick_params(labelsize=7.5)
        ax.grid(axis="y", color="#dddddd", lw=0.6)
        ax.set_axisbelow(True)
    axes[0].set_ylabel("India minus Frankenstein India (2021 USD)", fontsize=8)
    axes[0].legend(frameon=False, fontsize=8, loc="lower left",
                   title="Candidate countries", title_fontsize=8)
    fig.tight_layout()
    fig.savefig(OUT / "fig5_concepts.png")
    plt.close(fig)


def fig_growth(rg, r14):
    """F16: the growth-rate fit, and what it implies for income per head.

    India's own line on the right panel needs no construction; compounding its
    own growth rates from 2013 must return the observed series, which the
    identity check below asserts on every run."""
    GX0, GX1 = 1985, END
    LX0, LX1 = 2004, END
    gr = rg["g"].set_index("year")
    lv = r14["g"].set_index("year")
    post = gr.loc[gr.index > ANCHOR]
    base = float(lv.loc[ANCHOR, "_Y_treated"])

    def compound(rates):
        out, x = {ANCHOR: base}, base
        for yr, v in rates.items():
            x *= 1 + v / 100
            out[yr] = x
        return pd.Series(out).sort_index()

    frk, ind = compound(post._Y_synthetic), compound(post._Y_treated)
    err = float((ind - lv.loc[ind.index, "_Y_treated"]).abs().max())
    assert err < 1e-6, f"growth rates do not rebuild the level series ({err})"

    fig, axes = plt.subplots(1, 2, figsize=(7.9, 2.9))

    ax = axes[0]
    g = gr.loc[GX0:GX1]
    ax.axvspan(ANCHOR + 0.5, GX1 + 0.4, color="#efe9da", zorder=0)
    ax.axhline(0, color="#bbbbbb", lw=0.7, zorder=1)
    ax.plot(g.index, g._Y_treated, color=IND_C, lw=1.5, label="India", zorder=3)
    ax.plot(g.index, g._Y_synthetic, color=FRK_C, lw=1.5, ls=(0, (5, 2)),
            label="Frankenstein India", zorder=3)
    ax.axvline(ANCHOR + 0.5, color="#555555", lw=1.0, ls=(0, (3, 3)), zorder=2)
    ax.set_xlim(GX0, GX1 + 0.4)
    ax.set_xticks([1990, 2000, 2010, 2020])
    ax.set_ylim(-9.5, 14.5)
    ax.set_ylabel("Annual growth of income\nper head (%)", fontsize=8.5)
    ax.set_title("What the algorithm is asked to fit", fontsize=9.5)
    pp = float((post._Y_treated - post._Y_synthetic).mean())
    ax.text(0.02, 0.97, f"India {pp:+.2f} pp/yr after 2014",
            transform=ax.transAxes, fontsize=8, color="#7a6f52", va="top")
    ax.legend(frameon=False, fontsize=8, loc="lower left", ncol=2,
              handlelength=1.8, columnspacing=1.2, borderaxespad=0.2)

    ax = axes[1]
    w = lv.loc[LX0:LX1]
    y_ind, y_frk = float(w.loc[LX1, "_Y_treated"]), float(frk.loc[LX1])
    d23 = y_ind - y_frk
    ax.axvspan(ANCHOR + 0.5, LX1 + 0.4, color="#efe9da", zorder=0)
    ax.plot(w.index, w._Y_treated, color=IND_C, lw=1.7, zorder=4)
    ax.plot(frk.index, frk.values, color=FRK_C, lw=1.7, ls=(0, (5, 2)), zorder=4)
    # the note below runs across 2014 in this panel, so the rule stops short of it
    ax.axvline(ANCHOR + 0.5, ymax=0.86, color="#555555", lw=1.0, ls=(0, (3, 3)),
               zorder=2)
    # the 2023 gap is 3.7% of the level, too small for a legible bracket at this
    # scale, so it is stated in words in the same corner as the left panel's note
    ax.text(0.02, 0.97,
            f"India ends 2023 ${d23:,.0f} ({100 * d23 / y_frk:+.1f}%) ahead",
            transform=ax.transAxes, fontsize=8, color="#7a6f52", va="top")
    ax.set_xlim(LX0, LX1 + 0.4)
    ax.set_xticks([2005, 2010, 2015, 2020])
    ax.set_ylabel("Income per capita (2021 USD)", fontsize=8.5)
    ax.set_title("What that implies for income per head", fontsize=9.5)

    for ax in axes:
        ax.set_xlabel("Year", fontsize=9)
        ax.grid(axis="y", color="#dddddd", lw=0.6)
        ax.set_axisbelow(True)
        ax.tick_params(labelsize=8)
    fig.tight_layout(w_pad=1.6)
    fig.savefig(OUT / "fig4_growth.png")
    plt.close(fig)
    print(f"  growth: {pp:+.2f} pp/yr | 2023 India ${y_ind:,.0f} vs twin "
          f"${y_frk:,.0f} (gap {d23:+,.0f}) | identity check {err:.1e}")


def fig_placebos(pl, pk):
    """F13: two placebos, both in levels, country against its own twin.

    The India bracket sits at 2013 rather than at the edge of the plot: 2014 and
    2015 are Modi years and do not belong to the placebo's clean window."""
    panels = [(pl, 2008, (1993, 2015), (2007.5, 2015.4), 2013, "India",
               "India, treatment date moved to 2008"),
              (pk, 2014, (1995, END), (2013.5, END + 0.4), END, "Pakistan",
               "Pakistan, treated in 2014")]
    fig, axes = plt.subplots(1, 2, figsize=(7.8, 2.85))
    for ax, (r, t0, (lo, hi), (blo, bhi), yr, country, title) in zip(axes, panels):
        s = r["g"][(r["g"].year >= lo) & (r["g"].year <= hi)]
        ax.axvspan(blo, bhi, color="#efe9da", zorder=0)
        ax.plot(s.year, s._Y_treated, color=IND_C, lw=1.9, label=country, zorder=3)
        ax.plot(s.year, s._Y_synthetic, color=FRK_C, lw=1.9, ls=(0, (5, 2)),
                label=f"Frankenstein {country}", zorder=3)
        ax.axvline(t0 - 0.5, color="#555555", lw=1.0, ls=(0, (3, 3)), zorder=1)
        yt = float(s.loc[s.year == yr, "_Y_treated"].iloc[0])
        ys = float(s.loc[s.year == yr, "_Y_synthetic"].iloc[0])
        # The bracket measures the gap at `yr` but is drawn just past the last
        # plotted year, with leader lines back to it, so it never sits on top of
        # the series.  For India `yr` is 2013 while the lines run to 2015.
        bx = hi + 0.7
        ax.annotate("", xy=(bx, yt), xytext=(bx, ys),
                    arrowprops=dict(arrowstyle="<->", color="#222222", lw=1.0,
                                    shrinkA=0, shrinkB=0))
        for y in (yt, ys):
            ax.plot([yr, bx], [y, y], color="#222222", lw=0.6, ls=(0, (2, 2)),
                    zorder=4)
        ax.annotate(money(yt - ys), xy=(bx + 0.35, (yt + ys) / 2), ha="left",
                    va="center", fontsize=9, fontweight="bold", color=FRK_C)
        ax.set_title(title, fontsize=9.5)
        ax.set_xlim(lo - 0.5, hi + 0.5 + 0.13 * (hi - lo))
        ax.set_xlabel("Year", fontsize=9)
        ax.grid(axis="y", color="#dddddd", lw=0.6)
        ax.set_axisbelow(True)
        ax.tick_params(labelsize=8)
        ax.legend(frameon=False, fontsize=8.5, loc="upper left")
    axes[0].set_ylabel("Real income per capita (2021 USD)", fontsize=9)
    fig.tight_layout()
    fig.savefig(OUT / "fig6_placebos.png")
    plt.close(fig)


def main():
    res_e = {lab: read(se, panel) for lab, panel, se, _ in POOLS}
    res_na = {lab: read(sna, panel) for lab, panel, _, sna in POOLS}
    fig_original(res_e["Authors' 14"])
    fig_levels(res_e)
    fig_weights(res_e)
    fig_gaps(res_e, res_na)
    fig_growth(read("grw14_e", "p14g"), res_e["Authors' 14"])
    fig_placebos(read("pl08_e", "p14"), read("pak53_e", "p53", drop="IND"))
    for f in ["fig1_headline", "fig2_pools", "fig3_weights", "fig4_growth",
              "fig5_concepts", "fig6_placebos"]:
        print(f"  wrote {OUT / (f + '.png')}")


if __name__ == "__main__":
    main()
