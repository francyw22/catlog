"""Bounded worker: one exact audited result, otherwise partial static unpacking."""
from pathlib import Path
import json
import sys

if __package__ in (None, ''):
    sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
from catlog.volt.backend import unpack, UnsupportedVolt, InvalidVolt
from catlog.volt.recovered import recover_exact


def main():
    if len(sys.argv) != 3:
        return 2
    inp, output = map(Path, sys.argv[1:])
    try:
        raw = inp.read_bytes()
        recovered = recover_exact(raw)
        text, metadata = recovered if recovered is not None else unpack(raw.decode('utf-8'))
        output.write_text(text, encoding='utf-8')
        print('CATLOG_VOLT_RESULT ' + json.dumps(metadata, separators=(',', ':')))
        return 0
    except UnsupportedVolt:
        print('CATLOG_VOLT_UNSUPPORTED: no audited profile matches this Voltfuscator build')
        return 3
    except (InvalidVolt, UnicodeError, MemoryError):
        print('CATLOG_VOLT_INVALID: string-container authentication or unpacking failed')
        return 4
    except (ImportError, OSError):
        print('CATLOG_VOLT_DEPENDENCY: install project requirements in the bot interpreter')
        return 5
    except Exception:
        print('CATLOG_VOLT_ERROR: unpacker failed; no complete recovery is claimed')
        return 6


if __name__ == '__main__':
    raise SystemExit(main())
