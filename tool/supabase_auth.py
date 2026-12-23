#!/usr/bin/env python3
"""Applies and checks the sign-in settings of the hosted Supabase project.

    SUPABASE_PROJECT_REF=… python3 tool/supabase_auth.py apply|check

The settings are in supabase/hosted/auth.json, the mails beside it.
The access token and, for apply, the Resend key are asked for: as arguments or
variables they would stay in the shell's history. MELFI_SUPABASE_API stands in
for the real API in the test.
"""

import getpass
import json
import os
import pathlib
import re
import sys
import urllib.error
import urllib.request
import warnings

HOSTED = pathlib.Path(__file__).resolve().parent.parent / "supabase" / "hosted"
USAGE = "usage: SUPABASE_PROJECT_REF=… tool/supabase_auth.py apply|check"


def settings():
    wanted = json.loads((HOSTED / "auth.json").read_text(encoding="utf-8"))
    mail = (HOSTED / "code.html").read_text(encoding="utf-8")
    # New and known addresses get the same mail.
    for kind in ("confirmation", "magic_link"):
        wanted[f"mailer_templates_{kind}_content"] = mail
    # Anyone can make Supabase send these two to any address, but the app never
    # does. With Supabase's own text, one click on the link would move a
    # stranger's account, still open on their side, to the reader's address.
    unused = (HOSTED / "unused.html").read_text(encoding="utf-8")
    for kind in ("email_change", "recovery"):
        wanted[f"mailer_templates_{kind}_content"] = unused
    return wanted


def ask(name):
    with warnings.catch_warnings():
        # Without a terminal getpass would show what is typed. Stop instead.
        warnings.simplefilter("error", getpass.GetPassWarning)
        try:
            secret = getpass.getpass(f"{name}: ").strip()
        except (getpass.GetPassWarning, EOFError):
            sys.exit(f"Run this in a terminal: the {name} is typed there.")
    # http.client would quote a header it cannot send, token and all.
    if not re.fullmatch(r"[!-~]+", secret):
        sys.exit(f"That is not a {name}.")
    return secret


class Api:
    def __init__(self, ref, token):
        base = os.environ.get("MELFI_SUPABASE_API", "https://api.supabase.com")
        self.url = f"{base}/v1/projects/{ref}/config/auth"
        self.token = token
        self.secrets = [token]

    def call(self, method, body=None):
        request = urllib.request.Request(
            self.url,
            data=None if body is None else json.dumps(body).encode(),
            method=method,
            headers={
                "Authorization": f"Bearer {self.token}",
                "Content-Type": "application/json",
                # The API's front door turns urllib's own name away.
                "User-Agent": "melfi-supabase-auth",
            },
        )
        try:
            with urllib.request.urlopen(request, timeout=30) as response:
                return json.load(response)
        except urllib.error.HTTPError as error:
            sys.exit(self.refusal(method, error))
        except OSError as error:
            # Also a connection that breaks or times out before the answer.
            reason = getattr(error, "reason", None) or type(error).__name__
            sys.exit(f"{method} got no answer from the API: {reason}")

    def refusal(self, method, error):
        """The status and the API's message, nothing of what was sent."""
        try:
            message = str(json.load(error)["message"])
        except (ValueError, KeyError, TypeError):
            message = ""
        for secret in self.secrets:
            message = message.replace(secret, "***")
        return f"{method} refused: {error.code} {message}".rstrip()


def apply(api, wanted):
    key = ask("Resend API key")
    api.secrets.append(key)
    sender = {k: v for k, v in wanted.items() if k.startswith("smtp_")}
    # The sender goes first: on the free plan the templates cannot be changed
    # while the built-in one sends the mail.
    api.call("PATCH", {**sender, "smtp_pass": key})
    try:
        api.call("PATCH", {k: v for k, v in wanted.items() if k not in sender})
    except SystemExit as stop:
        # Without our template the mail has a link in place of the code.
        sys.exit(f"{stop}\nOnly the sender was changed. Nobody can sign in until apply works.")


def check(api, wanted):
    """Names the settings that differ. The password is not one of those read."""
    found = api.call("GET")
    differing = [name for name, value in wanted.items() if found.get(name) != value]
    if not differing:
        print(f"All {len(wanted)} settings are as in supabase/hosted.")
        return 0
    print("Differs from supabase/hosted:")
    for name in differing:
        print(f"  {name}")
    return 1


def main(args):
    if args not in (["apply"], ["check"]):
        print(USAGE, file=sys.stderr)
        return 2
    ref = os.environ.get("SUPABASE_PROJECT_REF", "")
    if not re.fullmatch("[a-z]{20}", ref):
        sys.exit("SUPABASE_PROJECT_REF must be the project's 20 small letters.")
    wanted = settings()
    api = Api(ref, ask("Supabase access token"))
    if args == ["apply"]:
        apply(api, wanted)
    return check(api, wanted)


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv[1:]))
    except KeyboardInterrupt:
        sys.exit(130)
