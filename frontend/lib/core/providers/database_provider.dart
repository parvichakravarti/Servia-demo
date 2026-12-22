import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../database/local/servia_database.dart';

/// Application-wide local SQLite database instance.
final dbProvider = Provider<ServiaDatabase>((ref) => ServiaDatabase.instance);
