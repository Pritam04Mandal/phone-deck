import 'dart:io';

import 'package:crypto/crypto.dart';

/// Something answered, but it is not the computer this phone paired with.
class WrongComputer implements Exception {
  const WrongComputer();
}

/// Opens an encrypted WebSocket to [port] on this phone, which the USB cable leads to the computer.
///
/// The computer's certificate is self-signed, so the usual checks cannot pass. Instead, the
/// certificate it used for the handshake must have exactly the paired fingerprint. Nothing is sent
/// before that. `peerCertificate` is compared rather than the one given to `onBadCertificate`,
/// because that callback can receive another certificate from the chain, which would prove nothing.
Future<WebSocket> connectPinned(int port, String fingerprint) async {
  final client = HttpClient();
  client.connectionFactory = (uri, _, _) async {
    final task = await SecureSocket.startConnect(
      InternetAddress.loopbackIPv4,
      port,
      context: SecurityContext(withTrustedRoots: false),
      onBadCertificate: (_) => true,
      supportedProtocols: const ['http/1.1'],
    );
    final checked = task.socket.then((s) {
      final cert = s.peerCertificate;
      if (cert == null || sha256.convert(cert.der).toString() != fingerprint) {
        s.destroy();
        throw const WrongComputer();
      }
      return s;
    });
    return ConnectionTask.fromSocket(checked, task.cancel);
  };
  try {
    final ws = await WebSocket.connect(
      'wss://127.0.0.1:$port/v1',
      customClient: client,
      compression: CompressionOptions.compressionOff,
    ).timeout(const Duration(seconds: 6));
    ws.pingInterval = const Duration(seconds: 5);
    return ws;
  } catch (_) {
    client.close(force: true);
    rethrow;
  }
}
