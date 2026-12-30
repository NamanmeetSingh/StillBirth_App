"""Checks the parser on made-up records: python research/test_build_dataset.py"""
import io

import build_dataset as build


def record(fields, **values):
    line = [" "] * 1400
    for name, text in values.items():
        start, end = fields[name]
        assert len(text) == end - start + 1, name
        line[start - 1:end] = text
    return ("".join(line) + "\r\n").encode()


ok = dict(restatus="1", plurality="1", gest="39", height="64", cig0="00", bmi10="23.4",
          priorlive="01", interval="024", pdiab="N", cesar="Y", hisp="0")
rows = [
    ok,
    {**ok, "height": "99", "cig0": "  ", "pdiab": "U", "hisp": "3", "interval": "888"},
    {**ok, "restatus": "4"},
    {**ok, "plurality": "2"},
    {**ok, "plurality": "9"},
    {**ok, "gest": "99"},
    {**ok, "gest": "27"},
    {**ok, "gest": "28", "height": "12"},  # not a height the guide allows
]
stream = io.BytesIO(b"".join(record(build.BIRTH, **row) for row in rows))
columns, counts = build.parse(stream, build.BIRTH, chunk_records=3)

assert [counts[key] for key in
        ("read", "foreign", "plurality_unknown", "multiple", "gestation_unknown",
         "under_28", "included")] == [8, 1, 1, 1, 1, 1, 3], counts
assert columns["height"].tolist() == [64, -1, -1]
assert columns["bmi10"].tolist() == [234, 234, 234]
assert columns["pdiab"].tolist() == [0, -1, 0]
assert columns["cesar"].tolist() == [1, 1, 1]
assert columns["hisp"].tolist() == [0, 1, 0]
assert columns["interval"].tolist() == [24, 888, 24]
assert columns["cig0"].tolist() == [0, -1, 0]
assert counts["invalid"]["height"] == 1 and sum(counts["invalid"].values()) == 1
# Unknown and reported heights among residents: the 99 and the invalid 12.
assert counts["guide"]["height"] == [2, 7], counts["guide"]
assert counts["guide"]["cig0"] == [0, 6], counts["guide"]

fetal = build.layout("fetal", 2024)
dead = record(fetal, tabflg="2", restatus="1", plurality="1", gest="30", deadtime="N",
              artec="X")
columns, counts = build.parse(io.BytesIO(dead), fetal)
assert counts["included"] == 1 and columns["deadtime"].tolist() == [1]
assert columns["artec"].tolist() == [0] and not any(counts["invalid"].values())
assert build.layout("fetal", 2018)["hisp"] == (142, 142)
print("ok")
