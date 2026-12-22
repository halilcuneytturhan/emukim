import 'dart:async';

import 'package:emukim/widgets/faces.dart';

/// Sonsuz hareketler pumpAndSettle'ı bitirmez; testlerde kapalı.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  Motion.enabled = false;
  await testMain();
}
