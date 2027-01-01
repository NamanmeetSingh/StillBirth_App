"""Self-check for the training code: python research/test_train_baselines.py"""
import sys
import tempfile
from pathlib import Path

import numpy as np
from scipy.special import expit
from sklearn.linear_model import LogisticRegression

sys.path.insert(0, str(Path(__file__).parent))
import train_baselines as t  # noqa: E402

# 2024 cannot be read.
try:
    t.load(Path("nowhere"), "fetal", 2024)
    raise AssertionError("2024 was opened")
except ValueError:
    pass

# Three records: no living child but an interval; an impossible interval; unknowns.
columns = {name: np.zeros(3, np.int16) for name in t.FIELDS}
columns.update(
    mager=np.array([36, 20, 28]), height=np.array([64, -1, 60]), bmi10=np.array([251, 249, -1]),
    priorlive=np.array([0, 2, -1]), interval=np.array([24, 2, 888]),
    cig0=np.array([0, 5, -1]), cig1=np.array([0, 3, 0]), cig2=np.array([0, -1, -1]))
x = t.prepare(columns)
assert np.isnan(x["interval"][[1, 2]]).all() and x["interval"][0] == 24
assert x["smoked_preg"][:2].tolist() == [0, 1] and np.isnan(x["smoked_preg"][2])
assert np.isnan(x["smoked"][2]) and round(float(x["bmi"][0]), 1) == 25.1

sevens = {name: (np.array([7.0]), np.array([1.0])) for name in x}
t.fill(x, sevens, np.random.default_rng(0))
assert not any(np.isnan(values).any() for values in x.values())
assert x["interval"].tolist() == [0, 7, 7]  # "none" without a living child
assert x["height"].tolist() == [64, 7, 60]

# Training leaves out records with a blank; scoring keeps and fills them.
with tempfile.TemporaryDirectory() as folder:
    (Path(folder) / "built").mkdir()
    for kind in ("birth", "fetal"):
        np.savez(Path(folder) / "built" / f"{kind}2018.npz", **columns)
    _, outcome, gaps = t.draw(Path(folder), [2018], 1.0, sevens, 0, complete=True)
    assert outcome.tolist() == [0, 1] and not gaps.any()  # only the first record is whole
    everyone, outcome, gaps = t.draw(Path(folder), [2018], 1.0, sevens, 0)
    assert len(outcome) == 6 and gaps.tolist() == [False, True, True] * 2
    assert not any(np.isnan(values).any() for values in everyone.values())

# M1: age 35+, BMI 25+, no previous birth; then smoking.
x["artec"][:] = x["pdiab"][:] = x["phype"][:] = x["gdiab"][:] = x["ghype"][:] = 0
assert t.count(x, "A").ravel().tolist() == [3, 1, 1]
assert t.count(x, "B").ravel().tolist() == [3, 1, 1]

# The spline is straight beyond its outer knots and curved between them.
def bend(values):
    return np.abs(np.diff(np.column_stack(t.rcs(values, (1, 2, 3, 5))), 2, axis=0)).max()


assert bend(np.linspace(6, 9, 20)) < 1e-9 and bend(np.linspace(-3, 0, 20)) < 1e-9
assert bend(np.linspace(1, 5, 20)) > 1e-3

# Every model's terms build for both tasks.
for task in t.YES_NO:
    assert t.curves(x, task).shape[0] == 3 and t.matrix(x, task).shape[1] == 5 + len(t.YES_NO[task])
    assert t.pairs(x, task).shape[1] > t.curves(x, task).shape[1]

# The elastic net agrees with scikit-learn's on a small, correlated problem.
rng = np.random.default_rng(1)
X = rng.normal(size=(4000, 6))
X[:, 1] = 0.9 * X[:, 0] + 0.4 * X[:, 1]
y = (rng.random(4000) < expit(X @ [1, -0.5, 0.3, 0, 0, 0] - 2)).astype(int)
ours = t.elastic_net(X, y, lam=0.01, alpha=0.5, chunk=999)
theirs = LogisticRegression(penalty="elasticnet", solver="saga", l1_ratio=0.5,
                            C=1 / (0.01 * len(y)), tol=1e-10, max_iter=100_000).fit(X, y)
assert np.abs(ours - np.r_[theirs.intercept_, theirs.coef_[0]]).max() < 1e-4, ours
assert (ours[1:] == 0).any()  # the lasso part removes something

# Recalibration finds a known intercept and slope.
eta = rng.normal(size=200_000)
(a, b), p = t.recalibrate(eta, (rng.random(200_000) < expit(-1 + 0.5 * eta)).astype(int))
assert abs(a + 1) < 0.03 and abs(b - 0.5) < 0.03, (a, b)

# The app's level: as many deaths expected as occurred.
eta = rng.normal(-6, 0.5, 100_000)
y = rng.random(100_000) < 0.004
assert abs(expit(t.level(eta, y) + eta).sum() - y.sum()) < 1e-6

print("ok")
