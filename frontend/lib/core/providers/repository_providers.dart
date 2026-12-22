import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../repositories/admin_repository.dart';
import '../repositories/auth_repository.dart';
import '../repositories/benefits_repository.dart';
import '../repositories/booking_repository.dart';
import '../repositories/catalog_repository.dart';
import '../repositories/payment_repository.dart';
import '../repositories/support_repository.dart';
import 'database_provider.dart';

/// Dependency-injection entry points for the data layer. Widgets and
/// providers depend on these interfaces rather than the database singleton,
/// so implementations can be swapped in tests.
final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => SqliteAuthRepository(ref.watch(dbProvider)),
);

final catalogRepositoryProvider = Provider<CatalogRepository>(
  (ref) => SqliteCatalogRepository(ref.watch(dbProvider)),
);

final bookingRepositoryProvider = Provider<BookingRepository>(
  (ref) => SqliteBookingRepository(ref.watch(dbProvider)),
);

final paymentRepositoryProvider = Provider<PaymentRepository>(
  (ref) => SqlitePaymentRepository(ref.watch(dbProvider)),
);

final supportRepositoryProvider = Provider<SupportRepository>(
  (ref) => SqliteSupportRepository(ref.watch(dbProvider)),
);

final adminRepositoryProvider = Provider<AdminRepository>(
  (ref) => SqliteAdminRepository(ref.watch(dbProvider)),
);

final benefitsRepositoryProvider = Provider<BenefitsRepository>(
  (ref) => SqliteBenefitsRepository(ref.watch(dbProvider)),
);
