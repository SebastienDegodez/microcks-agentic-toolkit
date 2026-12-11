"""Adds the examples of a proposal to the examples file of an API, `apis/<api>/<api>.examples.yaml`, without changing
any example already there.

An example is new when no APIExamples file of the API (that file, a person's `examples.yaml`, any other) names it yet
for its operation: an example a person wrote or corrected, or the agent improved, is never overwritten, and a
proposal already merged is not proposed again. Microcks reads every APIExamples file of an API, so a name already
used in another file is left out too: the two would compete for the same mock.

    python3 merge-examples.py <proposal> <api directory> [<header of a new file>]

The file is changed as text, so that the lines already in it (their comments, quotes and order) stay as they are and
a review shows only the lines added: each new example is copied from the proposal as `foundry generate` wrote it, at
the indentation of the file, under its operation, or in a new operation at the end of `operations`. A file the text
merge cannot handle (`operations` written in flow style, several documents) is left alone and reported.

Prints  how many examples were added, and exits 0; the file is untouched when none is new.
Exits   1 when the file exists but cannot be merged.
"""
import sys
from pathlib import Path

import yaml

HEADER = "# Proposed by API Foundry (level 1), review needed."


def load(path):
    try:
        return yaml.safe_load(path.read_text(encoding="utf-8"))
    except (OSError, yaml.YAMLError):
        return None


def names_held(api_dir):
    """{(operation, example name)} of every APIExamples file of the API, as written (`404` stays "404")."""
    held = set()
    for path in sorted(api_dir.glob("*.yaml")) + sorted(api_dir.glob("*.yml")):
        document = load(path)
        if not isinstance(document, dict) or document.get("kind") != "APIExamples":
            continue
        layout = Layout(path.read_text(encoding="utf-8"))
        held.update((operation, name) for operation, (_, _, _, entries) in layout.operations.items()
                    for name, _, _ in entries)
    return held


def operations_node(text):
    """The `operations` mapping node of an APIExamples text, and the start lines of the top-level keys."""
    root = yaml.compose(text, Loader=yaml.SafeLoader)
    if not isinstance(root, yaml.MappingNode):
        raise ValueError("not a mapping")
    tops = [key.start_mark.line for key, _ in root.value]
    for key, value in root.value:
        if key.value == "operations":
            return key, value, tops
    return None, None, tops


class Layout:
    """Where each operation and each example of a block-style APIExamples text starts and ends, by line."""

    def __init__(self, text):
        self.lines = text.splitlines(keepends=True)
        self.key, self.node, tops = operations_node(text)
        self.operations = {}
        starts = list(tops)
        self.outer = list(tops)  # the lines where an operation or a top-level key starts
        if isinstance(self.node, yaml.MappingNode):
            for key, examples in self.node.value:
                entries = []
                if isinstance(examples, yaml.MappingNode):
                    entries = [(name.value, name.start_mark.line, name.start_mark.column) for name, _ in examples.value]
                self.operations[str(key.value)] = (key.start_mark.line, key.start_mark.column, examples, entries)
                starts.append(key.start_mark.line)
                self.outer.append(key.start_mark.line)
                starts += [line for _, line, _ in entries]
        self.starts = sorted(set(starts))

    def end(self, line, starts=None):
        """The line after the last content line of the entry that starts at `line`: an example, by default, or an
        operation when `starts` are the outer starts."""
        following = [start for start in (starts or self.starts) if start > line]
        end = following[0] if following else len(self.lines)
        while end > line + 1 and self.lines[end - 1].strip() in ("", "..."):
            end -= 1
        return end

    def block(self, line):
        return self.lines[line:self.end(line)]


def shifted(lines, by):
    """The lines indented `by` more columns (fewer when negative), blank lines kept blank."""
    if by >= 0:
        return [(" " * by + line) if line.strip() else line for line in lines]
    return [line[-by:] if line[:-by].strip() == "" else line.lstrip() for line in lines]


def ending(lines):
    return [line if line.endswith("\n") else line + "\n" for line in lines]


def added(proposal, new):
    """{operation: [example name]} of the proposal's new examples, in the proposal's order."""
    return {operation: [name for name, _, _ in entries if (operation, name) in new]
            for operation, (_, _, _, entries) in proposal.operations.items()
            if any((operation, name) in new for name, _, _ in entries)}


def new_file(proposal, new, header):
    """The proposal, headed, with only its new examples: the lines of the others are dropped."""
    dropped = set()
    for operation, (line, _, _, entries) in proposal.operations.items():
        kept = [name for name, _, _ in entries if (operation, name) in new]
        if not kept:
            dropped.update(range(line, proposal.end(line, proposal.outer)))
            continue
        for name, start, _ in entries:
            if (operation, name) not in new:
                dropped.update(range(start, proposal.end(start)))
    return [header + "\n"] + [line for number, line in enumerate(proposal.lines) if number not in dropped]


def into_existing(target, proposal, wanted):
    """The target's lines with the wanted examples of the proposal inserted, nothing of the target changed."""
    node = target.node
    empty = node is None or (isinstance(node, yaml.ScalarNode) and node.value in ("", "~", "null")) \
        or (isinstance(node, yaml.MappingNode) and not node.value and target.lines[node.start_mark.line].strip() == "operations: {}")
    if not empty and not (isinstance(node, yaml.MappingNode) and not node.flow_style):
        raise ValueError("its operations are not a block mapping")
    insertions = {}  # line → lines to insert before it
    operation_column = min((column for _, column, _, _ in target.operations.values()), default=2)
    appended = []
    for operation, names in wanted.items():
        p_line, p_column, _, p_entries = proposal.operations[operation]
        p_example_column = min(column for _, _, column in p_entries)
        examples = [line for name, start, _ in p_entries if name in names for line in proposal.block(start)]
        if operation in target.operations:
            t_line, t_column, node, t_entries = target.operations[operation]
            if not isinstance(node, yaml.MappingNode) or node.flow_style:
                raise ValueError(f"the examples of {operation} are not a block mapping")
            column = min((column for _, _, column in t_entries), default=t_column + 2)
            insertions.setdefault(target.end(t_line, target.outer), []).extend(ending(shifted(examples, column - p_example_column)))
        else:
            head = shifted(proposal.lines[p_line:p_line + 1], operation_column - p_column)
            appended += ending(head + shifted(examples, operation_column + (p_example_column - p_column) - p_example_column))
    lines = list(target.lines)
    if appended:
        if target.operations:
            last = max(line for line, _, _, _ in target.operations.values())
            insertions.setdefault(target.end(last, target.outer), []).extend(appended)
        elif target.key is not None:
            # `operations:` without any operation yet: the new ones go right under it.
            lines[target.key.start_mark.line] = "operations:\n"
            insertions.setdefault(target.end(target.key.start_mark.line), []).extend(appended)
        else:
            insertions.setdefault(len(lines), []).extend(["operations:\n"] + appended)
    if lines and not lines[-1].endswith("\n"):
        lines[-1] += "\n"
    merged = []
    for number in range(len(lines) + 1):
        merged += insertions.get(number, [])
        if number < len(lines):
            merged.append(lines[number])
    return merged


def main(proposal_path, api_dir, header=HEADER):
    api_dir = Path(api_dir)
    target_path = api_dir / f"{api_dir.name}.examples.yaml"
    proposal = Layout(Path(proposal_path).read_text(encoding="utf-8"))
    held = names_held(api_dir)
    new = {(operation, name) for operation, (_, _, _, entries) in proposal.operations.items()
           for name, _, _ in entries if (operation, name) not in held}
    wanted = added(proposal, new)
    count = sum(len(names) for names in wanted.values())
    if not count:
        print("0 examples added")
        return 0
    if target_path.exists():
        text = target_path.read_text(encoding="utf-8")
        try:
            merged = into_existing(Layout(text), proposal, wanted)
        except (ValueError, yaml.YAMLError) as error:
            print(f"{target_path.name} cannot be merged: {error}", file=sys.stderr)
            return 1
    else:
        merged = new_file(proposal, new, header)
    result = "".join(merged)
    # The merge must hold every example the file held, unchanged, and every new one.
    before = (load(target_path) or {}).get("operations") or {} if target_path.exists() else {}
    after = yaml.safe_load(result).get("operations") or {}
    expected = yaml.safe_load(Path(proposal_path).read_text(encoding="utf-8")).get("operations") or {}
    for operation, examples in before.items():
        for name, example in (examples or {}).items():
            if (after.get(operation) or {}).get(name) != example:
                print(f"merge refused: it would change {operation} {name}", file=sys.stderr)
                return 1
    for operation, names in wanted.items():
        for name in names:
            mine = {str(key): value for key, value in (after.get(operation) or {}).items()}
            theirs = {str(key): value for key, value in (expected.get(operation) or {}).items()}
            if mine.get(name) != theirs.get(name):
                print(f"merge refused: {operation} {name} is not the proposed one", file=sys.stderr)
                return 1
    target_path.write_text(result, encoding="utf-8")
    print(f"{count} example{'s' if count != 1 else ''} added")
    return 0


if __name__ == "__main__":
    sys.exit(main(*sys.argv[1:4]))
