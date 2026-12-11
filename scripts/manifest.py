"""Writes the manifest of a contracts repository after level 1: per API, its operations, the examples the repository
already holds (in every APIExamples file of the API), the examples level 1 proposes, those it adds because no examples
file holds them yet (`new`, what merge-examples.py adds to apis/<api>/<api>.examples.yaml), and the gaps the level 2
agent should work on.

    python3 manifest.py <repository> <level 1 output>
"""
import json
import re
import sys
from pathlib import Path

import yaml

METHODS = ("get", "put", "post", "delete", "options", "head", "patch", "trace")
# Values level 1 draws when it knows nothing but the field name: `customerId-1`, `name-2`.
PLACEHOLDER = re.compile(r"^[A-Za-z][A-Za-z0-9]*-\d+$")


def load(path):
    try:
        return yaml.safe_load(path.read_text(encoding="utf-8"))
    except (OSError, yaml.YAMLError):
        return None


def examples_files(api_dir):
    for path in sorted(api_dir.glob("*.yaml")):
        document = load(path)
        if isinstance(document, dict) and document.get("kind") == "APIExamples":
            yield path, document


def named_examples(document):
    """{operation key: {example name: example}} of one APIExamples document."""
    return {key: dict(examples or {}) for key, examples in (document.get("operations") or {}).items()}


def statuses(examples):
    return sorted({str((example or {}).get("response", {}).get("status", "")) for example in examples.values()} - {""})


def leaves(value):
    if isinstance(value, dict):
        for child in value.values():
            yield from leaves(child)
    elif isinstance(value, list):
        for child in value:
            yield from leaves(child)
    else:
        yield value


def has_placeholder(examples):
    return any(isinstance(leaf, str) and PLACEHOLDER.match(leaf) for leaf in leaves(examples))


def components(contract):
    schemas = (contract.get("components") or {}).get("schemas") or {}
    enums, formats = [], set()
    for name, schema in schemas.items():
        for field, spec in ((schema or {}).get("properties") or {}).items():
            spec = spec or {}
            if "enum" in spec:
                enums.append({"schema": name, "field": field, "values": spec["enum"]})
            if "format" in spec:
                formats.add(spec["format"])
    return {"schemas": sorted(schemas), "enums": enums, "formats": sorted(formats)}


def describe(api_dir, output):
    name = api_dir.name
    contract = load(api_dir / "openapi.yaml")
    if not isinstance(contract, dict) or "openapi" not in contract:
        return None
    existing = {}
    for _, document in examples_files(api_dir):
        for key, examples in named_examples(document).items():
            existing.setdefault(key, {}).update(examples)
    proposal = load(output / name / "examples.yaml") if (output / name / "examples.yaml").exists() else None
    proposed = named_examples(proposal) if isinstance(proposal, dict) else {}
    operations = []
    for path, item in (contract.get("paths") or {}).items():
        for method in METHODS:
            operation = (item or {}).get(method)
            if operation is None:
                continue
            key = f"{method.upper()} {path}"
            declared = sorted(str(code) for code in (operation.get("responses") or {}))
            have, propose = existing.get(key, {}), proposed.get(key, {})
            all_statuses = statuses(have) + statuses(propose)
            gaps = []
            if not have and not propose:
                gaps.append("no-example")
            if not any(status.startswith(("4", "5")) for status in all_statuses):
                gaps.append("no-error-response")
            if has_placeholder(propose):
                gaps.append("placeholder-values")
            operations.append({
                "key": key,
                "declaredResponses": declared,
                "existing": sorted(have),
                "existingStatuses": statuses(have),
                "proposed": sorted(propose),
                "proposedStatuses": statuses(propose),
                "new": sorted(str(example) for example in propose if str(example) not in {str(held) for held in have}),
                "gaps": gaps,
            })
    info = contract.get("info") or {}
    return {
        "name": name,
        "title": info.get("title"),
        "version": info.get("version"),
        "contract": f"apis/{name}/openapi.yaml",
        "examplesFile": f"apis/{name}/{name}.examples.yaml",
        "existingFiles": [f"apis/{name}/{path.name}" for path, _ in examples_files(api_dir)],
        "existingExamples": sum(len(examples) for examples in existing.values()),
        "proposal": f"{name}/examples.yaml" if proposal else None,
        "report": f"{name}/report.txt",
        "components": components(contract),
        "operations": operations,
    }


def failures(output):
    path = output / "failures.tsv"
    lines = path.read_text(encoding="utf-8").splitlines() if path.exists() else []
    return [{"api": api, "reason": reason} for api, _, reason in (line.partition("\t") for line in lines if line)]


def foundry(output):
    lines = (output / "foundry.txt").read_text(encoding="utf-8").splitlines() if (output / "foundry.txt").exists() else []
    commit = lines[0] if lines else "unknown"
    return {"commit": commit, "techniques": lines[1].split() if len(lines) > 1 else []}


def summary(manifest):
    tool = manifest["foundry"]
    lines = ["## Level 1: deterministic proposals", "",
             f"API Foundry `{tool['commit']}`, techniques: {', '.join(tool['techniques']) or 'standard'}.", "", "| API | Operations | Existing examples | Proposed examples | New examples | Gaps |", "| --- | --- | --- | --- | --- | --- |"]
    for api in manifest["apis"]:
        proposed = sum(len(op["proposed"]) for op in api["operations"])
        new = sum(len(op["new"]) for op in api["operations"])
        gaps = sum(len(op["gaps"]) for op in api["operations"])
        lines.append(f"| {api['name']} | {len(api['operations'])} | {api['existingExamples']} | {proposed} | {new} | {gaps} |")
    for failure in manifest["failures"]:
        lines.append(f"| {failure['api']} | refused: {failure['reason']} | | | | |")
    return "\n".join(lines) + "\n"


def main(repository, output):
    repository, output = Path(repository), Path(output)
    refused = failures(output)
    apis = []
    for api_dir in sorted(path for path in (repository / "apis").iterdir() if path.is_dir()):
        description = describe(api_dir, output)
        if description is None and not any(failure["api"] == api_dir.name for failure in refused):
            refused.append({"api": api_dir.name, "reason": "openapi.yaml is not an OpenAPI document"})
        if description is not None:
            apis.append(description)
    manifest = {"foundry": foundry(output), "apis": apis, "failures": refused}
    (output / "manifest.json").write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    (output / "summary.md").write_text(summary(manifest), encoding="utf-8")


if __name__ == "__main__":
    main(*sys.argv[1:3])
