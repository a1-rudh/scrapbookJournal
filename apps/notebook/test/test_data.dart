import 'package:notebook/src/app.dart';
import 'package:notebook/src/data/app_data.dart';
import 'package:notebook/src/data/open_data.dart';

/// Empty storage for a test.
AppData emptyData() => memoryData();

/// The app, showing what is in [data].
NotebookApp appWith(AppData data) => NotebookApp(open: () async => data);
