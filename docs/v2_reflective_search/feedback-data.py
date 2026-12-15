"""New finite feedback and independent checks on the integer functions of two panels."""
from argparse import ArgumentParser
from hashlib import sha256
from pathlib import Path
import json
import runpy

HERE = Path(__file__).resolve().parent
o = runpy.run_path(str(HERE / "orders-data.py"))
gen, seq, show = (o[k] for k in ("gen", "seq", "show"))
parse = runpy.run_path(str(HERE / "partition.py"))["properties"]


def draw(term, names, tag, n, wide, prior):
    result = []
    for row in gen["rows"](term, names, "761437/" + tag, 4*n, wide):
        x = show(row[0])
        if x not in prior:
            result.append(row)
            prior.add(x)
            if len(result) == n:
                return result
    raise ValueError(tag)


def panel(stem, label):
    metadata = json.loads(stem.with_suffix(".json").read_text())
    forms = stem.with_suffix(".sexp").read_text().splitlines()
    for idx, (raw, meta) in enumerate(zip(forms, metadata, strict=True)):
        if meta["group"] != "integer":
            continue
        prefix, previous = raw.split(" :checks ")
        form = parse(prefix + ")")
        assert idx == form[":name"] == meta["id"] and len(form[":rows"]) == 16
        used = {show(args) for args, _ in form[":rows"]}
        term = gen["parse_expression"](meta["recipe"])
        names = sorted(set(seq.term_leaves(term)))
        tag = f"{label}/{idx}/"
        oracle = draw(term, names, tag + "oracle", 32, False, used)
        ordinary = draw(term, names, tag + "score", 48, False, used)
        longer = draw(term, names, tag + "long", 48, True, used)
        # Only here inspect any inputs from the earlier diagnostic checks.
        old = {show(args) for args, _ in parse(raw)[":checks"]}
        overlap = sum(show(x) in old for x, _ in oracle)
        yield dict(meta, group=label, prior=idx, overlap=overlap), (
            prefix[prefix.index(" :params "):] + " :oracle " + show(oracle)
            + " :checks " + show(ordinary + longer) + " :previous " + previous)


def main(a):
    metadata, data = [], []
    for label in ("earlier", "fresh"):
        for meta, body in panel(getattr(a, label), label):
            meta["id"] = len(data)
            metadata.append(meta)
            data.append(f'(:name {meta["id"]}' + body)
    assert len(data) == 288
    print("Oracle inputs shared with the old score sample:", sum(m["overlap"] for m in metadata))
    for ext, content in ((".json", json.dumps(metadata, indent=1)), (".sexp", "\n".join(data))):
        path = a.out.with_suffix(ext)
        path.write_text(content + "\n")
        print(sha256(path.read_bytes()).hexdigest(), ext)


if __name__ == "__main__":
    cli = ArgumentParser(description=__doc__)
    for key in ("earlier", "fresh", "out"):
        cli.add_argument(key, type=Path)
    main(cli.parse_args())
