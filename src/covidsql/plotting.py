"""Shared chart style: one consistent, colour-blind-checked look for every figure.

Colours follow a validated categorical order (blue, orange, aqua, yellow, ...);
text never takes a series colour; grid and axes stay recessive.
"""
from __future__ import annotations

from pathlib import Path

import matplotlib as mpl
import matplotlib.pyplot as plt

SERIES = ["#257de0", "#f47230", "#00b894", "#f2a600", "#ee7fac", "#008a17", "#6a4ce2", "#ec4647"]
BLUE, ORANGE, AQUA, YELLOW, MAGENTA, GREEN, VIOLET, RED = SERIES
TEXT = "#191919"
TEXT_2 = "#666666"
GRID = "#e6e6e6"
NEUTRAL = "#b3b3b3"
SEQ_BLUE = ["#f4f9ff", "#cce3fd", "#9dc8f7", "#6aabf1", "#338ced", "#2370cd", "#1757ac", "#0e3d7e"]


def set_style() -> None:
    mpl.rcParams.update({
        "figure.facecolor": "white",
        "axes.facecolor": "white",
        "savefig.facecolor": "white",
        "font.family": "DejaVu Sans",
        "font.size": 10,
        "text.color": TEXT,
        "axes.labelcolor": TEXT_2,
        "axes.edgecolor": NEUTRAL,
        "axes.linewidth": 0.8,
        "axes.spines.top": False,
        "axes.spines.right": False,
        "axes.grid": True,
        "axes.axisbelow": True,
        "grid.color": GRID,
        "grid.linewidth": 0.8,
        "xtick.color": TEXT_2,
        "ytick.color": TEXT_2,
        "xtick.major.size": 0,
        "ytick.major.size": 0,
        "axes.prop_cycle": mpl.cycler(color=SERIES),
        "legend.frameon": False,
        "lines.linewidth": 2,
        "axes.titlesize": 12,
        "axes.titleweight": "bold",
        "axes.titlelocation": "left",
        "figure.dpi": 110,
    })


def finish(fig, main: str, sub: str | None = None, src: str | None = None) -> None:
    """Lay out the figure, then place title, subtitle and source in fixed-inch
    bands so they never collide, whatever the figure height."""
    h = fig.get_figheight()
    top_band = (0.75 if sub else 0.5) / h
    bottom_band = (0.3 if src else 0.05) / h
    fig.tight_layout(rect=(0, bottom_band, 1, 1 - top_band))
    fig.text(0.01, 1 - 0.12 / h, main, ha="left", va="top", fontsize=13, fontweight="bold", color=TEXT)
    if sub:
        fig.text(0.01, 1 - 0.42 / h, sub, ha="left", va="top", fontsize=10, color=TEXT_2)
    if src:
        fig.text(0.01, 0.06 / h, src, ha="left", va="bottom", fontsize=8, color=TEXT_2)


def save(fig, path: str | Path) -> Path:
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    fig.savefig(path, dpi=150, bbox_inches="tight")
    plt.close(fig)
    return path
