import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// The service said no. [message] is written for people.
class Refusal implements Exception {
  const Refusal(this.message);
  final String message;
}

class NotRunning implements Exception {
  const NotRunning();
}

/// Carries requests to the service on this computer. Phones have no way to use it.
abstract class Channel {
  /// Gives each answer as it comes. Throws [Refusal] or [NotRunning].
  Stream<Map<String, dynamic>> call(String cmd, {String arg, Object? body});
}

extension Asking on Channel {
  /// For requests with one answer, or none.
  Future<dynamic> ask(String cmd, {String arg = '', Object? body}) async {
    dynamic data;
    await for (final r in call(cmd, arg: arg, body: body)) {
      data = r['data'] ?? data;
    }
    return data;
  }
}

/// The service's control.sock, a file only this user can open.
class SocketChannel implements Channel {
  const SocketChannel(this.path);
  final String path;

  @override
  Stream<Map<String, dynamic>> call(
    String cmd, {
    String arg = '',
    Object? body,
  }) async* {
    final Socket s;
    try {
      s = await Socket.connect(
        InternetAddress(path, type: InternetAddressType.unix),
        0,
        timeout: const Duration(seconds: 3),
      );
    } on SocketException {
      throw const NotRunning();
    }
    try {
      s.write('${jsonEncode({'cmd': cmd, 'arg': arg, 'body': ?body})}\n');
      final lines = s
          .cast<List<int>>()
          .transform(utf8.decoder)
          .transform(const LineSplitter());
      await for (final line in lines) {
        final r = jsonDecode(line) as Map<String, dynamic>;
        final error = r['error'] as String? ?? '';
        if (error.isNotEmpty) {
          throw Refusal(error[0].toUpperCase() + error.substring(1));
        }
        if (r['done'] == true) return;
        yield r;
      }
      throw const NotRunning(); // it stopped before it answered
    } on SocketException {
      throw const NotRunning();
    } finally {
      s.destroy();
    }
  }
}
