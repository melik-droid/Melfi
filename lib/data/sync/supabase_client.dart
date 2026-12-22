/// The connection to Supabase.
library;

import 'package:http/http.dart' as http;
import 'package:supabase/supabase.dart';

/// Shorter than any wait for a call, so that this one ends first and nothing
/// is left hanging behind it.
const _timeout = Duration(seconds: 15);

/// The one client of the app, as `SupabaseAuth` needs it: no renewing by timer,
/// and no PKCE, which is for links. Whoever made [transport] closes it.
SupabaseClient newSupabaseClient(
  String url,
  String key,
  http.Client transport,
) => SupabaseClient(
  url,
  key,
  authOptions: const AuthClientOptions(
    autoRefreshToken: false,
    authFlowType: AuthFlowType.implicit,
  ),
  httpClient: transport,
);

/// Gives up on a request that gets no whole answer in time, as on one that was
/// never connected. Without it, a renewal of the session that hangs would hold
/// up every call after it.
class PatientClient extends http.BaseClient {
  PatientClient([http.Client? inner]) : _inner = inner ?? http.Client();

  final http.Client _inner;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) => _send(request)
      .timeout(
        _timeout,
        onTimeout: () => throw http.ClientException('No answer in time'),
      );

  Future<http.StreamedResponse> _send(http.BaseRequest request) async {
    final answer = await _inner.send(request);
    // The body can hang as well.
    final body = await answer.stream.toBytes();
    return http.StreamedResponse(
      http.ByteStream.fromBytes(body),
      answer.statusCode,
      contentLength: body.length,
      request: answer.request,
      headers: answer.headers,
      isRedirect: answer.isRedirect,
      persistentConnection: answer.persistentConnection,
      reasonPhrase: answer.reasonPhrase,
    );
  }

  @override
  void close() => _inner.close();
}
