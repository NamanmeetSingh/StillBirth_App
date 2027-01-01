"""Score the frozen models on one year: python research/score.py

By default this rehearses on 2023, the tuning year. The test year is read only
when asked for outright:

    python research/score.py --year 2024 --open-test-year

The scores are those in docs/benchmark-protocol.md. Writes docs/scores-<year>.md,
its calibration plot and research/scores-<year>.json: totals only, no records.
"""
import os

# Several processes run side by side, so each takes few threads.
for variable in ("OMP_NUM_THREADS", "OPENBLAS_NUM_THREADS", "MKL_NUM_THREADS"):
    os.environ.setdefault(variable, "2")

import argparse
import hashlib
import json
import sys
import time
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import lightgbm as lgb
import numpy as np
from scipy.special import expit, logit

import train_baselines as t

TEST_YEAR = 2024
RESAMPLES = 1000
RESAMPLE_SEED = 2024
SHARES = (0.1, 0.05)
THRESHOLDS = (0.002, 0.003, 0.004, 0.005, 0.006, 0.007, 0.008, 0.009, 0.01)
TOO_FEW_DEATHS = 100
DETAILED = tuple((task, model) for task in t.YES_NO for model in ("M2", "M4"))
PAIRS = (("M2", "M1"), ("M3", "M2"), ("M4", "M2"))
CHECK_MODELS = ("M2", "M4")  # also scored as trained without 2020 and 2021
CHECK_PAIRS = tuple((f"{model} check", model) for model in CHECK_MODELS)
APP = ("A", "app")  # M2 with its level set on records with no blank
SCORED = DETAILED + (APP,)  # broken down by group as well
GROUPS = {
    "Age": ("Under 20", "20 to 34", "35 to 39", "40 and over", "Not recorded"),
    "BMI before pregnancy": ("Under 18.5", "18.5 to 24.9", "25 to 29.9", "30 and over",
                             "Not recorded"),
    "Previous living children": ("None", "One or more", "Not recorded"),
    "Race and Hispanic origin": (
        "Hispanic", "White", "Black", "American Indian or Alaska Native", "Asian",
        "Native Hawaiian or Pacific Islander", "More than one race", "Origin not recorded"),
    # The last two are the protocol's sensitivity analyses, not subgroups.
    "Blanks": ("No blank", "A blank filled"),
    "Timing": ("Births, and stillbirths dead before labour", "Other stillbirths"),
}
SUBGROUPS = tuple(GROUPS)[:4]
TASKS = {"A": "first visit", "B": "whole pregnancy, with undated diagnoses"}


def check_year(year, opened):
    if year not in (t.TUNE_YEAR, TEST_YEAR):
        raise SystemExit(f"score {t.TUNE_YEAR} or {TEST_YEAR}")
    if year == TEST_YEAR and not opened:
        raise SystemExit(f"{TEST_YEAR} is the test year. It is opened once, after every model "
                         "is fixed: add --open-test-year")


def grouping(x, c, blank, timing):
    """Each record's groups, by what was recorded rather than what was filled."""
    def bands(values, edges):
        return np.where(np.isnan(values), len(edges) + 1, np.digitize(values, edges))

    other = np.zeros(len(blank), bool) if timing is None else timing != 1
    codes = {
        "Age": bands(x["age"], (20, 35, 40)),
        "BMI before pregnancy": bands(x["bmi"], (18.5, 25, 30)),
        "Previous living children": bands(x["priorlive"], (1,)),
        "Race and Hispanic origin": np.where(
            c["hisp"] > 0, 0, np.where(c["hisp"] < 0, 7, c["mrace6"])),
        "Blanks": blank,
        "Timing": other,
    }
    return {name: values.astype(np.int32) for name, values in codes.items()}


def read(data, year, table, seed):
    """One year with blanks filled as for tuning: inputs, outcome and groups."""
    inputs, outcome, codes = [], [], []
    for kind in ("birth", "fetal"):
        with np.load(data / "built" / f"{kind}{year}.npz") as file:
            c = {name: file[name] for name in (*t.FIELDS, "mrace6", "hisp")}
            timing = file["deadtime"] if kind == "fetal" else None
        x = t.prepare(c)
        codes.append(grouping(x, c, t.blank(x), timing))
        t.fill(x, table, np.random.default_rng([seed, year, kind == "fetal"]))
        inputs.append(x)
        outcome.append(np.full(len(x["age"]), kind == "fetal"))

    def join(parts):
        return {name: np.concatenate([part[name] for part in parts]) for name in parts[0]}

    return join(inputs), np.concatenate(outcome), join(codes)


def predict(x, task, run, data, tag=""):
    """Each frozen model's risk for every record."""
    eta = {model: t.linear(design, x, np.array(run[model]["beta"]), task)
           for model, design in (("M1", t.count), ("M2", t.curves), ("M3", t.pairs))}
    path = data / "models" / f"task{task}{tag}_seed{run['seed']}_M4.txt"
    if hashlib.sha256(path.read_bytes()).hexdigest() != run["M4"]["sha256"]:
        raise SystemExit(f"{path} is not the frozen model")
    eta["M4"] = lgb.Booster(model_file=str(path)).predict(
        t.matrix(x, task), raw_score=True, num_threads=2)
    risks = {"M0": np.full(len(x["age"]), run["M0"]["rate"])}
    for model, values in eta.items():
        a, b = run[model]["recalibration"]
        risks[model] = expit(a + b * values.astype(np.float64))
    return risks


def binned(risk, dead):
    """Sorts records into cells by risk, so a resample is only a weighted count.

    There is a cell for each risk a stillbirth was given, one for each threshold,
    and one for each gap between them. Records within a gap cannot change the
    order of any stillbirth, so nothing is lost for ranking. Gaps are also cut
    every 0.01 in log odds, so a cell's mean log odds stands for its records.
    """
    logodds = logit(risk)
    grid = expit(np.arange(logodds.min(), logodds.max(), 0.01))
    edges = np.unique(np.r_[risk[dead], THRESHOLDS, grid])
    below = np.searchsorted(edges, risk)
    cell = 2 * below + (edges[np.minimum(below, len(edges) - 1)] == risk)
    size = 2 * len(edges) + 1
    number = np.bincount(cell, minlength=size)
    return {
        "index": (cell + size * dead).astype(np.int32), "size": size,
        "logodds": np.bincount(cell, logodds, size) / np.maximum(number, 1),
        "cuts": 2 * np.searchsorted(edges, THRESHOLDS) + 1,
        "risk": risk.astype(np.float32), "error": ((risk - dead) ** 2).astype(np.float32),
    }


def auroc(births, deaths):
    """From counts per cell, lowest risk first; a tie counts half."""
    pairs = births.sum() * deaths.sum()
    return deaths @ (np.cumsum(births) - births / 2) / pairs if pairs else np.nan


def newton(design, number, deaths, beta, offset=0):
    for _ in range(50):
        mu = expit(design @ beta + offset)
        step = np.linalg.solve((design * (number * mu * (1 - mu))[:, None]).T @ design,
                               design.T @ (deaths - number * mu))
        beta = beta + step
        if np.abs(step).max() < 1e-9:
            return beta
    raise RuntimeError("calibration fit did not converge")


def calibration(births, deaths, logodds):
    """Intercept with the slope held at 1, and the slope."""
    number = births + deaths
    used = number > 0
    x, number, deaths = logodds[used], number[used], deaths[used]
    one = np.ones((len(x), 1))
    intercept = newton(one, number, deaths, np.zeros(1), x)[0]
    if np.ptp(x) < 1e-9:  # one risk for everyone has no slope
        return intercept, np.nan
    slope = newton(np.column_stack([one, x]), number, deaths, np.array([0.0, 1.0]))[1]
    return intercept, slope


def measures(births, deaths, model, expected, squared):
    """Every score of one model on one (re)sample."""
    number, dead = births.sum() + deaths.sum(), deaths.sum()
    rate = dead / number
    intercept, slope = calibration(births, deaths, model["logodds"])
    d, n = deaths[::-1], (births + deaths)[::-1]  # highest risk first
    caught, flagged = np.cumsum(d), np.cumsum(n)
    hit = d > 0
    out = {"auroc": auroc(births, deaths), "slope": slope, "intercept": intercept,
           "oe": dead / expected, "auprc": d[hit] @ (caught[hit] / flagged[hit]) / dead,
           "brier": 1 - squared / number / (rate * (1 - rate)), "rate": rate}
    for share in SHARES:
        wanted = share * number
        i = np.searchsorted(flagged, wanted)
        # Records tied in the last cell share the remaining places.
        found = caught[i] - d[i] + d[i] * (wanted - (flagged[i] - n[i])) / n[i]
        out[f"caught_{round(100 * share)}"] = found / dead
        out[f"right_{round(100 * share)}"] = found / wanted
    for threshold, cut in zip(THRESHOLDS, model["cuts"]):
        true, false = deaths[cut:].sum(), births[cut:].sum()
        out[f"nb_{threshold}"] = (true - false * threshold / (1 - threshold)) / number
    return out


def tally(models, codes, weight, detailed=()):
    """All scores, keyed by (task, model, ...), for records counted `weight` times."""
    out = {}
    for key, model in models.items():
        size = model["size"]
        counts = np.bincount(model["index"], weight, 2 * size)
        scores = measures(counts[:size], counts[size:], model,
                          weight @ model["risk"], weight @ model["error"])
        out.update({(*key, name): value for name, value in scores.items()})
        if key not in detailed:
            continue
        weighted = weight * model["risk"]
        for name, code in codes.items():
            groups = len(GROUPS[name])
            counts = np.bincount(model["index"] + 2 * size * code, weight,
                                 2 * size * groups).reshape(groups, 2, size)
            expected = np.bincount(code, weighted, groups)
            for group, (births, deaths) in enumerate(counts):
                where = (*key, name, group)
                out[(*where, "deaths")] = deaths.sum()
                out[(*where, "auroc")] = auroc(births, deaths)
                out[(*where, "oe")] = deaths.sum() / expected[group] if expected[group] else np.nan
                if (name, group) == ("Blanks", 0):
                    out[(*where, "slope")] = calibration(births, deaths, model["logodds"])[1]
    for task in {task for task, _ in models}:
        for better, worse in PAIRS + CHECK_PAIRS:
            if (task, better) in models:
                out[(task, f"{better}-{worse}")] = (out[(task, better, "auroc")]
                                                    - out[(task, worse, "auroc")])
    return out


SHARED = None


def share(*arrays):
    global SHARED
    SHARED = arrays


def resample(index):
    models, codes = SHARED
    n = len(codes["Age"])
    drawn = np.random.default_rng([RESAMPLE_SEED, index]).integers(0, n, n)
    return tally(models, codes, np.bincount(drawn, minlength=n).astype(np.float64), SCORED)


def models_for(data, year, table, frozen, seed):
    x, dead, codes = read(data, year, table, seed)
    risks = {}
    for task in TASKS:
        run = frozen["tasks"][task]["seeds"][seed]
        other = frozen["check"]["tasks"][task]["seeds"][seed]
        assert run["seed"] == other["seed"] == seed
        risks.update({(task, model): risk
                      for model, risk in predict(x, task, run, data).items()})
        without = predict(x, task, other, data, t.CHECK)
        risks.update({(task, f"{model} check"): without[model] for model in CHECK_MODELS})
    if seed == 0:  # there is one app model, made from the first seed's M2
        a, b = frozen["app"]["recalibration"]
        eta = t.linear(t.curves, x, np.array(frozen["app"]["beta"]), "A")
        risks[APP] = expit(a + b * eta.astype(np.float64))
    return {key: binned(risk, dead) for key, risk in risks.items()}, codes, risks, dead


def seed_scores(job):
    data, year, table, frozen, seed = job
    models, codes, _, _ = models_for(data, year, table, frozen, seed)
    return tally(models, codes, np.ones(len(codes["Age"])))


def tenths(risk, dead):
    """Mean risk given and share that died, in ten equal groups from low to high risk."""
    order = np.lexsort((np.random.default_rng(0).random(len(risk)), risk))
    return [(float(risk[part].mean()), float(dead[part].mean()), len(part))
            for part in np.array_split(order, 10)]


def plot(curves, year, path):
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt

    styles = {"M2": ("#257de0", "o", "M2 logistic regression"),
              "M4": ("#f47230", "s", "M4 boosted trees")}
    top = 100 * 1.08 * max(max(p, o + 1.96 * (o * (1 - o) / n) ** 0.5)
                           for points in curves.values() for p, o, n in points)
    figure, axes = plt.subplots(1, 2, figsize=(9, 4.6), sharex=True, sharey=True)
    for axis, task in zip(axes, TASKS):
        axis.plot([0, top], [0, top], color="#999999", linewidth=1, linestyle="--",
                  label="Perfect calibration")
        for model, (colour, marker, label) in styles.items():
            predicted, observed, n = map(np.array, zip(*curves[task, model]))
            error = 196 * np.sqrt(observed * (1 - observed) / n)
            axis.errorbar(100 * predicted, 100 * observed, error, color=colour, marker=marker,
                          markersize=6, linewidth=2, elinewidth=1, label=label)
        axis.set_title(f"Task {task}: {TASKS[task].split(',')[0]}", fontsize=10, color="#191919")
        axis.set_xlabel("Mean risk given (%)", color="#666666")
        axis.set_xlim(0, top)
        axis.set_ylim(0, top)
        axis.grid(color="#eeeeee", linewidth=0.8)
        axis.set_axisbelow(True)
        axis.spines[["top", "right"]].set_visible(False)
        axis.tick_params(colors="#666666")
    axes[0].set_ylabel("Share that were stillbirths (%)", color="#666666")
    axes[0].legend(frameon=False, fontsize=9)
    figure.suptitle(f"Calibration in {year}, ten equal groups by risk (bars are 95% intervals)",
                    fontsize=11, color="#191919")
    figure.tight_layout()
    figure.savefig(path, dpi=150)
    plt.close(figure)


def report(year, result):
    point, low, high = result["point"], result["low"], result["high"]
    seeds, curves, facts = result["seeds"], result["curves"], result["facts"]
    rehearsal = year == t.TUNE_YEAR

    def number(x, digits):
        return f"{round(float(x), digits) + 0.0:.{digits}f}"  # never "-0.00"

    def value(key, digits=3, scale=1.0):
        if not np.isfinite(point[key]):
            return "-"
        shown, bottom, top = (number(scale * part[key], digits) for part in (point, low, high))
        return f"{shown} [{bottom}, {top}]"

    def over_seeds(key, digits=3):
        values = [point[key], *(seed[key] for seed in seeds)]
        return f"{min(values):.{digits}f} to {max(values):.{digits}f}"

    title = (f"# Scores on {year}: a rehearsal, not results" if rehearsal
             else f"# Results: scores on {year}")
    parts = [
        title + "\n",
        "Written by `research/score.py`."
        + (" 2023 chose the settings and refitted the risks, so calibration is perfect by "
           "construction and the other figures may lean optimistic. 2024 has not been opened."
           if rehearsal else "") + "\n",
        f"{facts['births']:,} live births and {facts['deaths']:,} stillbirths "
        f"({100 * facts['deaths'] / (facts['births'] + facts['deaths']):.2f}%). A blank was filled "
        f"in {100 * facts['blank_deaths']:.1f}% of the stillbirths and "
        f"{100 * facts['blank_births']:.1f}% of the live births.\n",
        f"Each figure is the first seed's, with a 95% interval from {facts['resamples']:,} "
        "resamples in brackets. Models fitted with the other four seeds give the ranges. "
        f"Frozen models: `{facts['frozen_sha256'][:12]}`; trained without 2020 and 2021: "
        f"`{facts['check_sha256'][:12]}`.\n",
    ]
    for task, name in TASKS.items():
        parts += [
            f"## Task {task}: {name}\n",
            t.table_text(
                ["Model", "AUROC", "AUROC over seeds", "Calibration slope", "Observed / expected",
                 "Calibration intercept"],
                [[f"{model} {label}", value((task, model, "auroc")),
                  over_seeds((task, model, "auroc")), value((task, model, "slope"), 2),
                  value((task, model, "oe"), 2), value((task, model, "intercept"), 2)]
                 for model, label in t.MODELS.items()]),
            "Precision-recall area (beside the stillbirth rate of "
            f"{point[(task, 'M0', 'rate')]:.4f}), what the riskiest 10% and 5% hold, and the "
            "scaled Brier score.\n",
            t.table_text(
                ["Model", "PR area", "Stillbirths caught, top 10% (%)",
                 "Flags that are right, top 10% (%)", "Caught, top 5% (%)", "Right, top 5% (%)",
                 "Scaled Brier (%)"],
                [[model, value((task, model, "auprc"), 4), value((task, model, "caught_10"), 1, 100),
                  value((task, model, "right_10"), 2, 100), value((task, model, "caught_5"), 1, 100),
                  value((task, model, "right_5"), 2, 100), value((task, model, "brier"), 3, 100)]
                 for model in t.MODELS]),
            "### Net benefit, per 10,000 pregnancies\n",
            "Stillbirths correctly flagged, less false alarms weighted by the threshold. A model "
            "helps only where it beats both flagging everyone and flagging no one (0).\n",
            t.table_text(
                ["Flag at a risk of", "Flag everyone", *t.MODELS],
                [[f"{100 * threshold:.1f}%",
                  number(1e4 * (point[(task, "M0", "rate")]
                                - (1 - point[(task, "M0", "rate")]) * threshold / (1 - threshold)), 1),
                  *(number(1e4 * point[(task, model, f"nb_{threshold}")], 1) for model in t.MODELS)]
                 for threshold in THRESHOLDS]),
            "### Subgroups\n",
            f"Groups with fewer than {TOO_FEW_DEATHS} stillbirths are too small to judge. A blank "
            "is filled with a typical value, so no model can raise the risk of a record for having "
            "one.\n",
        ]
        rows = []
        for grouping_name in SUBGROUPS:
            for group, label in enumerate(GROUPS[grouping_name]):
                deaths = point[(task, "M2", grouping_name, group, "deaths")]
                if not deaths:
                    continue
                cells = [("too small" if deaths < TOO_FEW_DEATHS else
                          value((task, model, grouping_name, group, key), digits))
                         for model in ("M2", "M4") for key, digits in (("auroc", 3), ("oe", 2))]
                rows.append([grouping_name, label, f"{deaths:,.0f}", *cells])
        parts += [
            t.table_text(["By", "Group", "Stillbirths", "M2 AUROC", "M2 observed / expected",
                          "M4 AUROC", "M4 observed / expected"], rows),
            "### Sensitivity analyses\n",
            "Risks were refitted on all records, blanks included. Observed / expected under 1 on "
            "records with no blank means the risks run high for complete answers.\n",
            t.table_text(
                ["Scored on", "Model", "Stillbirths", "AUROC", "Calibration slope",
                 "Observed / expected"],
                [["Records with no blank", model,
                  f"{point[(task, model, 'Blanks', 0, 'deaths')]:,.0f}",
                  value((task, model, "Blanks", 0, "auroc")),
                  value((task, model, "Blanks", 0, "slope"), 2),
                  value((task, model, "Blanks", 0, "oe"), 2)] for model in ("M2", "M4")]
                + [["Stillbirths dead before labour, against all births", model,
                    f"{point[(task, model, 'Timing', 0, 'deaths')]:,.0f}",
                    value((task, model, "Timing", 0, "auroc")), "-", "-"]
                   for model in ("M2", "M4")]
                + [["Trained without 2020 and 2021", model, f"{facts['deaths']:,}",
                    value((task, f"{model} check", "auroc")),
                    value((task, f"{model} check", "slope"), 2),
                    value((task, f"{model} check", "oe"), 2)] for model in CHECK_MODELS]),
            "AUROC without 2020 and 2021, less the main model's, on the same records: "
            + "; ".join(f"{model} {value((task, f'{better}-{model}'), 4)}"
                        for better, model in CHECK_PAIRS) + ".\n",
        ]

    def verdict(holds):
        return "yes" if holds else "no"

    parts += [
        "## Stated in advance\n",
        ("Shown for the rehearsal only; 2024 decides.\n" if rehearsal else ""),
        t.table_text(
            ["AUROC difference", *(f"Task {task}" for task in TASKS)],
            [[f"{better} minus {worse}",
              *(value((task, f"{better}-{worse}"), 4) for task in TASKS)]
             for better, worse in PAIRS]),
        t.table_text(
            ["Expectation", *(f"Task {task}" for task in TASKS)],
            [["M2 beats M1 by at least 0.02",
              *(verdict(point[(task, "M2-M1")] >= 0.02) for task in TASKS)],
             ["M4 beats M2 by less than 0.01",
              *(verdict(point[(task, "M4-M2")] < 0.01) for task in TASKS)]]),
        "## What goes into the app\n",
    ]
    gain, slope = point[("A", "M2-M1")], point[("A", "M2", "slope")]
    ships = gain >= 0.02 and 0.9 <= slope <= 1.1
    parts += [
        f"M2 on task A beats M1 by {gain:.3f} (needs 0.02) with a calibration slope of "
        f"{slope:.2f} (needs 0.9 to 1.1): "
        + ("this cannot be judged on the year that refitted the risks.\n" if rehearsal else
           f"**it {'ships' if ships else 'does not ship'}**.\n"),
        "The app's copy keeps M2's coefficients and slope, so it ranks as M2 does, and takes "
        "its level from 2023 records with no blank (`research/app_model.json`, "
        f"`{facts['app_sha256'][:12]}`). Observed / expected:\n",
        t.table_text(
            ["Level set on", "All records", "Records with no blank"],
            [[label, value((*key, "oe"), 2), value((*key, "Blanks", 0, "oe"), 2)]
             for label, key in (("All 2023 records (the benchmark's M2)", ("A", "M2")),
                                ("2023 records with no blank (the app's)", APP))]),
        "One level cannot fit both: more stillbirth records than birth records have a blank, so "
        "records with none die less often.\n",
        "## Calibration\n",
        f"![Calibration of M2 and M4 in {year}](scores-{year}-calibration.png)\n",
        t.table_text(
            ["Tenth, low to high",
             *(f"{task} {model}: given / died (%)" for task, model in DETAILED)],
            [[i + 1, *(f"{100 * curves[task, model][i][0]:.3f} / "
                       f"{100 * curves[task, model][i][1]:.3f}" for task, model in DETAILED)]
             for i in range(10)]),
    ]
    return "\n".join(parts)


def plain(scores):
    """Tuple keys and NumPy numbers, made fit for JSON."""
    return {"|".join(map(str, key)): (float(v) if np.isfinite(v) else None)
            for key, v in scores.items()}


def main(data, year, resamples, workers):
    root = Path(__file__).parent.parent
    main_file = root / "research" / "frozen_models.json"
    check_file = root / "research" / f"frozen{t.CHECK}.json"
    frozen = json.loads(main_file.read_bytes())
    app_file = root / "research" / "app_model.json"
    frozen["check"] = json.loads(check_file.read_bytes())
    frozen["app"] = json.loads(app_file.read_bytes())
    for part, path in (("check", check_file), ("app", app_file)):
        if frozen[part]["main_sha256"] != t.fingerprint(main_file):
            raise SystemExit(f"{path.name} was fitted beside other main models")
    table = t.fill_table(data)
    began = time.time()

    def say(message):
        print(f"{message} [{time.time() - began:.0f}s]", flush=True)

    with ProcessPoolExecutor(2) as pool:
        seeds = list(pool.map(seed_scores,
                              [(data, year, table, frozen, seed) for seed in range(1, 5)]))
    say("scored seeds 1 to 4")
    models, codes, risks, dead = models_for(data, year, table, frozen, 0)
    point = tally(models, codes, np.ones(len(dead)), SCORED)
    say("scored seed 0")

    if year == t.TUNE_YEAR:  # the same models on the same year must give the same figures
        for seed, scores in enumerate([point, *seeds]):
            for task in TASKS:
                before = frozen["tasks"][task]["seeds"][seed]["scores"]
                other = frozen["check"]["tasks"][task]["seeds"][seed]["scores"]
                expected = {**before, **{f"{m} check": other[m] for m in CHECK_MODELS}}
                for model, figures in expected.items():
                    for name in ("auroc", "auprc"):
                        gap = scores[(task, model, name)] - figures[name]
                        assert abs(gap) < 1e-6, (seed, task, model, name, gap)
        say("matches the tuning run's AUROC and PR area for every model and seed")
        # The app's level was set here, and moving a level cannot change the ranking.
        assert abs(point[(*APP, "Blanks", 0, "oe")] - 1) < 1e-5
        assert abs(point[(*APP, "auroc")] - point[("A", "M2", "auroc")]) < 1e-9

    curves = {key: tenths(risks[key], dead) for key in DETAILED}
    blank = codes["Blanks"] == 1
    facts = {
        "births": int((~dead).sum()), "deaths": int(dead.sum()),
        "blank_births": float(blank[~dead].mean()), "blank_deaths": float(blank[dead].mean()),
        "resamples": resamples, "frozen_sha256": t.fingerprint(main_file),
        "check_sha256": t.fingerprint(check_file), "app_sha256": t.fingerprint(app_file),
    }
    del risks
    with ProcessPoolExecutor(workers, initializer=share, initargs=(models, codes)) as pool:
        drawn = []
        for scores in pool.map(resample, range(resamples), chunksize=5):
            drawn.append(scores)
            if len(drawn) % 100 == 0:
                say(f"{len(drawn)} resamples")
    low, high = {}, {}
    for key in point:
        values = np.array([scores[key] for scores in drawn])
        finite = values[np.isfinite(values)]
        low[key], high[key] = (np.percentile(finite, (2.5, 97.5)) if len(finite)
                               else (np.nan, np.nan))

    result = {"point": point, "low": low, "high": high, "seeds": seeds, "curves": curves,
              "facts": facts}
    plot(curves, year, root / "docs" / f"scores-{year}-calibration.png")
    (root / "docs" / f"scores-{year}.md").write_text(report(year, result), encoding="utf-8")
    (root / "research" / f"scores-{year}.json").write_text(json.dumps({
        "facts": facts, "point": plain(point), "low": plain(low), "high": plain(high),
        "seeds": [plain(scores) for scores in seeds],
        "calibration": {"|".join(key): value for key, value in curves.items()},
    }, indent=1), encoding="utf-8")
    say("written")


if __name__ == "__main__":
    options = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    options.add_argument("--data", type=Path, default=Path.home() / "stillbirth-data")
    options.add_argument("--year", type=int, default=t.TUNE_YEAR)
    options.add_argument("--open-test-year", action="store_true")
    options.add_argument("--resamples", type=int, default=RESAMPLES)
    options.add_argument("--workers", type=int, default=4)
    args = options.parse_args()
    check_year(args.year, args.open_test_year)
    main(args.data, args.year, args.resamples, args.workers)
