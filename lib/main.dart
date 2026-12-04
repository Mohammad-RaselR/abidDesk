import 'package:flutter/material.dart';

import 'app.dart';
import 'services/sample_data_service.dart';
import 'services/storage_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final storage = StorageService();
  await storage.init();
  await SampleDataService.seedIfFirstLaunch(storage);

  runApp(AbidDeskApp(storageService: storage));
}
