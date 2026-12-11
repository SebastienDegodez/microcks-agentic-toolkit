"""A stand-in for the Azure Repos pull request API. It keeps the pull requests it creates, active, with their labels,
and records every request that changes one (method, path, authorization and body), one JSON line each.

    python3 azure-repos.py <port> <record file>
"""
import json
import sys
from http.server import BaseHTTPRequestHandler, HTTPServer
from urllib.parse import parse_qs, unquote, urlparse

PULL_REQUESTS = []


class AzureRepos(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def answer(self, status, body):
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.end_headers()
        if status != 204:
            self.wfile.write(json.dumps(body).encode())

    def record(self):
        length = int(self.headers.get("Content-Length") or 0)
        request = json.loads(self.rfile.read(length)) if length else {}
        request["method"] = self.command
        request["path"] = self.path
        request["authorization"] = self.headers.get("Authorization")
        with open(sys.argv[2], "a", encoding="utf-8") as record:
            record.write(json.dumps(request) + "\n")
        return request

    def pull_request(self):
        """The pull request a path names, `.../pullrequests/<id>[/labels[/<name>]]`, and the rest of its path."""
        parts = urlparse(self.path).path.split("/pullrequests/")[1].split("/")
        return PULL_REQUESTS[int(parts[0]) - 1], [unquote(part) for part in parts[1:]]

    def do_GET(self):
        if self.path == "/":
            self.answer(200, {})
            return
        source = parse_qs(urlparse(self.path).query).get("searchCriteria.sourceRefName", [None])[0]
        active = [pr for pr in PULL_REQUESTS if pr["sourceRefName"] == source]
        self.answer(200, {"count": len(active), "value": active})

    def do_POST(self):
        request = self.record()
        if "/pullrequests/" in self.path:
            pull_request, _ = self.pull_request()
            pull_request["labels"].append({"name": request["name"]})
            self.answer(200, {"name": request["name"]})
            return
        request["pullRequestId"] = len(PULL_REQUESTS) + 1
        PULL_REQUESTS.append(request)
        self.answer(201, {"pullRequestId": request["pullRequestId"]})

    def do_PATCH(self):
        request = self.record()
        pull_request, _ = self.pull_request()
        pull_request.update({key: request[key] for key in ("title", "description") if key in request})
        self.answer(200, {"pullRequestId": pull_request["pullRequestId"]})

    def do_DELETE(self):
        self.record()
        pull_request, rest = self.pull_request()
        labels = [label for label in pull_request["labels"] if label["name"] != rest[-1]]
        if len(labels) == len(pull_request["labels"]):
            self.answer(404, {"message": "no such label"})
            return
        pull_request["labels"] = labels
        self.answer(204, None)


HTTPServer(("127.0.0.1", int(sys.argv[1])), AzureRepos).serve_forever()
