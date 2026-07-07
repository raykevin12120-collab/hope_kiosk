import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';

void main() {
  const pin = '591789';
  final random = Random(pin.hashCode);
  final saltBytes = List<int>.generate(16, (_) => random.nextInt(256));
  final salt = base64.encode(saltBytes);
  final bytes = utf8.encode('$salt:$pin');
  final digest = sha256.convert(bytes);
  print('PIN: $pin -> ${digest.toString()}');
}
