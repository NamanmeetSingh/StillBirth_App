"""The protocol's checks before any model: python research/check_dataset.py

Reads what build_dataset.py wrote and writes docs/dataset-report.md, which holds
totals only. 2024 is the test year, so it is only counted.
"""
import argparse
import json
from pathlib import Path

import numpy as np

from build_dataset import YEARS

TRAINING = [year for year in YEARS if year != 2024]

# "Not stated" per cent from each year's user guide, 2018 to 2023.
GUIDE = {
    ("birth", "height"): [0.5, 0.5, 0.4, 0.5, 0.5, 0.5],
    ("birth", "cig0"): [0.4, 0.5, 0.4, 0.4, 0.4, 0.4],
    ("fetal", "height"): [6.1, 5.9, 5.8, 5.9, 6.3, 6.5],
    ("fetal", "cig0"): [6.9, 8.1, 8.0, 8.0, 8.6, 8.9],
}

INPUTS = {
    "height": "Height", "bmi10": "BMI", "cig0": "Smoked before pregnancy",
    "priorlive": "Previous live births", "interval": "Months since last birth",
    "cesar": "Previous caesarean", "pdiab": "Diabetes before pregnancy",
    "phype": "Long-term high blood pressure", "artec": "Assisted reproduction",
    "cig1": "Smoked in 1st trimester", "cig2": "Smoked in 2nd trimester",
    "gdiab": "Gestational diabetes", "ghype": "Gestational hypertension",
}

# What is averaged over the known values. A column read from the wrong place
# would show up here as an implausible figure.
PROFILE = {
    "mager": ("Age, mean years", lambda v: v),
    "height": ("Height, mean inches", lambda v: v),
    "bmi10": ("BMI, mean", lambda v: v / 10),
    "cig0": ("Smoked before pregnancy, %", lambda v: 100 * (v > 0)),
    "priorlive": ("No previous living child, %", lambda v: 100 * (v == 0)),
    "cesar": ("Previous caesarean, %", lambda v: 100 * (v == 1)),
    "pdiab": ("Diabetes before pregnancy, %", lambda v: 100 * (v == 1)),
    "gdiab": ("Gestational diabetes, %", lambda v: 100 * (v == 1)),
    "phype": ("Long-term high blood pressure, %", lambda v: 100 * (v == 1)),
    "ghype": ("Gestational hypertension, %", lambda v: 100 * (v == 1)),
    "artec": ("Assisted reproduction, %", lambda v: 100 * (v == 1)),
}

# Signs that the current delivery leaked into the history fields.
HISTORY = {
    "No living child, yet previous caesarean":
        lambda c: (c["priorlive"] == 0, c["cesar"] == 1),
    "No living child, yet a date for a last live birth":
        lambda c: (c["priorlive"] == 0, (c["interval"] >= 0) & (c["interval"] != 888)),
    "Living child, interval of 0 to 3 months":
        lambda c: (c["priorlive"] >= 1, (c["interval"] >= 0) & (c["interval"] <= 3)),
    "A previous child who died":
        lambda c: (c["priordead"] >= 0, c["priordead"] >= 1),
}


def table(header, rows):
    lines = ["| " + " | ".join(header) + " |", "|---" * len(header) + "|"]
    lines += ["| " + " | ".join(str(cell) for cell in row) + " |" for row in rows]
    return "\n".join(lines) + "\n"


def percent(part, whole, places=1):
    return f"{100 * part / whole:.{places}f}" if whole else "-"


def main(data, out):
    kinds = ("birth", "fetal")
    counts = {(kind, year): json.loads((data / "built" / f"{kind}{year}.json").read_text())
              for kind in kinds for year in YEARS}

    records = [[kind, year, f"{c['read']:,}", f"{c['official']:,}",
                "yes" if c["read"] == c["official"] else "**NO**",
                sum(c["invalid"].values())]
               for (kind, year), c in counts.items()]
    removed = [[kind, year, *(f"{c[key]:,}" for key in
                ("foreign", "plurality_unknown", "multiple", "gestation_unknown",
                 "under_28", "included"))]
               for (kind, year), c in counts.items()]

    rates = []
    for (kind, name), expected in GUIDE.items():
        for year, guide in zip(TRAINING, expected):
            unknown, reported = counts[kind, year]["guide"][name]
            found = 100 * unknown / reported
            rates.append([kind, INPUTS[name], year, guide, f"{found:.1f}",
                          "yes" if abs(found - guide) <= 0.25 else "**NO**"])

    missing = {(kind, name): [0, 0] for kind in kinds for name in INPUTS}
    history = {(kind, check): [0, 0] for kind in kinds for check in HISTORY}
    died = {}
    profile = {(kind, name): [0.0, 0] for kind in kinds for name in PROFILE}
    for kind in kinds:
        for year in TRAINING:
            with np.load(data / "built" / f"{kind}{year}.npz") as file:
                c = {name: file[name] for name in (*INPUTS, "priordead", "mager")}
            for name in INPUTS:
                # The interval only matters when there is a living child.
                who = c["priorlive"] >= 1 if name == "interval" else np.ones(len(c[name]), bool)
                missing[kind, name][0] += int((who & (c[name] < 0)).sum())
                missing[kind, name][1] += int(who.sum())
            for name, (_, value) in PROFILE.items():
                known = c[name][c[name] >= 0]
                profile[kind, name][0] += float(value(known).sum())
                profile[kind, name][1] += len(known)
            for check, rule in HISTORY.items():
                among, hit = rule(c)
                history[kind, check][0] += int((among & hit).sum())
                history[kind, check][1] += int(among.sum())
            died[kind, year] = percent((c["priordead"] >= 1).sum(), (c["priordead"] >= 0).sum(), 2)

    size = [[year, f"{counts['birth', year]['included']:,}",
             f"{counts['fetal', year]['included']:,}",
             f"{1000 * counts['fetal', year]['included'] / (counts['fetal', year]['included'] + counts['birth', year]['included']):.2f}"]
            for year in TRAINING]

    late = sum(counts["fetal", year]["plurality_unknown_28plus"] for year in TRAINING)
    out.write_text("\n".join([
        "# Dataset build report\n",
        "Written by `research/check_dataset.py` from the CDC files. Totals only; no records. "
        "2024 is the test year, so it is only counted.\n",
        "## Records read against the user guides\n",
        table(["File", "Year", "Read", "Guide", "Match", "Invalid values"], records),
        "## Removed by each rule, and kept\n",
        "Applied left to right: residents, then one baby, then 28 weeks or more.\n",
        table(["File", "Year", "Not US resident", "Plurality unknown", "Twins or more",
               "Gestation unknown", "Under 28 weeks", "Kept"], removed),
        f"Of the fetal deaths with unknown plurality, {late} in 2018 to 2023 were at 28 weeks or more.\n",
        "## Kept records, 2018 to 2023\n",
        table(["Year", "Live births", "Fetal deaths", "Deaths per 1,000"], size),
        "## Who is in the data, 2018 to 2023\n",
        "Among known values.\n",
        table(["Input", "Live births", "Fetal deaths"],
              [[label, *(f"{profile[kind, name][0] / profile[kind, name][1]:.1f}" for kind in kinds)]
               for name, (label, _) in PROFILE.items()]),
        "## Unknown rates against the guides (%)\n",
        "All US residents; fetal deaths at 20 weeks or more.\n",
        table(["File", "Item", "Year", "Guide", "Built", "Within 0.25"], rates),
        "## Unknown at 28 weeks or more, one baby, 2018 to 2023 (%)\n",
        table(["Input", "Live births", "Fetal deaths"],
              [[label, percent(*missing["birth", name]), percent(*missing["fetal", name])]
               for name, label in INPUTS.items()]),
        "## History fields by outcome, 2018 to 2023 (%)\n",
        table(["Check", "Live births", "Fetal deaths"],
              [[check, percent(*history["birth", check], 2), percent(*history["fetal", check], 2)]
               for check in HISTORY]),
        "Previous child who died, by year (%):\n",
        table(["Year", "Live births", "Fetal deaths"],
              [[year, died["birth", year], died["fetal", year]] for year in TRAINING]),
    ]), encoding="utf-8")


if __name__ == "__main__":
    options = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    options.add_argument("--data", type=Path, default=Path.home() / "stillbirth-data")
    options.add_argument("--out", type=Path,
                         default=Path(__file__).parent.parent / "docs" / "dataset-report.md")
    args = options.parse_args()
    main(args.data, args.out)
