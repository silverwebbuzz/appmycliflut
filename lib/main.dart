import 'package:flutter/material.dart';

import 'app.dart';
import 'core/push/push_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await PushService.instance.init();   // Android push; never throws
  runApp(EClinicProApp());
}
