"""Rebuild the expression exclusions and population of the last X5 comparison."""
from argparse import ArgumentParser
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory

HERE = Path(__file__).resolve().parent


def generate(kernel, original, destination, *, admission=None):
    # All seeds and exclusion choices predate the final draw. Preserve
    # the earlier validation-only exclusions on the earlier repetitions.
    generator = kernel / "gates/make-x5-tasks.py"
    def draw(seed, path, stream=0, excluded=(), every=False):
        args = [sys.executable, "-I", HERE/"make-functions.py", path, generator,
                "--seed", str(seed), "--stream", str(stream)]
        for seed0, directory in excluded:
            args.extend(["--exclude", str(seed0), directory])
        if every:
            args.append("--exclude-every-split")
        return subprocess.check_output(args)
    with TemporaryDirectory() as work:
        def tmp(n):
            return Path(work)/str(n)
        start = [(20270201,original)]
        for s in (20270301,20270412,20270419):
            draw(s,tmp(s))
            start.append((s,tmp(s)))
        expanded = 20270428
        draw(expanded, tmp(expanded), 2000, start)
        assert (HERE/"results/admission-population/population.txt").read_bytes() == (
            tmp(expanded)/"SHA256SUMS").read_bytes()
        if admission is not None:
            # Only the accepted index is needed for subsequent exclusions.
            admission.mkdir()
            (admission/"index.json").write_bytes((tmp(expanded)/"index.json").read_bytes())
        prior = list(start)
        for s in (20270513,20270526,20270616):
            draw(s, tmp(s), excluded=prior)
            prior.append((s,tmp(s)))
        prior.insert(len(start), (expanded,tmp(expanded)))
        text = draw(20270711, destination, 2000, prior, every=True)
    record = HERE/"results/consequence-population"
    assert text == (record/"draw.txt").read_bytes()
    assert (record/"population.txt").read_bytes() == (destination/"SHA256SUMS").read_bytes()
    print(text.decode().strip())


if __name__ == "__main__":
    cli = ArgumentParser(description=__doc__)
    cli.add_argument("kernel", type=Path, help="v2 in a contextPilot restore")
    cli.add_argument("original", type=Path, help="earlier 20270201 population")
    cli.add_argument("destination", type=Path)
    opts = cli.parse_args()
    generate(opts.kernel,opts.original,opts.destination)

