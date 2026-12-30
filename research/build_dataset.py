"""Build the benchmark data from the CDC birth and fetal death files.

    python research/build_dataset.py --download    # about 1.6 GB from CDC
    python research/build_dataset.py               # parse and filter

The rules are in docs/benchmark-protocol.md. Records are written outside the
repository (by default ~/stillbirth-data) and must never be committed.
The files are for statistical use only: never try to identify anyone.
"""
import argparse
import json
import shutil
import subprocess
import urllib.request
import zipfile
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np

YEARS = range(2018, 2025)
BASE = "https://ftp.cdc.gov/pub/Health_Statistics/nchs/Datasets/DVS/"

# Record counts stated in each year's user guide.
OFFICIAL = {
    "birth": [3801534, 3757582, 3619826, 3669928, 3676029, 3605081, 3638436],
    "fetal": [47676, 46007, 41816, 42428, 40113, 39574, 35648],
}

# Column positions from the user guides, 1-based and inclusive.
BIRTH = {
    "mager": (75, 76), "restatus": (104, 104), "mrace6": (107, 107), "hisp": (112, 112),
    "priorlive": (171, 172), "priordead": (173, 174), "interval": (198, 200),
    "cig0": (253, 254), "cig1": (255, 256), "cig2": (257, 258),
    "height": (280, 281), "bmi10": (283, 286),
    "pdiab": (313, 313), "gdiab": (314, 314), "phype": (315, 315), "ghype": (316, 316),
    "artec": (327, 327), "cesar": (331, 331), "dmeth": (408, 408),
    "plurality": (454, 454), "gest": (499, 500), "weight_g": (504, 507),
}
FETAL = {
    "tabflg": (10, 10), "mager": (86, 87), "restatus": (131, 131), "mrace6": (134, 134),
    "hisp": (143, 143), "priorlive": (181, 182), "priordead": (183, 184),
    "interval": (197, 199), "cig0": (230, 231), "cig1": (232, 233), "cig2": (234, 235),
    "height": (243, 244), "bmi10": (245, 248),
    "pdiab": (257, 257), "gdiab": (258, 258), "phype": (259, 259), "ghype": (260, 260),
    "artec": (264, 264), "cesar": (265, 265), "dmeth": (280, 280),
    "plurality": (301, 301), "gest": (340, 341), "weight_g": (349, 352),
    "deadtime": (357, 357),
}

# Allowed values and the code meaning "unknown". BMI is kept times ten.
NUMBERS = {
    "tabflg": (1, 2, None), "restatus": (1, 4, None), "mager": (10, 64, None),
    "mrace6": (1, 6, None), "hisp": (0, 8, 9), "priorlive": (0, 30, 99),
    "priordead": (0, 30, 99), "interval": (0, 300, 999), "cig0": (0, 98, 99),
    "cig1": (0, 98, 99), "cig2": (0, 98, 99), "height": (30, 78, 99),
    "bmi10": (130, 699, 999), "dmeth": (1, 2, 9), "plurality": (1, 5, 9),
    "gest": (2, 47, 99), "weight_g": (1, 8165, 9999),
}
LETTERS = {
    **{name: {"N": 0, "Y": 1, "U": -1} for name in
       ("pdiab", "gdiab", "phype", "ghype", "cesar")},
    "artec": {"N": 0, "Y": 1, "U": -1, "X": 0},  # X: no infertility treatment
    "deadtime": {"N": 1, "L": 2, "A": 3, "U": -1},  # N: dead before labour
}


def layout(kind, year):
    if kind == "birth":
        return BIRTH
    # In 2018 the fetal death file holds Hispanic origin one column earlier.
    return {**FETAL, "hisp": (142, 142)} if year == 2018 else FETAL


def decode(name, chars):
    """Turns an (records, width) block of characters into values.

    Returns the values (-1 for unknown or blank), which were blank, and which
    broke the allowed codes.
    """
    blank = (chars == ord(" ")).all(axis=1)
    if name in LETTERS:
        values = np.full(len(chars), -1, np.int16)
        bad = ~blank
        for letter, value in LETTERS[name].items():
            hit = chars[:, 0] == ord(letter)
            values[hit] = value
            bad &= ~hit
        return values, blank, bad
    low, high, unknown = NUMBERS[name]
    number = np.zeros(len(chars), np.int32)
    bad = np.zeros(len(chars), bool)
    for column in chars.T:
        digit = (column >= ord("0")) & (column <= ord("9"))
        number = np.where(digit, number * 10 + column - ord("0"), number)
        bad |= ~(digit | (column == ord(" ")) | (column == ord(".")))
    allowed = (number >= low) & (number <= high)
    if name == "interval":
        allowed |= number == 888  # no earlier live birth
    is_unknown = number == unknown if unknown is not None else np.zeros(len(chars), bool)
    bad |= ~blank & ~is_unknown & ~allowed
    values = np.where(blank | is_unknown | bad, -1, number).astype(np.int16)
    if name == "hisp":
        values = np.where(values < 0, -1, values > 0).astype(np.int16)
    return values, blank, bad


def parse(stream, fields, chunk_records=20000):
    """Reads fixed-width records and applies the protocol's rules in order."""
    first = stream.readline()
    length = len(first)
    counts = dict.fromkeys(
        ("read", "foreign", "plurality_unknown", "plurality_unknown_28plus", "multiple", "gestation_unknown",
         "under_28", "included", "guide_records"), 0)
    invalid = dict.fromkeys(fields, 0)
    # For comparison with the guides' "not stated" tables: [unknown, not blank].
    guide = {name: [0, 0] for name in ("height", "cig0")}
    kept = {name: [] for name in fields if name not in ("tabflg", "restatus", "plurality")}
    buffer = first
    while True:
        while len(buffer) < length * chunk_records:
            more = stream.read(length * chunk_records - len(buffer))
            if not more:
                break
            buffer += more
        if not buffer:
            break
        records = len(buffer) // length
        if records == 0:
            raise ValueError(f"{len(buffer)} stray bytes at the end of the file")
        data = np.frombuffer(buffer, np.uint8, records * length).reshape(records, length)
        if not (data[:, -1] == ord("\n")).all():
            raise ValueError("records are not all the same length")
        values, blanks = {}, {}
        for name, (start, end) in fields.items():
            values[name], blanks[name], bad = decode(name, data[:, start - 1:end])
            invalid[name] += int(bad.sum())

        resident = values["restatus"] != 4
        single = resident & (values["plurality"] == 1)
        known = single & (values["gest"] >= 0)
        included = known & (values["gest"] >= 28)
        counts["read"] += records
        counts["foreign"] += int((~resident).sum())
        counts["plurality_unknown"] += int((resident & (values["plurality"] < 0)).sum())
        counts["plurality_unknown_28plus"] += int(
            (resident & (values["plurality"] < 0) & (values["gest"] >= 28)).sum())
        counts["multiple"] += int((resident & (values["plurality"] > 1)).sum())
        counts["gestation_unknown"] += int((single & ~known).sum())
        counts["under_28"] += int((known & ~included).sum())
        counts["included"] += int(included.sum())

        # The fetal death tables cover deaths at 20 weeks or more only.
        in_guide = resident & (values["tabflg"] == 2) if "tabflg" in fields else resident
        counts["guide_records"] += int(in_guide.sum())
        for name, total in guide.items():
            reported = in_guide & ~blanks[name]
            total[0] += int((reported & (values[name] < 0)).sum())
            total[1] += int(reported.sum())

        for name in kept:
            kept[name].append(values[name][included])
        buffer = buffer[records * length:]
    columns = {name: np.concatenate(parts) for name, parts in kept.items()}
    return columns, {**counts, "invalid": invalid, "guide": guide}


def open_records(path):
    """Opens the one text file inside a CDC zip as a stream."""
    archive = zipfile.ZipFile(path)
    member = archive.infolist()[0]
    if member.compress_type == zipfile.ZIP_DEFLATED:
        return archive.open(member), None
    # Some years use Deflate64, which Python cannot read. Info-ZIP's unzip can,
    # and on Windows it comes with Git.
    unzip = shutil.which("unzip") or r"C:\Program Files\Git\usr\bin\unzip.exe"
    process = subprocess.Popen([unzip, "-p", str(path)], stdout=subprocess.PIPE)
    return process.stdout, process


def build(job):
    data, kind, year = job
    stream, process = open_records(data / "raw" / f"{kind}{year}.zip")
    columns, counts = parse(stream, layout(kind, year))
    if process and process.wait() != 0:
        raise RuntimeError(f"unzip failed on {kind}{year}")
    counts["official"] = OFFICIAL[kind][year - YEARS[0]]
    np.savez_compressed(data / "built" / f"{kind}{year}.npz", **columns)
    (data / "built" / f"{kind}{year}.json").write_text(json.dumps(counts, indent=1))
    return f"{kind} {year}: {counts['read']:,} read (guide {counts['official']:,}), " \
           f"{counts['included']:,} included, " \
           f"{sum(counts['invalid'].values())} invalid values"


def download(data):
    for year in YEARS:
        births = f"nat{year}us.zip" if year in (2021, 2022) else f"Nat{year}us.zip"
        for name, url in (("birth", f"natality/{births}"),
                          ("fetal", f"fetaldeathus/Fetal{year}US_COD.zip")):
            target = data / "raw" / f"{name}{year}.zip"
            if not target.exists():
                print("downloading", target.name, flush=True)
                partial = target.with_suffix(".part")
                urllib.request.urlretrieve(BASE + url, partial)
                partial.rename(target)


if __name__ == "__main__":
    options = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    options.add_argument("--data", type=Path, default=Path.home() / "stillbirth-data")
    options.add_argument("--download", action="store_true")
    options.add_argument("--jobs", type=int, default=4)
    args = options.parse_args()
    (args.data / "raw").mkdir(parents=True, exist_ok=True)
    (args.data / "built").mkdir(exist_ok=True)
    if args.download:
        download(args.data)
    else:
        jobs = [(args.data, kind, year) for kind in ("fetal", "birth") for year in YEARS]
        with ProcessPoolExecutor(args.jobs) as pool:
            for line in pool.map(build, jobs):
                print(line, flush=True)
