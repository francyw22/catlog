"""Resource-limited CLI worker; neither original entry nor handlers are invoked."""

from pathlib import Path
import json
import sys

if __package__ in (None, ""):
    sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
from catlog.orvyn.backend import decode, UnsupportedOrvyn, InvalidOrvyn


def main():
    if len(sys.argv) != 3:
        print("Orvyn worker requires input and output paths")
        return 2
    inp, output = map(Path, sys.argv[1:])
    try:
        text, metadata, _ = decode(inp.read_text(encoding="utf-8"))
        output.write_text(text, encoding="utf-8")
        print("CATLOG_ORVYN_RESULT " + json.dumps(metadata, separators=(",", ":")))
        return 0
    except UnsupportedOrvyn:
        print(
            "CATLOG_ORVYN_UNSUPPORTED: no audited profile matches this build; no input code was executed"
        )
        return 3
    except (InvalidOrvyn, UnicodeError, MemoryError):
        print(
            "CATLOG_ORVYN_INVALID: decoding or authentication failed; recovery is not verified"
        )
        return 4
    except Exception:
        print(
            "CATLOG_ORVYN_ERROR: decoder unavailable or internal failure; recovery is not verified"
        )
        return 5


if __name__ == "__main__":
    raise SystemExit(main())
