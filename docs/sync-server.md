# The sync server

Sync runs on a hosted [Supabase](https://supabase.com) project, and the sign-in codes go out through [Resend](https://resend.com). Both free plans are enough to start with. This page is for setting one up, for Melfi's own server or for a fork's. Nothing here is needed to build the app without sync.

Type passwords and keys only into the terminal or the service's own page. The repository is public.

## Setting it up

1. **Supabase project.** Turn on two-step sign-in for the account first. Region: Central EU (Frankfurt), not the general "Europe". Keep the database password in a password manager.
2. **The tables and functions.** The dry run has to list exactly the files in `supabase/migrations/`.

   ```bash
   npx supabase@3.8.0 login
   npx supabase@3.8.0 link --project-ref <the 20 letters in the project's address>
   npx supabase@3.8.0 db push --remote --dry-run
   npx supabase@3.8.0 db push --remote
   ```

   Then run the SQL tests on the empty project. They leave nothing behind. The address is under Connect > Session pooler.

   ```bash
   read -rs DATABASE_URL && export DATABASE_URL   # paste it, then Enter
   tool/test_server.sh
   unset DATABASE_URL
   ```

3. **Sender.** In Resend, add a domain used for nothing else (`mail.melfi.melik.dev`, region Ireland), let it write the DNS records, and leave click and open tracking off. Make an API key that may only send, and only for that domain. The main domain should have a DMARC record; `v=DMARC1; p=none;` is enough to start.
4. **Sign-in settings and mail.** They are in `supabase/hosted/`; a fork changes the addresses in `auth.json`. See [development.md](development.md#the-hosted-projects-sign-in).

   ```bash
   SUPABASE_PROJECT_REF=<the 20 letters> python3 tool/supabase_auth.py apply
   ```

   By hand, under Authentication > Audit Logs: turn off writing them to the database. They would fill the free space and hold personal data that nobody needs.
5. **Look it over.** Advisors in the dashboard should report no security problem with the `sync_` tables. `select jobname, schedule, active from cron.job;` lists the nightly cleanup, and a day later `cron.job_run_details` shows that it succeeded.
6. **No way in with a password.** Supabase lets anyone sign up with a password for an address that is not theirs. The functions therefore take only sessions that began with a code. The tests cover it; do not relax `private.sync_user()`. For the same reason the mails for changing an address and for a forgotten password hold no link (`supabase/hosted/unused.html`).
7. **Keys for the builds.** Settings > API Keys: the publishable key (`sb_publishable_…`) and the project's address become the GitHub secrets in [releasing.md](releasing.md#secrets). The secret key goes nowhere.

**Who can sign up.** `disable_signup` in `auth.json` is `true` for now: only accounts that exist can sign in. For a new project set it to `false`, apply, sign in once, then set it back. It is `false` for good once sync is open to everyone.

Before a release, sign in once with a real address: a new one, and the same one again.

## Keeping it running

**Paused project.** Supabase pauses a free project that was hardly used for a week, and sends the owner a mail about a week before. "Resume project" in the dashboard brings it back within a year. Meanwhile devices keep working on their own records and say that the account cannot be reached.

**No backups.** The free plan has none to restore from. Every signed-in device holds a full copy: after a loss, signing in again on one of them, and keeping that device's records when asked, fills the account anew.

**Space.** The free plan has 500 MB for all accounts together. One account's records may take 16 MB. Look now and then, and act at 400 MB:

```sql
select pg_size_pretty(pg_database_size(current_database()));
```

**Mail.** Resend's free plan sends 100 a day, and `rate_limit_email_sent` allows 30 an hour for everybody. Above the hourly limit the app asks people to try later; when Resend refuses, it only says that it did not work.

**Another key or address.** Change the GitHub secret and release a new version. Installed apps keep the old key, so disable it only once they are updated.

**A change to the tables or functions.** Always a new migration, tested with `tool/test_server.sh` and pushed as in step 2 before the app that needs it is released. Never `supabase config push`: `supabase/config.toml` belongs to the local stack.

**Stopping sync.** Pausing the project stops it for everybody at once, without a release, and no device loses a record. A release checks the server first, so while it is paused, set the repository variable `SYNC` to `off` (GitHub: Settings > Secrets and variables > Actions > Variables). The next release then has no sync in it. Remove the variable to bring it back.
