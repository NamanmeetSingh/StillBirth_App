"""Self-check for the scoring code: python research/test_score.py"""
import sys
from pathlib import Path

import numpy as np
from scipy.special import expit, logit
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import average_precision_score, roc_auc_score

sys.path.insert(0, str(Path(__file__).parent))
import score as s  # noqa: E402


def direct(risk, dead):
    """The same scores worked out record by record."""
    y = dead.astype(float)
    logodds = logit(risk)
    fit = LogisticRegression(penalty=None, solver="newton-cholesky", tol=1e-12)
    slope = fit.fit(logodds[:, None], dead).coef_[0, 0]
    rate = y.mean()
    out = {"auroc": roc_auc_score(dead, risk), "auprc": average_precision_score(dead, risk),
           "slope": slope, "oe": y.sum() / risk.sum(),
           "brier": 1 - np.mean((risk - y) ** 2) / (rate * (1 - rate))}
    wanted = 0.1 * len(y)
    cut = np.sort(risk)[::-1][int(np.ceil(wanted)) - 1]
    above, tied = risk > cut, risk == cut
    found = y[above].sum() + y[tied].sum() * (wanted - above.sum()) / tied.sum()
    out["caught_10"], out["right_10"] = found / y.sum(), found / wanted
    flag = risk >= 0.003
    out["nb_0.003"] = (y[flag].sum() - (1 - y[flag]).sum() * 0.003 / 0.997) / len(y)
    return out


def engine(risk, dead, weight=None):
    codes = {name: np.zeros(len(dead), np.int32) for name in s.GROUPS}
    codes["Age"] = (np.arange(len(dead)) % 3).astype(np.int32)
    models = {("A", m): s.binned(risk, dead) for m in ("M1", "M2", "M3", "M4")}
    weight = np.ones(len(dead)) if weight is None else weight
    return s.tally(models, codes, weight, (("A", "M2"),)), codes


rng = np.random.default_rng(0)
risk = expit(rng.normal(-5.5, 0.8, 40_000))
dead = rng.random(len(risk)) < expit(0.3 + 1.1 * logit(risk))  # a little off on purpose

# Scores from the cells match scores from the records, with and without ties.
for name, given in (("smooth", risk), ("tied", np.round(risk, 3) + 0.0005)):
    ours, codes = engine(given, dead)
    for key, expected in direct(given, dead).items():
        allowed = 1e-4 if key == "slope" else 1e-6
        assert abs(ours[("A", "M2", key)] - expected) < allowed, (name, key, ours[("A", "M2", key)], expected)
    for group in range(3):  # and within subgroups
        keep = codes["Age"] == group
        assert abs(ours[("A", "M2", "Age", group, "auroc")] - roc_auc_score(dead[keep], given[keep])) < 1e-9
        assert abs(ours[("A", "M2", "Age", group, "oe")] - dead[keep].sum() / given[keep].sum()) < 1e-6

# Counting a record k times is the same as repeating it k times: the bootstrap.
times = np.bincount(rng.integers(0, len(dead), len(dead)), minlength=len(dead))
weighted, _ = engine(risk, dead, times.astype(float))
repeated, _ = engine(np.repeat(risk, times), np.repeat(dead, times))
for key in ("auroc", "auprc", "oe", "brier", "caught_10", "right_5", "nb_0.005"):
    assert abs(weighted[("A", "M2", key)] - repeated[("A", "M2", key)]) < 1e-6, key
assert abs(weighted[("A", "M2", "slope")] - repeated[("A", "M2", "slope")]) < 1e-4

# One risk for everyone: no ranking, no slope, and the tied places are shared out.
flat, _ = engine(np.full(len(dead), dead.mean()), dead)
assert flat[("A", "M2", "auroc")] == 0.5 and np.isnan(flat[("A", "M2", "slope")])
assert abs(flat[("A", "M2", "caught_10")] - 0.1) < 1e-9 and abs(flat[("A", "M2", "oe")] - 1) < 1e-6

# The model trained on fewer years is compared with its main model on the same records.
both = {("A", "M2"): s.binned(risk, dead), ("A", "M2 check"): s.binned(risk[::-1].copy(), dead)}
both.update({("A", m): both[("A", "M2")] for m in ("M1", "M3", "M4")})
out = s.tally(both, {"Age": np.zeros(len(dead), np.int32)}, np.ones(len(dead)))
assert out[("A", "M2 check-M2")] == out[("A", "M2 check", "auroc")] - out[("A", "M2", "auroc")] < 0
assert ("A", "M4 check-M4") not in out

# Groups follow what was recorded; blanks are their own group.
x = {"age": np.array([19.0, 35.0]), "bmi": np.array([np.nan, 30.0]),
     "priorlive": np.array([0.0, 2.0])}
codes = s.grouping(x, {"hisp": np.array([1, 0]), "mrace6": np.array([1, 2])},
                   np.array([True, False]), np.array([1, 3]))
assert [codes[name].tolist() for name in s.GROUPS] == [
    [0, 2], [4, 3], [0, 1], [0, 2], [1, 0], [0, 1]]

# The test year stays shut unless asked for outright.
for year, opened, allowed in ((2023, False, True), (2024, False, False), (2024, True, True),
                              (2022, True, False)):
    try:
        s.check_year(year, opened)
        assert allowed, (year, opened)
    except SystemExit:
        assert not allowed, (year, opened)

print("ok")
