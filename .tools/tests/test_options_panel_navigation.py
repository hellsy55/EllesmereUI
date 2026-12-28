"""Exercise the panel's page selection without loading WoW frames."""

import argparse
from pathlib import Path
import subprocess

from test_nameplates_extras_layout import run


def extract(source, method, start, stop):
    method_start = source.index(f"\nfunction EllesmereUI:{method}(")
    method_end = source.index("\nend\n", method_start)
    body = source[method_start:method_end]
    return body[body.index(start):body.index(stop) if stop else len(body)]


def fixture(source):
    select_page = extract(source, "SelectPage", "\nfunction", "\n    -- A link tab")
    select_module = extract(source, "SelectModule", "\n    local targetPage =", None)
    return f"""
assert(_VERSION == "Lua 5.1", "Expected a Lua 5.1 interpreter")
local EllesmereUI = {{}}
local activeModule, activePage = "First", "General"
local modules = {{
    First = {{pages = {{"General", "Advanced"}}}},
    Second = {{pages = {{"General", "Advanced"}}}},
}}
local opened = {{}}
{select_page}
    activePage = pageName
    opened[#opened + 1] = activeModule .. ":" .. pageName
end

function EllesmereUI:SelectModule(folderName, requestedPage)
    local config = modules[folderName]
    activeModule = folderName
{select_module}
end

EllesmereUI:SelectModule("Second")
assert(#opened == 1 and opened[1] == "Second:General", "Module switch must open its first page")
EllesmereUI:SelectPage("General")
assert(#opened == 1, "Selecting the active page must skip rebuilding it")
EllesmereUI:SelectModule("First", "Advanced")
assert(#opened == 2 and opened[2] == "First:Advanced", "Explicit page selection must be honored")

EllesmereUI.SpecOverrides_EditSessionActive = function() return true end
EllesmereUI.SpecOverrides_PageExcluded = function(_, page) return page == "General" end
EllesmereUI:SelectModule("Second")
assert(#opened == 3 and opened[3] == "Second:Advanced", "Locked page must fall back to an available page")
print("Options panel navigation: all 4 scenarios passed.")
""".encode("utf-8")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, required=True)
    args = parser.parse_args()
    try:
        run(fixture(args.source.read_text(encoding="utf-8-sig")))
    except (OSError, ValueError, RuntimeError, AttributeError, subprocess.SubprocessError) as error:
        parser.exit(1, f"Options panel navigation check failed for {args.source}: {error}\n")


if __name__ == "__main__":
    main()
