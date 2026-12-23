#!/usr/bin/env python3
"""Tests for supabase_auth.py, with a server on this machine in place of the
Management API.

    python3 tool/test_supabase_auth.py
"""

import contextlib
import getpass
import importlib.util
import io
import json
import os
import pathlib
import sys
import threading
import unittest
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from unittest import mock

sys.dont_write_bytecode = True

ROOT = pathlib.Path(__file__).resolve().parent.parent
REF = "abcdefghijklmnopqrst"
PATH = f"/v1/projects/{REF}/config/auth"
TOKEN = "sbp_test-access-token"
KEY = "re_test-resend-key"

SMTP = {
    "smtp_host": "smtp.resend.com",
    "smtp_port": "465",
    "smtp_user": "resend",
    "smtp_admin_email": "kod@mail.melfi.melik.dev",
    "smtp_sender_name": "Melfi",
    "smtp_max_frequency": 60,
}
REST = {
    "external_email_enabled": True,
    "disable_signup": False,
    "external_anonymous_users_enabled": False,
    "mailer_autoconfirm": False,
    "mailer_secure_email_change_enabled": True,
    "mailer_otp_length": 6,
    "mailer_otp_exp": 600,
    "site_url": "https://app.melfi.melik.dev",
    "rate_limit_email_sent": 30,
    "mailer_subjects_confirmation": "Melfi: {{ .Token }}",
    "mailer_subjects_magic_link": "Melfi: {{ .Token }}",
    "mailer_subjects_email_change": "Melfi",
    "mailer_subjects_recovery": "Melfi",
}
TEMPLATES = (
    "mailer_templates_confirmation_content",
    "mailer_templates_magic_link_content",
)


UNUSED = (
    "mailer_templates_email_change_content",
    "mailer_templates_recovery_content",
)


def template(name="code"):
    return (ROOT / f"supabase/hosted/{name}.html").read_text(encoding="utf-8")


def script():
    spec = importlib.util.spec_from_file_location(
        "supabase_auth", ROOT / "tool/supabase_auth.py"
    )
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


class Api(BaseHTTPRequestHandler):
    """Keeps what is sent and gives it back, as the real one does."""

    def log_message(self, *args):
        pass

    def reply(self, status, body):
        data = json.dumps(body).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def take(self):
        length = int(self.headers.get("Content-Length", 0))
        body = json.loads(self.rfile.read(length)) if length else None
        self.server.requests.append(
            (self.command, self.path, self.headers.get("Authorization"), body)
        )
        return body

    def do_PATCH(self):
        body = self.take()
        if self.server.refusal:
            self.reply(*self.server.refusal)
            return
        self.server.settings.update(body)
        self.reply(200, self.server.settings)

    def do_GET(self):
        self.take()
        if self.server.refusal:
            self.reply(*self.server.refusal)
            return
        self.reply(200, self.server.settings)


class SupabaseAuthTest(unittest.TestCase):
    def setUp(self):
        self.server = ThreadingHTTPServer(("127.0.0.1", 0), Api)
        self.server.requests = []
        self.server.settings = {}
        self.server.refusal = None
        threading.Thread(target=self.server.serve_forever, daemon=True).start()
        self.addCleanup(self.server.server_close)
        self.addCleanup(self.server.shutdown)
        self.asked = []
        self.token = TOKEN

    def ask(self, prompt="", stream=None):
        self.asked.append(prompt)
        return KEY if "Resend" in prompt else self.token

    def run_script(self, *args, ref=REF):
        """The exit status and all the output, which never holds a secret."""
        env = {
            "SUPABASE_PROJECT_REF": ref,
            "MELFI_SUPABASE_API": f"http://127.0.0.1:{self.server.server_port}",
            "no_proxy": "*",
        }
        out = io.StringIO()
        with mock.patch.dict(os.environ, env), mock.patch.object(
            getpass, "getpass", self.ask
        ), contextlib.redirect_stdout(out), contextlib.redirect_stderr(out):
            try:
                status = script().main(list(args))
            except SystemExit as stop:
                status = stop.code
                if isinstance(status, str):
                    print(status, file=sys.stderr)
                    status = 1
        output = out.getvalue()
        self.assertNotIn(TOKEN, output)
        self.assertNotIn(KEY, output)
        return status, output

    def test_apply_sends_the_sender_first_then_the_rest(self):
        status, output = self.run_script("apply")
        self.assertEqual(status, 0, output)
        self.assertEqual(
            [(method, path) for method, path, _, _ in self.server.requests],
            [("PATCH", PATH), ("PATCH", PATH), ("GET", PATH)],
        )
        for _, _, authorization, _ in self.server.requests:
            self.assertEqual(authorization, f"Bearer {TOKEN}")
        first, second = (body for _, _, _, body in self.server.requests[:2])
        self.assertEqual(first, {**SMTP, "smtp_pass": KEY})
        self.assertEqual(
            second,
            {
                **REST,
                **{name: template() for name in TEMPLATES},
                **{name: template("unused") for name in UNUSED},
            },
        )

    def test_the_template_has_the_code_once_and_nothing_to_follow(self):
        html = template()
        self.assertEqual(html.count("{{ .Token }}"), 1)
        self.assertEqual(html.count("{{"), 1)
        for unwanted in ("<a ", "<img", "http:", "https:", "url("):
            self.assertNotIn(unwanted, html.lower())

    def test_the_mails_the_app_never_asks_for_hold_nothing_to_use(self):
        html = template("unused")
        for unwanted in ("{{", "<a ", "<img", "http:", "https:", "url("):
            self.assertNotIn(unwanted, html.lower())

    def test_a_refusal_of_the_first_request_stops_the_second(self):
        self.server.refusal = (403, {"message": "Forbidden action", "x": "hidden"})
        status, output = self.run_script("apply")
        self.assertEqual(status, 1)
        self.assertEqual(len(self.server.requests), 1)
        self.assertIn("403", output)
        self.assertIn("Forbidden action", output)
        self.assertNotIn("hidden", output)

    def test_a_refusal_of_the_second_request_says_what_that_means(self):
        real = Api.do_PATCH

        def second_fails(api):
            if len(api.server.requests) == 1:
                api.server.refusal = (400, {"message": "No"})
            real(api)

        with mock.patch.object(Api, "do_PATCH", second_fails):
            status, output = self.run_script("apply")
        self.assertEqual(status, 1)
        self.assertIn("400 No", output)
        self.assertIn("Only the sender was changed", output)

    def test_a_connection_that_breaks_is_one_line(self):
        def breaks(api):
            api.take()
            api.close_connection = True

        with mock.patch.object(Api, "do_GET", breaks):
            status, output = self.run_script("check")
        self.assertEqual(status, 1)
        self.assertEqual(len(output.strip().splitlines()), 1, output)

    def test_a_secret_the_api_repeats_is_not_printed(self):
        self.server.refusal = (400, {"message": f"bad {KEY} from {TOKEN}"})
        status, output = self.run_script("apply")
        self.assertEqual(status, 1)
        self.assertIn("400", output)

    def test_check_asks_for_the_token_alone_and_passes(self):
        self.run_script("apply")
        self.server.requests.clear()
        self.asked.clear()
        status, output = self.run_script("check")
        self.assertEqual(status, 0, output)
        self.assertEqual(len(self.asked), 1)
        self.assertEqual([r[0] for r in self.server.requests], ["GET"])

    def test_check_names_a_setting_changed_by_hand(self):
        self.run_script("apply")
        self.server.settings["mailer_otp_exp"] = 3600
        self.server.settings["smtp_pass"] = "a-hash-of-it"
        status, output = self.run_script("check")
        self.assertEqual(status, 1)
        self.assertIn("mailer_otp_exp", output)
        self.assertNotIn("smtp_", output)
        self.assertNotIn("a-hash-of-it", output)

    def test_a_project_ref_of_the_wrong_shape_stops_before_anything(self):
        for ref in ("", "short", REF.upper(), REF + "a", "abcdefghij/lmnopqrst"):
            status, output = self.run_script("apply", ref=ref)
            self.assertEqual(status, 1, ref)
            self.assertEqual(len(output.strip().splitlines()), 1, output)
            self.assertIn("SUPABASE_PROJECT_REF", output)
        self.assertEqual(self.asked, [])
        self.assertEqual(self.server.requests, [])

    def test_a_token_that_cannot_be_a_header_is_not_sent(self):
        for token in ("", "two\nlines", "sbp_şifre"):
            self.token = token
            status, output = self.run_script("check")
            self.assertEqual(status, 1)
            if token:
                self.assertNotIn(token, output)
        self.assertEqual(self.server.requests, [])


if __name__ == "__main__":
    unittest.main()
