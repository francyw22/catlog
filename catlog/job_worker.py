"""Synchronous-router bridge to the same async runner used by bot.main."""

import argparse
import asyncio
import json
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
 
 
_deps = Path(__file__).resolve().parents[1] / '.python-deps'
if _deps.is_dir():
    sys.path.insert(0, str(_deps))
from bot.runner import run_job


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("input")
    parser.add_argument("output")
    parser.add_argument("--engine", choices=("envlog", "prom", "orvyn", "volt", "generic"), required=True)
    parser.add_argument("--timeout", type=int, default=180)
    parser.add_argument("--lune")
    parser.add_argument("--lute")
    parser.add_argument("--extra", action="append", default=[])
    args = parser.parse_args()
    try:
        result = asyncio.run(
            run_job(
                Path(args.input).read_bytes(),
                timeout=args.timeout,
                engine=args.engine,
                runtime_bin=args.lune,
                lute_bin=args.lute,
                extra_args=args.extra,
            )
        )
        if result.output:
            Path(args.output).write_bytes(result.output)
        # Deliberately no artifacts zip: the job result must be the clean
        # original source only. Intermediate stages, audit reports and VM
        # buffers that the runner collected are not user deliverables.
        report = dict(
            ok=result.ok,
            status=result.status,
            seconds=result.seconds,
            has_output=bool(result.output),
            engine=args.engine,
        )
    except Exception:
        report = dict(
            ok=False,
            status="Unable to start the selected runtime or complete the job",
            seconds=0.0,
            has_output=False,
            engine=args.engine,
        )
    print("CATLOG_JOB_RESULT " + json.dumps(report, separators=(",", ":")))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
