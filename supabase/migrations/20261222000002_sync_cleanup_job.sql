-- Runs sync_cleanup every night. On its own, because pg_cron is part of
-- Supabase and not of the plain Postgres that tool/test_server.sh starts.
create extension if not exists pg_cron with schema pg_catalog;

select cron.schedule('sync-cleanup', '17 3 * * *', 'select public.sync_cleanup()');
