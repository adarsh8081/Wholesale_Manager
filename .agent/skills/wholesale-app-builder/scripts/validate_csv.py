#!/usr/bin/env python3
"""Validate seed/import CSVs. Usage: python validate_csv.py products|customers file.csv"""
import csv, sys, re
kind, path = sys.argv[1], sys.argv[2]
req = {"products": ["name","unit","purchase_price","selling_price"], "customers": ["name","phone"]}[kind]
errs = 0
with open(path, newline="", encoding="utf-8") as f:
    r = csv.DictReader(f)
    for c in req:
        if c not in (r.fieldnames or []): print(f"missing column: {c}"); sys.exit(1)
    for i, row in enumerate(r, start=2):
        for c in req:
            if not row[c].strip(): print(f"line {i}: empty {c}"); errs += 1
        if kind == "customers" and not re.fullmatch(r"\d{10}", row["phone"].strip()):
            print(f"line {i}: phone should be 10 digits: {row['phone']}"); errs += 1
        if kind == "products":
            try:
                if float(row["selling_price"]) < float(row["purchase_price"]): print(f"line {i}: selling < purchase (check)")
            except ValueError: print(f"line {i}: bad price"); errs += 1
print("OK" if not errs else f"{errs} error(s)"); sys.exit(1 if errs else 0)
