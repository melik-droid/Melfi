/// Where accounts live. A build is told with
/// `--dart-define=SUPABASE_URL=… --dart-define=SUPABASE_KEY=…`; one that is
/// not, such as a fork's, has no sync.
library;

const _url = String.fromEnvironment('SUPABASE_URL');
const _key = String.fromEnvironment('SUPABASE_KEY');

/// The project's address and publishable key, or null.
const ({String url, String key})? syncConfig = _url == '' || _key == ''
    ? null
    : (url: _url, key: _key);
