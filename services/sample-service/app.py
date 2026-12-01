from http.server import BaseHTTPRequestHandler, HTTPServer
from time import monotonic


STARTED_AT = monotonic()
REQUESTS = 0


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        global REQUESTS
        REQUESTS += 1
        if self.path == "/health":
            self.send_response(200)
            self.end_headers()
            self.wfile.write(b"ok")
        elif self.path == "/metrics":
            body = (
                "# HELP sample_service_requests_total Total HTTP requests.\n"
                "# TYPE sample_service_requests_total counter\n"
                f"sample_service_requests_total {REQUESTS}\n"
                "# HELP sample_service_uptime_seconds Process uptime in seconds.\n"
                "# TYPE sample_service_uptime_seconds gauge\n"
                f"sample_service_uptime_seconds {monotonic() - STARTED_AT:.3f}\n"
            ).encode()
            self.send_response(200)
            self.send_header("Content-Type", "text/plain; version=0.0.4")
            self.end_headers()
            self.wfile.write(body)
        else:
            self.send_response(404)
            self.end_headers()

    def log_message(self, fmt, *args):
        print(fmt % args, flush=True)


if __name__ == "__main__":
    HTTPServer(("0.0.0.0", 8080), Handler).serve_forever()
