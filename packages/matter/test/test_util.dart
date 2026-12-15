import 'dart:async';
import 'dart:typed_data';

/// 反复调用 [probe]，直到它返回 true 或超时。
Future<bool> until(
  FutureOr<bool> Function() probe, {
  Duration timeout = const Duration(seconds: 10),
  Duration interval = const Duration(milliseconds: 20),
}) async {
  final watch = Stopwatch()..start();
  while (true) {
    if (await probe()) return true;
    if (watch.elapsed >= timeout) return false;
    await Future<void>.delayed(interval);
  }
}

/// 十六进制字符串转字节。
Uint8List unhex(String text) {
  final out = Uint8List(text.length ~/ 2);
  for (var i = 0; i < out.length; i++) {
    out[i] = int.parse(text.substring(i * 2, i * 2 + 2), radix: 16);
  }
  return out;
}
