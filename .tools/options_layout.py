"""Check native two-column option rows in an integrated source tree."""

import argparse
from dataclasses import dataclass
from pathlib import Path
import subprocess
import sys

from guardrails import bracket_pairs, chain_names, ends_expr, lua_tokens, split_top, sym


# Exact adjacent controls with layout evidence outside their slot configs.
INTENTIONAL = {
    ("EUI_AuraBuffReminders_Options.lua", "CONSUMABLES",
     "Inky Black Potion", "Show Without Item in Bags"):
        "The right region hosts the native Choose Zones button.",
    ("EUI_BlizzardSkin_Options.lua", "BLIZZARD TOOLTIP",
     "Show Max Stack for Items", "Show Health Strip"):
        "The final basic content control is independent of the following reskin controls.",
    ("EUI_Chat_Options.lua", "BORDER", "Sync Border with Chat Panel", "Border Style"):
        "The master toggle stands above the paired style/size and width/height editors.",
    ("EUI_Glows_Options.lua", "<section without a header>",
     "{ type = label , text = item . label , tooltip", "{ type = label , text = site . label }"):
        "InfoRow writes the status count and attaches Go to Settings in the right region.",
    ("EUI_Glows_Options.lua", "<section without a header>",
     "{ type = label , text = item . label , tooltip", "GO . DropdownSpec ( desc , site . label )"):
        "The same InfoRow precedes both forms of the site editor.",
    ("EUI_SimpleLootCouncil_Options.lua", "<section without a header>",
     "<empty left slot>", "pending . cfg"):
        "Flush aligns an unpaired dependent control directly below its right-column dependency.",
    ("EUI_SimpleLootCouncil_Options.lua", "section . title : upper ( )",
     "<empty left slot>", "pending . cfg"):
        "The dependent alignment also applies within declared schema sections.",
    ("RaidFrames_Options/FramesPages_Options.lua", "FRAME SIZES",
     "<empty left slot>", "Auto Resize Icons"):
        "The checkbox dropdown overlays the right region, as documented at the call.",
    ("UnitFrames_Options/SharedBars_Options.lua", "POWER BAR", "Hide Empty Power Bar", "Boss Health Marker"):
        "UpdatePowerRow5 hides the player row on target and focus, where Hide Empty Power Bar appears.",
}

LAYOUT_METHODS = {
    "DualRow", "SectionHeader", "Spacer", "TripleRow", "MultiSwatchRow",
    "DropdownWithOffsets", "Button", "WideButton", "WideDualButton",
    "WideTripleButton", "WideDropdown", "TripleDropdown", "TripleSlider",
    "Toggle", "Slider", "Dropdown", "Checkbox",
}
AUXILIARY_METHODS = {"BuildInlineButton", "BuildInlineCog", "BuildInlineSwatches"}


@dataclass(frozen=True)
class Row:
    line: int
    left: str
    right: str
    left_blank: bool
    right_blank: bool
    full_width: bool


def arguments(tokens, pairs, start):
    args, begin = [], start + 1
    i = begin
    while i < pairs[start]:
        if sym(tokens[i]) == ",":
            args.append(tokens[begin:i])
            begin = i + 1
        i = pairs.get(i, i) + 1
    return args + [tokens[begin:i]]


def shape(tokens):
    return tuple((kind, value) for kind, value, _ in tokens)


def blank(tokens):
    if len(tokens) >= 5 and chain_names(tokens[:-2]) and shape(tokens[-2:]) == (("op", "("), ("op", ")")):
        return tokens[-3][1] == "BlankRowCfg"
    if not tokens or sym(tokens[0]) != "{":
        return False
    pairs = bracket_pairs(tokens)
    if pairs.get(0) != len(tokens) - 1:
        return False
    fields = {field[0][1]: field[2][1] for field in arguments(tokens, pairs, 0)
              if len(field) == 3 and field[0][0] == "name" and sym(field[1]) == "="
              and field[2][0] == "string"}
    return fields.get("type") == "spacer" or (fields.get("type") == "label" and fields.get("text") == "")


def label(tokens):
    for i in range(len(tokens) - 2):
        if tokens[i][:2] == ("name", "text") and sym(tokens[i + 1]) == "=" and tokens[i + 2][0] == "string":
            return tokens[i + 2][1]
    return " ".join(value for _, value, _ in tokens[:12]) or "<omitted>"


class Conditions:
    """Canonical decision diagrams keep branches correlated without enumerating layouts."""

    def __init__(self):
        self.nodes = [None, None]
        self.unique = {}
        self.variables = {}
        self.cache = {}
        self.inverse = {0: 1, 1: 0}

    def node(self, variable, low, high):
        if low == high:
            return low
        key = variable, low, high
        if key not in self.unique:
            self.unique[key] = len(self.nodes)
            self.nodes.append(key)
        return self.unique[key]

    def atom(self, name):
        return self.node(self.variables.setdefault(name, len(self.variables)), 0, 1)

    def negate(self, value):
        if value not in self.inverse:
            variable, low, high = self.nodes[value]
            inverse = self.node(variable, self.negate(low), self.negate(high))
            self.inverse[value] = inverse
            self.inverse[inverse] = value
        return self.inverse[value]

    def both(self, a, b):
        if not a or not b:
            return 0
        if a == 1 or a == b:
            return b
        if b == 1:
            return a
        key = min(a, b), max(a, b)
        if key not in self.cache:
            va, la, ha = self.nodes[a]
            vb, lb, hb = self.nodes[b]
            if va < vb:
                lb = hb = b
            if vb < va:
                la = ha = a
            self.cache[key] = self.node(min(va, vb), self.both(la, lb), self.both(ha, hb))
        return self.cache[key]

    def either(self, a, b):
        return self.negate(self.both(self.negate(a), self.negate(b)))


@dataclass(frozen=True)
class Value:
    text: str
    truth: int
    blank: int = 0
    identity: tuple = ()


@dataclass
class Helper:
    start: int
    params: int
    captured: dict
    live: dict
    visible: dict


class Scan:
    """Follow layout calls and local values through the supported Lua constructs."""

    def __init__(self, source):
        self.tokens = lua_tokens(source)
        self.pairs = bracket_pairs(self.tokens)
        self.ends, self.arms = {}, {}
        self.conditions = Conditions()
        self.reports = {}
        self.functions = {}
        self.called = set()
        self.equalities = {}
        self.tables = {}
        self.index_blocks()

    def index_blocks(self):
        stack = []
        for i, token in enumerate(self.tokens):
            word = sym(token)
            if word in {"if", "function", "do", "repeat"}:
                stack.append(i)
                self.arms[i] = []
            elif word in {"then", "elseif", "else"} and stack:
                self.arms[stack[-1]].append(i)
            elif word in {"end", "until"} and stack:
                self.ends[stack.pop()] = i

    def value(self, tokens, env):
        c = self.conditions
        key = shape(tokens)
        if not tokens or key in {(("keyword", "nil"),), (("keyword", "false"),)}:
            return Value(label(tokens), 0, 1)
        if sym(tokens[0]) == "(" and bracket_pairs(tokens).get(0) == len(tokens) - 1:
            return self.value(tokens[1:-1], env)
        # Short circuiting selects an operand, including its slot classification.
        for operator in ("or", "and"):
            parts = split_top(tokens, operator)
            if len(parts) > 1:
                result = self.value(parts[-1], env)
                for part in reversed(parts[:-1]):
                    first = self.value(part, env)
                    result = self.choose(first.truth, first, result) if operator == "or" else \
                        self.choose(first.truth, result, first)
                return result
        for operator in ("==", "~="):
            parts = split_top(tokens, operator)
            if len(parts) == 2:
                a, b = (shape(part) for part in parts)
                if b in {(("keyword", "true"),), (("keyword", "false"),), (("keyword", "nil"),)}:
                    truth = self.value(parts[0], env).truth
                    if b != (("keyword", "true"),):
                        truth = c.negate(truth)
                elif len(b) == 1 and b[0][0] in {"string", "number"}:
                    known = self.equalities.setdefault(a, {})
                    if b not in known:
                        test = c.atom(("equals", a, b))
                        for other in known.values():
                            test = c.both(test, c.negate(other))
                        known[b] = test
                    truth = known[b]
                else:
                    truth = c.atom(("equals", *sorted((a, b))))
                return Value(label(tokens), c.negate(truth) if operator == "~=" else truth)
        if sym(tokens[0]) == "not":
            return Value(label(tokens), c.negate(self.value(tokens[1:], env).truth))
        if chain_names(tokens) and key in env:
            return env[key]
        pairs = bracket_pairs(tokens)
        opening = min((i for i in pairs if sym(tokens[i]) == "("), default=None)
        if opening is not None and pairs[opening] == len(tokens) - 1:
            name = chain_names(tokens[:opening])
            if name and name[-2:] == ("BlizzStyle", "Gate"):
                args = arguments(tokens, pairs, opening)
                if len(args) >= 2:
                    return self.value(args[1], env)
            if name and (fn := env.get(shape(tokens[:opening]))) and fn.identity and fn.identity[0][0] == "function":
                params = fn.identity[0][1]
                end = fn.identity[1][1]
                scope = dict(env)
                args = arguments(tokens, pairs, opening)
                for param, arg in zip(arguments(self.tokens, self.pairs, params), args):
                    scope[shape(param)] = self.value(arg, env)
                # Re-entering the same factory is outside the modeled subset.
                scope = {key: item for key, item in scope.items() if item.identity != fn.identity}
                return self.value(self.tokens[self.pairs[params] + 2:end], scope)
        if chain_names(tokens) and len(tokens) > 1:
            for i in range(len(tokens) - 2, 0, -2):
                if alias := env.get(shape(tokens[:i])):
                    if alias.identity:
                        if alias.identity in self.tables:
                            fields = self.tables[alias.identity]
                            field = fields.get(tokens[i + 1][1], [])
                            return self.value(field + tokens[i + 2:] if field else [], env)
                        identity = alias.identity + key[i:]
                        return Value(label(tokens), c.atom(identity), identity=identity)
        if blank(tokens):
            return Value(label(tokens), 1, 1)
        if sym(tokens[0]) == "{" and pairs.get(0) == len(tokens) - 1:
            if key not in self.tables:
                self.tables[key] = {
                    field[0][1]: field[2:] for field in arguments(tokens, pairs, 0)
                    if len(field) >= 3 and field[0][0] == "name" and sym(field[1]) == "="
                }
            return Value(label(tokens), 1, identity=key)
        if sym(tokens[0]) == "true" or tokens[0][0] in {"string", "number"}:
            return Value(label(tokens), 1, identity=key)
        return Value(label(tokens), c.atom(key), identity=key)

    def choose(self, test, yes, no):
        if test == 1 or yes == no:
            return yes
        if not test:
            return no
        c = self.conditions
        otherwise = c.negate(test)
        return Value(yes.text if yes.truth else no.text,
                     c.either(c.both(test, yes.truth), c.both(otherwise, no.truth)),
                     c.either(c.both(test, yes.blank), c.both(otherwise, no.blank)),
                     yes.identity if yes.identity == no.identity else ())

    def expression_end(self, start, end):
        """Skip nested expressions and stop before the next Lua statement."""
        i = start
        while i < end:
            word = sym(self.tokens[i])
            if i > start and (word in {";", "local", "if", "return", "for", "while",
                                       "repeat", "break", "do", "end", "else", "elseif", "until"}
                              or (self.tokens[i][0] == "name" and ends_expr(self.tokens[i - 1]))):
                break
            i = self.ends.get(i, self.pairs.get(i, i)) + 1
        return i

    def bind(self, i, start, end, env, test, locals_):
        t = self.tokens
        if i <= start or t[i - 1][0] != "name":
            return
        left = i - 1
        while left >= start + 2 and sym(t[left - 1]) in {",", "."} and t[left - 2][0] == "name":
            left -= 2
        if left > start and sym(t[left - 1]) in {".", "]", ":"}:
            return
        names = split_top(t[left:i], ",")
        if not all(chain_names(name) for name in names):
            return
        values = split_top(t[i + 1:self.expression_end(i + 1, end)], ",")
        for index, name in enumerate(names):
            key = shape(name)
            old = self.value(name, env)
            new = self.value(values[index], env) if index < len(values) else Value("nil", 0, 1)
            if left > start and sym(t[left - 1]) == "local":
                locals_.setdefault(key, env.get(key))
                env[key] = new
            else:
                env[key] = self.choose(test, new, old)

    def row(self, method, args, line, env, test, streams, result=()):
        if len(args) < 2:
            return
        c = self.conditions
        parent = self.value(args[0], env).identity or shape(args[0])
        sections, pending = streams.setdefault(parent, ({"<section without a header>": 1}, {}))
        otherwise = c.negate(test)
        if method == "SectionHeader":
            for section in sections:
                sections[section] = c.both(sections[section], otherwise)
            title = self.value(args[1], env).text
            sections[title] = c.either(sections.get(title, 0), test)
        elif method == "DualRow" and len(args) >= 3:
            left = self.value(args[2], env)
            right = self.value(args[3] if len(args) > 3 else [], env)
            row = Row(line, left.text, right.text, bool(left.blank), bool(right.blank), not right.truth)
            if result:
                env[result] = Value(left.text, 1, identity=(("row", line),))
            paired = c.both(test, right.truth)
            occupied = c.both(paired, c.negate(left.blank))
            for (section, previous), guard in pending.items():
                if c.both(occupied, guard):
                    self.reports[section, previous, row] = None
            for section, guard in sections.items():
                if c.both(guard, c.both(c.both(paired, left.blank), c.negate(right.blank))):
                    self.reports[section, row, row] = None
        for entry, guard in list(pending.items()):
            rest = c.both(guard, otherwise)
            if rest:
                pending[entry] = rest
            else:
                del pending[entry]
        if method == "DualRow" and len(args) >= 3:
            vacancy = c.both(occupied, right.blank)
            for section, guard in sections.items():
                active = c.both(vacancy, guard)
                if active:
                    pending[section, row] = c.either(pending.get((section, row), 0), active)

    def call(self, i, env, helpers, test, streams, active):
        t = self.tokens
        j = i + 1
        while j + 1 < len(t) and sym(t[j]) in {".", ":"} and t[j + 1][0] == "name":
            j += 2
        if j not in self.pairs or sym(t[j]) != "(":
            return
        args = arguments(t, self.pairs, j)
        name = shape(t[i:j])
        method = t[j - 1][1]
        result = ()
        if i and sym(t[i - 1]) == "=":
            left = i - 2
            while left >= 2 and sym(t[left - 1]) in {",", "."} and t[left - 2][0] == "name":
                left -= 2
            result = shape(split_top(t[left:i - 1], ",")[0])
        alias = env.get(name)
        if alias and alias.identity:
            original = alias.identity
            if original[0][0] == "function":
                original = next((key for key, helper in helpers.items()
                                 if helper.params == original[0][1]), original)
            if original[-1][1] in LAYOUT_METHODS:
                self.row(original[-1][1], args[1:], t[i][2], env, test, streams, result)
                return
            if original in helpers:
                name = original
        if name in helpers:
            helper = helpers[name]
            if helper.start not in active:
                self.called.add(helper.start)
                scope = helper.captured | helper.live
                for param, arg in zip(arguments(t, self.pairs, helper.params), args):
                    scope[shape(param)] = self.value(arg, env)
                self.walk(self.pairs[helper.params] + 1, self.ends[helper.start], scope,
                          dict(helper.visible), test, streams, active | {helper.start})
        elif method in LAYOUT_METHODS and j > i + 1:
            if sym(t[j - 2]) == ".":
                args = args[1:]
            self.row(method, args, t[i][2], env, test, streams, result)
        elif method in AUXILIARY_METHODS:
            region = self.value(args[0], env).identity
            if region and region[0][0] == "row" and region[-1] == ("name", "_rightRegion"):
                for _, pending in streams.values():
                    for (section, row), guard in list(pending.items()):
                        if row.line == region[0][1]:
                            pending[section, row] = self.conditions.both(guard, self.conditions.negate(test))

    def walk(self, start, end, env, helpers, test, streams, active=frozenset()):
        c = self.conditions
        t = self.tokens
        i = start
        locals_ = {}
        while i < end and test:
            word = sym(t[i])
            if word == "if":
                guard, body = test, i + 1
                arms = self.arms[i]
                for index, marker in enumerate(arms):
                    if sym(t[marker]) not in {"then", "else"}:
                        body = marker + 1
                        continue
                    selected = self.value(t[body:marker], env).truth if sym(t[marker]) == "then" else 1
                    stop = arms[index + 1] if index + 1 < len(arms) else self.ends[i]
                    branch = c.both(guard, selected)
                    remaining = self.walk(marker + 1, stop, env, dict(helpers), branch, streams, active)
                    test = c.either(c.both(test, c.negate(branch)), remaining)
                    guard = c.both(guard, c.negate(selected))
                i = self.ends[i]
            elif word in {"for", "while"}:
                header = i + 1
                while sym(t[header]) != "do":
                    header = self.pairs.get(header, self.ends.get(header, header)) + 1
                entered = self.value(t[i + 1:header], env).truth
                self.walk(header + 1, self.ends[header], env, dict(helpers),
                          c.both(test, entered), streams, active)
                i = self.ends[header]
            elif word in {"do", "repeat"}:
                test = self.walk(i + 1, self.ends[i], env, dict(helpers), test, streams, active)
                i = self.ends[i]
            elif word == "function":
                params = next(j for j in range(i + 1, self.ends[i]) if sym(t[j]) == "(")
                name = shape(t[i + 1:params])
                self.functions.setdefault(i, (params, dict(env), dict(helpers)))
                if name:
                    body = self.pairs[params] + 1
                    end_fn = self.ends[i]
                    locals_.setdefault(name, env.get(name))
                    identity = name
                    if (body < end_fn and sym(t[body]) == "return"
                            and self.expression_end(body + 1, end_fn) == end_fn):
                        identity = (("function", params), ("end", end_fn))
                    env[name] = Value(t[i + 1][1], 1, identity=identity)
                    body_names = {token[1] for token in t[self.pairs[params] + 1:self.ends[i]]
                                  if token[0] == "name"}
                    if body_names.intersection(LAYOUT_METHODS
                                               | {key[-1][1] for key in helpers}):
                        helpers[name] = Helper(i, params, dict(env), env, helpers)
                i = self.ends[i]
            elif word == "return":
                if i + 1 < end and t[i + 1][0] == "name":
                    self.call(i + 1, env, helpers, test, streams, active)
                test = 0
            elif word == "local" and i + 1 < end and t[i + 1][0] == "name":
                last = i + 2
                while last + 1 < end and sym(t[last]) == "," and t[last + 1][0] == "name":
                    last += 2
                if last == end or sym(t[last]) != "=":
                    for part in split_top(t[i + 1:last], ","):
                        key = shape(part)
                        locals_.setdefault(key, env.get(key))
                        env[key] = Value("nil", 0, 1)
            elif word == "=":
                self.bind(i, start, end, env, test, locals_)
            elif t[i][0] == "name" and (i == start or sym(t[i - 1]) not in {".", ":"}):
                self.call(i, env, helpers, test, streams, active)
            i += 1
        for key, previous in locals_.items():
            if previous is None:
                env.pop(key, None)
            else:
                env[key] = previous
        return test

    def findings(self):
        self.walk(0, len(self.tokens), {}, {}, 1, {})
        done = set()
        while todo := self.functions.keys() - done:
            fn = min(todo)
            params, env, helpers = self.functions[fn]
            done.add(fn)
            if fn not in self.called:
                self.walk(self.pairs[params] + 1, self.ends[fn], env, helpers, 1, {}, {fn})
        return self.reports


def findings(source):
    return iter(Scan(source).findings())


def validate(root):
    """Run the required layout and semantic checks against a final candidate tree."""
    tests = Path(__file__).resolve().with_name("tests")
    for command in (
        [tests / "test_options_layout.py"],
        [Path(__file__).resolve(), "--root", root],
        [tests / "test_options_panel_navigation.py", "--source", root / "EllesmereUI_Panel.lua"],
        [tests / "test_nameplates_extras_layout.py", "--source",
         root / "EllesmereUIOptions/Nameplates_Options/GeneralPage_Options.lua"],
        [tests / "test_semantic_audit.py", "--root", root],
    ):
        subprocess.run([sys.executable, "-B", *command], check=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[1])
    parser.add_argument("--validate", action="store_true",
                        help="run layout checks and semantic audit examples with Lua 5.1")
    parser.add_argument("--preflight", action="store_true",
                        help="check execution support for the Lua 5.1 fixtures")
    args = parser.parse_args()
    try:
        if args.preflight:
            tests = Path(__file__).resolve().with_name("tests")
            subprocess.run([sys.executable, "-B", tests / "test_nameplates_extras_layout.py",
                            "--preflight"], check=True)
            return 0
        if args.validate:
            validate(args.root.resolve())
            return 0
    except (OSError, RuntimeError, subprocess.CalledProcessError) as error:
        parser.exit(1, f"Options layout checkpoint failed: {error}\n")
    paths = list(args.root.glob("*.lua"))
    for module in args.root.glob("EllesmereUI*"):
        if module.is_dir() and module.name != "EllesmereUILocales":
            paths.extend(path for path in module.rglob("*")
                         if path.is_file() and path.suffix.lower() == ".lua"
                         and not {"libs", "locales"}.intersection(part.lower() for part in path.relative_to(module).parts))
    files = sorted((path, source) for path in set(paths)
                   if "DualRow" in (source := path.read_text(encoding="utf-8-sig")))
    if not files:
        parser.exit(1, f"No addon Lua files with DualRow found under {args.root}\n")
    failures = 0
    for path, source in files:
        for section, left, following in findings(source):
            relative = path.relative_to(args.root)
            option = relative.relative_to("EllesmereUIOptions").as_posix() \
                if relative.parts[0] == "EllesmereUIOptions" else relative.as_posix()
            pair = ("<empty left slot>", left.right) if left is following else (left.left, following.left)
            if (option, section, *pair) in INTENTIONAL:
                continue
            failures += 1
            detail = (f"empty left slot before {left.right}" if left is following else
                      f"{left.left} leaves a right slot before {following.left} (line {following.line})")
            print(f"{relative.as_posix()}:{left.line} [{section}]: {detail}")
    print(f"Options layout: {len(files)} Lua files scanned, {failures} slot gaps.")
    return bool(failures)


if __name__ == "__main__":
    raise SystemExit(main())
