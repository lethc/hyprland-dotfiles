#!/usr/bin/env python3
"""Print one desktop string; values are output text, never executable code."""
import sys
from ui_strings import selected_code, text

if __name__ == '__main__':
    try:
        print(text(sys.argv[1], selected_code(), *sys.argv[2:]))
    except (IndexError, KeyError, ValueError) as error:
        print(f'Unknown or invalid desktop string: {error}', file=sys.stderr)
        sys.exit(2)
