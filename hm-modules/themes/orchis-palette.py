"""Apply the Mocha Lavender palette to upstream Orchis CSS and SVG assets."""
import re
import sys
from pathlib import Path

COLORS = {
    "212121": "1e1e2e", "2c2c2c": "181825", "242424": "181825",
    "1a1a1a": "181825", "262626": "181825", "1e1e1e": "181825",
    "0f0f0f": "11111b", "3c3c3c": "313244", "404040": "313244",
    "4d4d4d": "313244", "535353": "45475a", "474747": "45475a",
    "282828": "181825", "323232": "313244", "3a474e": "45475a",
    "3281ea": "b4befe", "4285f4": "b4befe", "3daee6": "b4befe",
    "1a73e8": "b4befe", "2861c6": "b4befe", "0057ae": "89b4fa",
    "dfdfdf": "cdd6f4", "efefef": "cdd6f4", "ffffff": "cdd6f4",
    "eaeaea": "cdd6f4", "c1c1c1": "bac2de", "989898": "a6adc8",
    "696969": "6c7086", "5a5a5a": "585b70", "424242": "45475a",
    "f44336": "f38ba8", "f04a50": "f38ba8", "fbc02d": "f9e2af",
    "f57c00": "fab387", "81c995": "a6e3a1", "e040fb": "cba6f7",
    "b74aff": "cba6f7", "ba68c8": "cba6f7",
}
HEX = re.compile(r"#([0-9a-f]{6})([0-9a-f]{2})?\b", re.I)
RGB = re.compile(r"\b(rgb|rgba)\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)([^)]*)\)")


def rgb(match):
    key = ''.join(f'{int(match[i]):02x}' for i in (2, 3, 4))
    target = COLORS.get(key)
    if target is None:
        return match[0]
    channels = ', '.join(str(int(target[i:i + 2], 16)) for i in (0, 2, 4))
    return f'{match[1]}({channels}{match[5]})'


for argument in sys.argv[1:]:
    root = Path(argument)
    files = root.rglob('*') if root.is_dir() else [root]
    for path in files:
        if path.is_file() and path.suffix in {'.css', '.svg', '.kvconfig'}:
            data = path.read_text()
            data = HEX.sub(lambda m: '#' + COLORS.get(m[1].lower(), m[1]) + (m[2] or ''), data)
            data = RGB.sub(rgb, data)
            data = re.sub(r'\bwhite\b', '#cdd6f4', data)
            path.write_text(data)
