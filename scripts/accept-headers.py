"""Adds an `Accept` request header to each proposed example of an operation that answers in more than one media type.

Microcks picks a mock response by its dispatch criteria, then by the request's Accept header. When an example shares
its criteria with an example of another media type (the Pastry contract has `Eclair Cafe` in JSON and in XML), a
request without Accept gets either one, and the test of the example fails about one run in two. Asking for the
example's own media type makes the mock, and so the judgement, deterministic.

    python3 accept-headers.py <contract> <proposed APIExamples>

The lines are inserted into the file as `foundry generate` wrote it (two spaces per level), so that the rest of the
proposal keeps its exact text.
"""
import sys

import yaml


def media_types(operation):
    return {media for response in (operation.get("responses") or {}).values() if isinstance(response, dict)
            for media in (response.get("content") or {})}


def wanted(contract, proposal):
    """(operation key, example name) → the media type to ask for, for the examples that need a header."""
    headers = {}
    for key, examples in (proposal.get("operations") or {}).items():
        verb, _, path = key.partition(" ")
        operation = ((contract.get("paths") or {}).get(path) or {}).get(verb.lower()) or {}
        if len(media_types(operation)) < 2:
            continue
        for name, example in (examples or {}).items():
            media = (example.get("response") or {}).get("mediaType")
            if media and "Accept" not in ((example.get("request") or {}).get("headers") or {}):
                headers[(key, str(name))] = (media, "headers" in (example.get("request") or {}))
    return headers


def insert(lines, headers):
    out, operation, example = [], None, None
    for line in lines:
        stripped = line.rstrip("\n")
        if stripped.startswith("  ") and not stripped.startswith("   ") and stripped.endswith(":"):
            operation, example = yaml.safe_load(stripped.strip()[:-1] + ": x").popitem()[0], None
        elif stripped.startswith("    ") and not stripped.startswith("     ") and stripped.endswith(":"):
            example = str(yaml.safe_load(stripped.strip()[:-1] + ": x").popitem()[0])
        need = headers.get((operation, example))
        if need and stripped == "      request: {}":
            out += ["      request:\n", "        headers:\n", f"          Accept: {need[0]}\n"]
            continue
        out.append(line)
        if need and stripped == "      request:" and not need[1]:
            out += ["        headers:\n", f"          Accept: {need[0]}\n"]
        elif need and stripped == "        headers:":
            out.append(f"          Accept: {need[0]}\n")
    return out


def main(contract_path, examples_path):
    with open(contract_path, encoding="utf-8") as contract_file:
        contract = yaml.safe_load(contract_file)
    with open(examples_path, encoding="utf-8") as examples_file:
        lines = examples_file.readlines()
    headers = wanted(contract, yaml.safe_load("".join(lines)))
    if headers:
        with open(examples_path, "w", encoding="utf-8") as examples_file:
            examples_file.writelines(insert(lines, headers))


if __name__ == "__main__":
    main(*sys.argv[1:3])
