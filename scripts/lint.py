"""Gathers the lint of a contracts repository: the Spectral report of each contract (errors are problems, warnings
are reported only), and the validation of each APIExamples and APIMetadata file against the Microcks v1alpha1 schema.

    python3 lint.py <repository> <spectral reports> <schemas> <output> [<api>]
"""
import json
import sys
from pathlib import Path

import jsonschema
import yaml

SCHEMAS = {"APIExamples": "APIExamples-v1alpha1-schema.json", "APIMetadata": "APIMetadata-v1alpha1-schema.json"}


def without_local_ids(node):
    """The Microcks schemas give sub-schemas `$id: "#/properties/…"`, which draft 2020-12 reads as new base URIs."""
    if isinstance(node, dict):
        return {key: without_local_ids(value) for key, value in node.items()
                if not (key == "$id" and isinstance(value, str) and value.startswith("#"))}
    if isinstance(node, list):
        return [without_local_ids(value) for value in node]
    return node


def validators(schemas):
    return {kind: jsonschema.Draft202012Validator(without_local_ids(json.loads((schemas / name).read_text(encoding="utf-8"))))
            for kind, name in SCHEMAS.items()}


def contract_findings(api, reports, severity):
    """Spectral severities: 0 error, 1 warning."""
    report = json.loads((reports / f"{api}.json").read_text(encoding="utf-8") or "[]")
    return [{"file": f"apis/{api}/openapi.yaml", "rule": item.get("code"),
             "message": f"{item.get('code')}: {item.get('message')}" + (f" at {'.'.join(map(str, item['path']))}" if item.get("path") else "")}
            for item in report if item.get("severity", 0) == severity]


def file_problems(api_dir, checks):
    problems = []
    dispatchers = {}
    for path in sorted(api_dir.glob("*.yaml")):
        if path.name == "openapi.yaml":
            continue
        relative = f"apis/{api_dir.name}/{path.name}"
        try:
            document = yaml.safe_load(path.read_text(encoding="utf-8"))
        except yaml.YAMLError as error:
            problems.append({"file": relative, "rule": "yaml", "message": f"not YAML: {error}"})
            continue
        kind = document.get("kind") if isinstance(document, dict) else None
        if kind not in checks:
            continue
        for error in checks[kind].iter_errors(document):
            where = "/".join(map(str, error.absolute_path)) or "document"
            problems.append({"file": relative, "rule": f"microcks-{kind}", "message": f"{where}: {error.message}"})
        if kind == "APIMetadata":
            for operation, settings in (document.get("operations") or {}).items():
                if isinstance(settings, dict) and "dispatcher" in settings:
                    dispatchers.setdefault(operation, []).append(relative)
    # Microcks keeps the dispatcher of the APIMetadata imported last: two files that set one operation's dispatcher
    # give a mock that depends on the import order.
    for operation, files in dispatchers.items():
        for relative in files if len(files) > 1 else []:
            others = ", ".join(other for other in files if other != relative)
            problems.append({"file": relative, "rule": "microcks-APIMetadata",
                             "message": f"{operation}: its dispatcher is also set by {others}; set it in one file"})
    return problems


def main(repository, reports, schemas, output, only=""):
    repository, reports, output = Path(repository), Path(reports), Path(output)
    checks = validators(Path(schemas))
    apis = []
    for api_dir in sorted(path for path in (repository / "apis").iterdir() if path.is_dir()):
        if only and api_dir.name != only or not (api_dir / "openapi.yaml").exists():
            continue
        problems = contract_findings(api_dir.name, reports, 0) + file_problems(api_dir, checks)
        warnings = contract_findings(api_dir.name, reports, 1)
        apis.append({"name": api_dir.name, "success": not problems, "problems": problems, "warnings": warnings})
    (output / "lint.json").write_text(json.dumps({"apis": apis}, indent=2) + "\n", encoding="utf-8")
    lines = ["## Lint", "", "| API | Result | Problems | Warnings |", "| --- | --- | --- | --- |"]
    for api in apis:
        found = "<br>".join(f"`{problem['file']}` {problem['message']}" for problem in api["problems"])
        warned = "<br>".join(warning["message"] for warning in api["warnings"])
        lines.append(f"| {api['name']} | {'passed' if api['success'] else 'failed'} | {found} | {warned} |")
    (output / "lint.md").write_text("\n".join(lines) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main(*sys.argv[1:6])
