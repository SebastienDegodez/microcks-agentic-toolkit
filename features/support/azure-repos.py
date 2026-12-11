"""A stand-in for the Azure Repos pull request API: no pull request is open, each one created is recorded.

    python3 azure-repos.py <port> <record file>
"""
import json
import sys
from http.server import BaseHTTPRequestHandler, HTTPServer


class AzureRepos(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def answer(self, status, body):
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.end_headers()
        self.wfile.write(json.dumps(body).encode())

    def do_GET(self):
        self.answer(200, {"count": 0, "value": []})

    def do_POST(self):
        request = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        request["path"] = self.path
        request["authorization"] = self.headers.get("Authorization")
        with open(sys.argv[2], "a", encoding="utf-8") as record:
            record.write(json.dumps(request) + "\n")
        self.answer(201, {"pullRequestId": 1})


HTTPServer(("127.0.0.1", int(sys.argv[1])), AzureRepos).serve_forever()
