import 'dart:async';
import 'dart:convert';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:melfi/data/sync/supabase_client.dart';

final _url = Uri.parse('http://server.test/x');

void main() {
  test('an answer comes through as it is', () async {
    final client = PatientClient(
      MockClient((request) async {
        expect(request.body, 'soru');
        return http.Response.bytes(
          utf8.encode('yanıt'),
          418,
          headers: {'x-of': 'server'},
          request: request,
        );
      }),
    );
    final answer = await client.post(_url, body: 'soru');
    expect(answer.statusCode, 418);
    expect(utf8.decode(answer.bodyBytes), 'yanıt');
    expect(answer.headers, {'x-of': 'server'});
    expect(answer.request?.url, _url);
  });

  for (final (name, answer) in [
    ('no answer', Completer<http.StreamedResponse>().future),
    (
      'an answer that stops in the middle',
      Future.value(
        http.StreamedResponse(StreamController<List<int>>().stream, 200),
      ),
    ),
  ]) {
    test('$name ends as no connection', () {
      fakeAsync((async) {
        Object? error;
        PatientClient(MockClient.streaming((_, _) => answer))
            .get(_url)
            .then<void>((_) {}, onError: (Object e) => error = e);
        async.elapse(const Duration(seconds: 14));
        expect(error, isNull);
        async.elapse(const Duration(seconds: 1));
        expect(error, isA<http.ClientException>());
        expect(async.pendingTimers, isEmpty);
      });
    });
  }
}
