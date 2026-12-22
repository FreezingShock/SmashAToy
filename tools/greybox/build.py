#!/usr/bin/env python3
"""Inline src/shared/MapLayout.json into greybox.html. Usage: build.py OUT.html"""
import json, pathlib, sys

here = pathlib.Path(__file__).resolve().parent
layout = json.loads((here / "../../src/shared/MapLayout.json").read_text())
page = (here / "greybox.html").read_text()
assert page.count("/*LAYOUT*/null") == 1
out = pathlib.Path(sys.argv[1])
out.write_text(page.replace("/*LAYOUT*/null", json.dumps(layout, separators=(",", ":"))))
print("wrote", out)
