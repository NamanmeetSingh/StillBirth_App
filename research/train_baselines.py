"""Fit and tune the protocol's baselines: python research/train_baselines.py

Trains on 2018 to 2022, tunes and recalibrates on 2023, and refuses to read
2024. The rules are in docs/benchmark-protocol.md. Writes
research/frozen_models.json and docs/tuning-report.md (totals only); the
boosted-tree files stay beside the data.

With --without-2020-2021 it fits the protocol's sensitivity check instead: the
same models and settings on fewer years, frozen in a file of its own. With --app
it freezes the app's copy of M2, whose level comes from records with no blank.
"""
import os

# The two tasks run side by side, so each takes half of an 8-thread laptop.
for variable in ("OMP_NUM_THREADS", "OPENBLAS_NUM_THREADS", "MKL_NUM_THREADS"):
    os.environ.setdefault(variable, "4")

import argparse
import hashlib
import json
import time
import warnings
from collections import Counter
from concurrent.futures import ProcessPoolExecutor
from itertools import combinations
from pathlib import Path

import lightgbm as lgb
import numpy as np
import scipy
import sklearn
from scipy.optimize import brentq
from scipy.special import expit, logit
from sklearn.exceptions import ConvergenceWarning
from sklearn.linear_model import LogisticRegression, enet_path
from sklearn.metrics import average_precision_score, log_loss, roc_auc_score

TRAIN_YEARS = range(2018, 2023)
CHECK_YEARS = (2018, 2019, 2022)
CHECK = "_without_2020_2021"  # marks the check's files
TUNE_YEAR = 2023
BIRTH_SHARE = 0.05
SEEDS = range(5)
SETTINGS = 30
THREADS = 4

FIELDS = ("mager", "height", "bmi10", "cig0", "cig1", "cig2", "priorlive", "interval",
          "cesar", "pdiab", "gdiab", "phype", "ghype", "artec")
NUMBERS = ("age", "height", "bmi", "priorlive", "interval")
YES_NO = {"A": ("smoked", "cesar", "pdiab", "phype", "artec")}
YES_NO["B"] = YES_NO["A"] + ("smoked_preg", "gdiab", "ghype")
KNOTS = {
    "age": (18, 23, 28, 33, 40), "height": (59, 62, 64, 66, 69), "bmi": (19, 23, 26, 31, 42),
    "priorlive": (1, 2, 3, 5),
    "log_interval": tuple(np.log((9, 18, 36, 72, 144)).round(4).tolist()),
}
MODELS = {"M0": "Same risk for everyone", "M1": "Count of risk factors",
          "M2": "Logistic regression, smooth curves", "M3": "Elastic net, all pairs",
          "M4": "Boosted trees (LightGBM)"}


def load(data, kind, year):
    if year > TUNE_YEAR:
        raise ValueError(f"{year} is the test year and stays unopened")
    with np.load(data / "built" / f"{kind}{year}.npz") as file:
        return {name: file[name] for name in FIELDS}


def prepare(c):
    """The protocol's inputs from the built columns; NaN where missing."""
    def known(values, scale=1):
        return np.where(values < 0, np.nan, values / scale).astype(np.float32)

    def yes_no(yes, no):
        return np.where(yes, 1, np.where(no, 0, np.nan)).astype(np.float32)

    # 888 means no earlier live birth; with one baby, 000 to 003 are impossible.
    interval = (c["interval"] >= 4) & (c["interval"] <= 300)
    return {
        "age": known(c["mager"]), "height": known(c["height"]), "bmi": known(c["bmi10"], 10),
        "priorlive": known(c["priorlive"]),
        "interval": np.where(interval, c["interval"], np.nan).astype(np.float32),
        "smoked": yes_no(c["cig0"] > 0, c["cig0"] == 0),
        "smoked_preg": yes_no((c["cig1"] > 0) | (c["cig2"] > 0),
                              (c["cig1"] == 0) & (c["cig2"] == 0)),
        **{name: known(c[name]) for name in
           ("cesar", "pdiab", "gdiab", "phype", "ghype", "artec")},
    }


def fill_table(data):
    """Each input's known values over all training-year records, with their shares."""
    totals = {}
    for year in TRAIN_YEARS:
        for kind in ("birth", "fetal"):
            x = prepare(load(data, kind, year))
            for name, values in x.items():
                if name == "interval":
                    values = values[x["priorlive"] > 0]
                found, number = np.unique(values[~np.isnan(values)], return_counts=True)
                totals.setdefault(name, Counter()).update(
                    dict(zip(found.tolist(), number.tolist())))
    table = {}
    for name, counter in totals.items():
        known, number = map(np.array, zip(*sorted(counter.items())))
        table[name] = (known, number / number.sum())
    return table


def fill(x, table, rng):
    """Puts a random known value in each gap. No living child means no interval."""
    for name, values in x.items():
        gaps = np.flatnonzero(np.isnan(values))
        known, share = table[name]
        values[gaps] = rng.choice(known, len(gaps), p=share)
    x["interval"][x["priorlive"] == 0] = 0  # 0 stands for "none"


def blank(x):
    """Records with any input missing. No interval is needed without a living child."""
    gaps = {name: np.isnan(values) for name, values in x.items()}
    gaps["interval"] &= x["priorlive"] > 0
    return np.any(list(gaps.values()), axis=0)


def draw(data, years, birth_share, table, seed, complete=False):
    """Inputs, outcome and which records had a blank, keeping a share of live births.

    With complete=True, records with a blank are left out. Training must do that:
    blanks are far commoner for fetal deaths, and independently filled values make
    odd pairs that a model can learn to read as "this record had a blank".
    """
    parts, outcome, blanks = [], [], []
    for year in years:
        for kind in ("birth", "fetal"):
            rng = np.random.default_rng([seed, year, kind == "fetal"])
            columns = load(data, kind, year)
            if kind == "birth" and birth_share < 1:
                kept = rng.random(len(columns["mager"])) < birth_share
                columns = {name: values[kept] for name, values in columns.items()}
            x = prepare(columns)
            gaps = blank(x)
            if complete:
                x = {name: values[~gaps] for name, values in x.items()}
                gaps = gaps[~gaps]
            fill(x, table, rng)
            parts.append(x)
            blanks.append(gaps)
            outcome.append(np.full(len(x["age"]), kind == "fetal", np.int8))
    return ({name: np.concatenate([part[name] for part in parts]) for name in parts[0]},
            np.concatenate(outcome), np.concatenate(blanks))


def count(x, task):
    """M1's only term: how many of the app's risk factors are present."""
    smoked = x["smoked"] > 0
    if task == "B":
        smoked = smoked | (x["smoked_preg"] > 0)
    factors = [x["age"] >= 35, x["bmi"] >= 25, x["priorlive"] == 0, smoked,
               x["pdiab"], x["phype"], x["artec"]]
    if task == "B":
        factors += [x["gdiab"], x["ghype"]]
    return np.sum(factors, axis=0, dtype=np.float64)[:, None]


def rcs(values, knots):
    """Restricted cubic spline: curved between the outer knots, straight beyond them."""
    first, before, last = knots[0], knots[-2], knots[-1]

    def cube(knot):
        return np.clip(values - knot, 0, None) ** 3

    return [values] + [
        (cube(knot) - cube(before) * (last - knot) / (last - before)
         + cube(last) * (before - knot) / (last - before)) / (last - first) ** 2
        for knot in knots[:-2]]


def curves(x, task):
    """M2's terms."""
    x = {name: values.astype(np.float64) for name, values in x.items()}
    has = x["priorlive"] > 0
    columns = [*rcs(x["age"], KNOTS["age"]), *rcs(x["height"], KNOTS["height"]),
               *rcs(x["bmi"], KNOTS["bmi"]), ~has]
    columns += [term * has for term in
                rcs(np.clip(x["priorlive"], 1, 8), KNOTS["priorlive"])]
    columns += [term * has for term in
                rcs(np.log(np.maximum(x["interval"], 1)), KNOTS["log_interval"])]
    columns += [x[name] for name in YES_NO[task]]
    return np.column_stack(columns)


def pairs(x, task):
    """M3's terms: M2's, plus the product of every pair of inputs."""
    has = x["priorlive"] > 0
    single = {
        "age": x["age"] - 29, "height": x["height"] - 64, "bmi": x["bmi"] - 27,
        "none": ~has,
        "priorlive": (np.clip(x["priorlive"], 1, 8) - 2) * has,
        "interval": (np.log(np.maximum(x["interval"], 1)) - np.log(36)) * has,
        **{name: x[name] for name in YES_NO[task]},
    }
    # Always zero: no living child rules out its count and interval, and the
    # certificate records one kind of diabetes or the other.
    never = {("none", "priorlive"), ("none", "interval"), ("pdiab", "gdiab")}
    products = [single[a] * single[b] for a, b in combinations(single, 2) if (a, b) not in never]
    return np.column_stack([curves(x, task), *products])


def matrix(x, task):
    """M4's inputs, as they are."""
    return np.column_stack([x[name] for name in (*NUMBERS, *YES_NO[task])])


def chunks(x, size=200_000):
    for start in range(0, len(x["age"]), size):
        yield {name: values[start:start + size] for name, values in x.items()}


def linear(design, x, beta, task):
    """Log odds from one or more coefficient columns, intercept first."""
    return np.concatenate([
        (design(part, task) @ beta[1:] + beta[0]).astype(np.float32) for part in chunks(x)])


def standardised(x, task):
    """M3's terms for the training rows, scaled to mean 0 and spread 1."""
    Z = np.concatenate([pairs(part, task).astype(np.float32) for part in chunks(x)])
    mean = Z.mean(axis=0, dtype=np.float64)
    scale = Z.std(axis=0, dtype=np.float64)
    scale[scale == 0] = 1
    Z -= mean.astype(np.float32)
    Z /= scale.astype(np.float32)
    return Z, mean, scale


def elastic_net(X, y, lam, alpha, start=None, chunk=100_000):
    """Mean log loss + lam * (alpha * |b|_1 + (1 - alpha) / 2 * |b|^2), intercept free.

    Newton steps, each handed to scikit-learn's compiled coordinate descent as a
    small least squares problem. Its logistic solver for this is far too slow here.
    """
    # ponytail: a dense Gram matrix, fine up to a few hundred terms.
    p = X.shape[1]
    beta = np.r_[logit(y.mean()), np.zeros(p)] if start is None else start.copy()
    previous, last = np.inf, beta
    for _ in range(50):
        gram, gradient, loss = np.zeros((p + 1, p + 1)), np.zeros(p + 1), 0.0
        for i in range(0, len(y), chunk):
            A = np.ones((len(y[i:i + chunk]), p + 1))
            A[:, 1:] = X[i:i + chunk]
            eta = A @ beta
            mu = expit(eta)
            loss += np.sum(np.logaddexp(0, eta) - y[i:i + chunk] * eta)
            gradient += A.T @ (y[i:i + chunk] - mu)
            A *= np.sqrt(mu * (1 - mu))[:, None]
            gram += A.T @ A
        gram, gradient = gram / len(y), gradient / len(y)
        objective = loss / len(y) + lam * (
            alpha * np.abs(beta[1:]).sum() + (1 - alpha) * (beta[1:] ** 2).sum() / 2)
        if objective > previous + 1e-10:  # overshot: go half way back
            beta = (beta + last) / 2
            continue
        # Done only when the optimality conditions hold.
        slope = lam * (1 - alpha) * beta[1:] - gradient[1:]
        miss = np.where(beta[1:] != 0, np.abs(slope + lam * alpha * np.sign(beta[1:])),
                        np.maximum(np.abs(slope) - lam * alpha, 0))
        if max(miss.max(), abs(gradient[0])) < 1e-8:
            return beta
        previous, last = objective, beta
        # This step minimises b'Hb/2 - c'b + penalty. Solve the intercept out,
        # then write the rest as least squares with R'R = H.
        c = gram @ beta + gradient
        H = gram[1:, 1:] - np.outer(gram[1:, 0], gram[0, 1:]) / gram[0, 0]
        R = np.linalg.cholesky(H + 1e-9 * np.eye(p)).T
        target = np.linalg.solve(R.T, c[1:] - gram[1:, 0] * c[0] / gram[0, 0])
        with warnings.catch_warnings():  # an inexact early step is fine: see the test above
            warnings.simplefilter("ignore", ConvergenceWarning)
            rest = enet_path(R * np.sqrt(p), target * np.sqrt(p), l1_ratio=alpha, alphas=[lam],
                             coef_init=beta[1:].copy(), tol=1e-12, max_iter=100_000)[1][:, 0]
        beta = np.r_[(c[0] - gram[0, 1:] @ rest) / gram[0, 0], rest]
    raise RuntimeError("elastic net did not converge")


def logistic(X, y):
    fit = LogisticRegression(penalty=None, solver="newton-cholesky", tol=1e-10).fit(X, y)
    return np.r_[fit.intercept_, fit.coef_[0]]


def recalibrate(eta, y):
    """Refits intercept and slope on the tuning year, which also undoes the sampling."""
    eta = np.asarray(eta, np.float64)
    a, b = logistic(eta[:, None], y)
    return [float(a), float(b)], expit(a + b * eta)


def level(eta, y):
    """The intercept at which as many deaths are expected as occurred, slope kept."""
    return float(brentq(lambda a: expit(a + eta).sum() - y.sum(), -30, 30, xtol=1e-12))


def scores(y, p, rng):
    order = np.lexsort((rng.random(len(p)), -p))  # highest risk first, ties at random
    caught = {f"caught_{round(100 * share)}":
              float(y[order[:round(share * len(y))]].sum() / y.sum()) for share in (0.1, 0.05)}
    return {"auroc": float(roc_auc_score(y, p)), "log_loss": float(log_loss(y, p)),
            "auprc": float(average_precision_score(y, p)), **caught}


def elastic_settings():
    rng = np.random.default_rng(3)
    drawn = [{"lam": float(10 ** rng.uniform(-7, -3)), "alpha": float(rng.uniform())}
             for _ in range(SETTINGS)]
    return sorted(drawn, key=lambda setting: -setting["lam"])  # warm starts run downhill


def tree_settings():
    rng = np.random.default_rng(4)
    return [{"num_leaves": int(rng.choice((4, 8, 16, 32, 64))),
             "learning_rate": float(10 ** rng.uniform(-2, -0.7)),
             "rounds": int(rng.choice((100, 200, 400, 800))),
             "min_data_in_leaf": int(10 ** rng.uniform(1.3, 3.7)),
             "bagging_fraction": float(rng.uniform(0.6, 1)),
             "feature_fraction": float(rng.uniform(0.6, 1)),
             "lambda_l2": float(10 ** rng.uniform(-2, 1.5))} for _ in range(SETTINGS)]


def trees(X, y, setting, seed):
    params = {**setting, "objective": "binary", "bagging_freq": 1, "seed": seed,
              "num_threads": THREADS, "deterministic": True, "force_row_wise": True,
              "verbosity": -1}
    return lgb.train(params, lgb.Dataset(X, y), params.pop("rounds"))


def run_task(task, data, table, seeds=SEEDS, settings=SETTINGS, years=TRAIN_YEARS,
             chosen=None, tag=""):
    """Every model on every seed.

    The first seed chooses M3's and M4's settings, unless they are given.
    """
    chosen, runs, began = dict(chosen or {}), [], time.time()
    for seed in seeds:
        x, y, _ = draw(data, years, BIRTH_SHARE, table, seed, complete=True)
        tune_x, tune_y, tune_blank = draw(data, [TUNE_YEAR], 1.0, table, seed)
        run = {"seed": seed, "train_births": int((y == 0).sum()), "train_deaths": int(y.sum()),
               "tune_births": int((tune_y == 0).sum()), "tune_deaths": int(tune_y.sum()),
               "tune_blank_births": float(tune_blank[tune_y == 0].mean()),
               "tune_blank_deaths": float(tune_blank[tune_y == 1].mean()), "scores": {}}

        def note(model):
            print(f"task {task} seed {seed} {model}: AUROC "
                  f"{run['scores'][model]['auroc']:.4f} [{time.time() - began:.0f}s]", flush=True)

        def keep(model, eta, fitted):
            recalibration, p = recalibrate(eta, tune_y)
            run[model] = {**fitted, "recalibration": recalibration}
            run["scores"][model] = scores(tune_y, p, np.random.default_rng(seed))
            whole = ~tune_blank
            run["scores"][model]["auroc_complete"] = float(roc_auc_score(tune_y[whole], p[whole]))
            note(model)

        run["M0"] = {"rate": float(tune_y.mean())}
        run["scores"]["M0"] = scores(
            tune_y, np.full(len(tune_y), tune_y.mean()), np.random.default_rng(seed))
        run["scores"]["M0"]["auroc_complete"] = 0.5

        for model, design in (("M1", count), ("M2", curves)):
            beta = logistic(design(x, task), y)
            keep(model, linear(design, tune_x, beta, task), {"beta": beta.tolist()})

        Z, mean, scale = standardised(x, task)
        tried = [chosen["M3"]] if "M3" in chosen else elastic_settings()[:settings]
        betas, start = [], None
        for setting in tried:
            start = elastic_net(Z, y, setting["lam"], setting["alpha"], start)
            # Back to the unscaled terms, so scoring needs only these numbers.
            betas.append(np.r_[start[0] - start[1:] @ (mean / scale), start[1:] / scale])
        del Z
        etas = linear(pairs, tune_x, np.column_stack(betas), task)
        losses = [log_loss(tune_y, recalibrate(etas[:, k], tune_y)[1]) if len(tried) > 1 else 0
                  for k in range(len(tried))]
        best = int(np.argmin(losses))
        chosen["M3"] = tried[best]
        keep("M3", etas[:, best], {"beta": betas[best].tolist()})
        del etas

        X, tune_X = matrix(x, task), matrix(tune_x, task)
        tried = [chosen["M4"]] if "M4" in chosen else tree_settings()[:settings]
        best = None
        for setting in tried:
            booster = trees(X, y, setting, seed)
            eta = booster.predict(tune_X, raw_score=True, num_threads=THREADS)
            loss = log_loss(tune_y, recalibrate(eta, tune_y)[1]) if len(tried) > 1 else 0
            if best is None or loss < best[0]:
                best = (loss, setting, booster, eta)
            if len(tried) > 1:
                print(f"task {task} trees {setting['num_leaves']} leaves, {setting['rounds']} "
                      f"rounds: log loss {loss:.6f} [{time.time() - began:.0f}s]", flush=True)
        chosen["M4"] = best[1]
        path = data / "models" / f"task{task}{tag}_seed{seed}_M4.txt"
        best[2].save_model(path)
        keep("M4", best[3], {"sha256": hashlib.sha256(path.read_bytes()).hexdigest()})

        runs.append(run)
        (data / "models" / f"task{task}{tag}.json").write_text(
            json.dumps({"chosen": chosen, "seeds": runs}))
    return {"chosen": chosen, "seeds": runs}


def by_year(data, table):
    """How M1's count relates to stillbirth in each year that may be read."""
    rows = []
    for year in (*TRAIN_YEARS, TUNE_YEAR):
        x, y, _ = draw(data, [year], 1.0, table, 0, complete=True)
        born = y == 0
        rows.append({
            "year": year, "per_factor": float(np.exp(logistic(count(x, "A"), y)[1])),
            **{name: float(100 * flag[born].mean()) for name, flag in (
                ("age35", x["age"] >= 35), ("bmi25", x["bmi"] >= 25), ("smoked", x["smoked"] > 0),
                ("phype", x["phype"] > 0), ("artec", x["artec"] > 0))},
        })
    return rows


def table_text(header, rows):
    lines = ["| " + " | ".join(header) + " |", "|---" * len(header) + "|"]
    lines += ["| " + " | ".join(str(cell) for cell in row) + " |" for row in rows]
    return "\n".join(lines) + "\n"


def spread(values, digits):
    """The first seed's value, then the range over all seeds."""
    return (f"{values[0]:.{digits}f} ({min(values):.{digits}f} to "
            f"{max(values):.{digits}f})")


def report(frozen):
    first = frozen["tasks"]["A"]["seeds"][0]
    births = [run["train_births"] for run in frozen["tasks"]["A"]["seeds"]]
    parts = [
        "# Tuning report: baselines on 2023\n",
        "Written by `research/train_baselines.py`. **These are not results.** Settings were "
        "chosen and risks recalibrated on 2023, so the figures may lean optimistic. 2024 has "
        "not been opened.\n",
        f"Trained on 2018 to 2022 records with no blank: {first['train_deaths']:,} fetal deaths "
        f"and 5% of live births ({min(births):,} to {max(births):,}). Scored on all of 2023: "
        f"{first['tune_births']:,} live births and {first['tune_deaths']:,} fetal deaths "
        f"({100 * first['M0']['rate']:.2f}%). A blank was filled in "
        f"{100 * first['tune_blank_deaths']:.1f}% of those deaths and "
        f"{100 * first['tune_blank_births']:.1f}% of those births; \"AUROC, no blanks\" leaves "
        "such records out. Each cell is the first seed, then the range over five.\n",
    ]
    for task, title in (("A", "first visit"), ("B", "whole pregnancy, with undated diagnoses")):
        runs = frozen["tasks"][task]["seeds"]

        def cell(model, key, digits, factor=1):
            return spread([factor * run["scores"][model][key] for run in runs], digits)

        def slope(model):
            if model == "M0":
                return "-"
            return spread([run[model]["recalibration"][1] for run in runs], 2)

        parts += [
            f"## Task {task}: {title}\n",
            table_text(
                ["Model", "AUROC", "AUROC, no blanks", "Precision-recall area", "Deaths in top 10% (%)",
                 "Deaths in top 5% (%)", "Log loss", "Slope before refit"],
                [[f"{model} {name}", cell(model, "auroc", 3), cell(model, "auroc_complete", 3),
                  cell(model, "auprc", 4),
                  cell(model, "caught_10", 1, 100), cell(model, "caught_5", 1, 100),
                  cell(model, "log_loss", 5), slope(model)] for model, name in MODELS.items()]),
        ]

    def gain(task, better, worse):
        return spread([run["scores"][better]["auroc"] - run["scores"][worse]["auroc"]
                       for run in frozen["tasks"][task]["seeds"]], 4)

    parts += [
        "## Stated in advance, so far\n",
        "2024 decides these; 2023 only shows where they stand.\n",
        table_text(["Expectation", "Task A", "Task B"],
                   [["M2 beats M1 by at least 0.02 in AUROC", gain("A", "M2", "M1"),
                     gain("B", "M2", "M1")],
                    ["M4 beats M2 by less than 0.01", gain("A", "M4", "M2"),
                     gain("B", "M4", "M2")]]),
        "## M2's odds ratios for the yes or no inputs\n",
        "First seed. A check that directions make sense, not evidence of cause.\n",
    ]
    ratios = {}
    for task in YES_NO:
        beta = frozen["tasks"][task]["seeds"][0]["M2"]["beta"]
        ratios[task] = dict(zip(YES_NO[task], np.exp(beta[-len(YES_NO[task]):])))
    parts += [
        table_text(["Input", "Task A", "Task B"],
                   [[name, f"{ratios['A'][name]:.2f}" if name in ratios["A"] else "-",
                     f"{ratios['B'][name]:.2f}"] for name in YES_NO["B"]]),
        "## The count of risk factors, year by year\n",
        "In records with no blank: the odds ratio for each further factor on task A, and how "
        "common some factors were among live births. A slope before refit under 1 means a model fitted on earlier years "
        "had to be shrunk for 2023.\n",
        table_text(["Year", "Odds ratio per factor", "Age 35+ (%)", "BMI 25+ (%)", "Smoked (%)",
                    "Long-term high blood pressure (%)", "IVF or similar (%)"],
                   [[row["year"], f"{row['per_factor']:.2f}",
                     *(f"{row[name]:.1f}" for name in
                       ("age35", "bmi25", "smoked", "phype", "artec"))]
                    for row in frozen["by_year"]]),
        "## Chosen settings\n",
        table_text(["Model", "Task A", "Task B"],
                   [[model, *(", ".join(f"{key} {value:.3g}" for key, value in
                                        frozen["tasks"][task]["chosen"][model].items())
                              for task in YES_NO)] for model in ("M3", "M4")]),
    ]
    return "\n".join(parts)


def fingerprint(path):
    """SHA-256 as committed: the same whatever line endings the checkout uses."""
    return hashlib.sha256(path.read_bytes().replace(b"\r\n", b"\n")).hexdigest()


def main(data, check=False):
    root = Path(__file__).parent.parent
    main_file = root / "research" / "frozen_models.json"
    (data / "models").mkdir(exist_ok=True)
    # The check fills blanks from the same table, so both score identical records.
    table = fill_table(data)
    print("counted the values that fill blanks", flush=True)
    options = {task: {} for task in YES_NO}
    if check:  # nothing is searched: the main models' settings, from the frozen file
        before = json.loads(main_file.read_bytes())
        options = {task: {"years": CHECK_YEARS, "tag": CHECK,
                          "chosen": before["tasks"][task]["chosen"]} for task in YES_NO}
    with ProcessPoolExecutor(2) as pool:
        jobs = {task: pool.submit(run_task, task, data, table, **options[task]) for task in YES_NO}
        tasks = {task: job.result() for task, job in jobs.items()}
    frozen = {
        "train_years": list(CHECK_YEARS if check else TRAIN_YEARS), "tune_year": TUNE_YEAR,
        "birth_share": BIRTH_SHARE, "knots": KNOTS,
        "versions": {m.__name__: m.__version__ for m in (np, scipy, sklearn, lgb)},
        "tasks": tasks,
    }
    if check:
        frozen["main_sha256"] = fingerprint(main_file)
        (root / "research" / f"frozen{CHECK}.json").write_text(
            json.dumps(frozen, indent=1), encoding="utf-8")
        return
    frozen["by_year"] = by_year(data, table)
    main_file.write_text(
        json.dumps(frozen, indent=1), encoding="utf-8")
    (root / "docs" / "tuning-report.md").write_text(report(frozen), encoding="utf-8")


def app_model(data):
    """The app's copy of M2 on task A, first seed: the same coefficients and slope,
    with the level set on tuning-year records that have no blank."""
    root = Path(__file__).parent.parent
    main_file = root / "research" / "frozen_models.json"
    run = json.loads(main_file.read_bytes())["tasks"]["A"]["seeds"][0]
    x, y, _ = draw(data, [TUNE_YEAR], 1.0, fill_table(data), run["seed"], complete=True)
    beta, slope = run["M2"]["beta"], run["M2"]["recalibration"][1]
    eta = slope * linear(curves, x, np.array(beta), "A").astype(np.float64)
    model = {
        "model": "M2", "task": "A", "seed": run["seed"],
        "level_set_on": f"{TUNE_YEAR} records with no blank",
        "births": int((y == 0).sum()), "deaths": int(y.sum()),
        "knots": KNOTS, "yes_no": YES_NO["A"], "beta": beta,
        "recalibration": [level(eta, y), slope],  # risk = expit(a + b * log odds from beta)
        "main_sha256": fingerprint(main_file),
    }
    (root / "research" / "app_model.json").write_text(
        json.dumps(model, indent=1), encoding="utf-8")
    before = run["M2"]["recalibration"][0]
    print(f"{model['deaths']:,} stillbirths among {model['births'] + model['deaths']:,} records; "
          f"intercept {before:.4f} -> {model['recalibration'][0]:.4f}, odds times "
          f"{np.exp(model['recalibration'][0] - before):.3f}")


if __name__ == "__main__":
    options = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    options.add_argument("--data", type=Path, default=Path.home() / "stillbirth-data")
    options.add_argument("--without-2020-2021", action="store_true")
    options.add_argument("--app", action="store_true")
    args = options.parse_args()
    if args.app:
        app_model(args.data)
    else:
        main(args.data, args.without_2020_2021)
