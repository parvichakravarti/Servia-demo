import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import 'app/servia_app.dart';
import 'core/database/local/servia_database.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    // Configure SQLite for Flutter Web.
    if (kIsWeb) {
      databaseFactory = databaseFactoryFfiWeb;
    }

    // Initialize local SQLite database.
    await ServiaDatabase.instance.database;

    runApp(
      const ProviderScope(
        child: ServiaApp(),
      ),
    );
  } catch (e, stackTrace) {
    debugPrint('Servia initialization error: $e');
    debugPrintStack(stackTrace: stackTrace);

    runApp(
      ProviderScope(
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Servia database initialization failed.\n\n$e',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
