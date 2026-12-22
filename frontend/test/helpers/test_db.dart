import 'package:flutter_test/flutter_test.dart';
import 'package:servia/core/database/local/servia_database.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Opens a fresh in-memory SQLite database (FFI), applies the same base
/// schema + asset migrations + seed as the app and attaches it to the
/// [ServiaDatabase] singleton used by providers and repositories.
///
/// Pass [forWidgets] = true inside `testWidgets` so database calls run on the
/// same isolate as the test (required by `sqflite_common_ffi` under FakeAsync).
Future<ServiaDatabase> openTestDatabase({bool forWidgets = false}) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  final factory = forWidgets ? databaseFactoryFfiNoIsolate : databaseFactoryFfi;
  databaseFactory = factory;
  final raw = await factory.openDatabase(
    inMemoryDatabasePath,
    options: OpenDatabaseOptions(singleInstance: false),
  );
  await raw.execute('PRAGMA foreign_keys = ON');
  final db = ServiaDatabase.instance;
  await db.attachTestDatabase(raw);
  return db;
}

Future<int> registerAndLogin(
  ServiaDatabase db, {
  required String name,
  required String phone,
  required String role,
  String? username,
  String? email,
  String password = 'secret123',
}) async {
  final err = await db.createAccount(
    fullName: name,
    phone: phone,
    email: email ?? '$phone@servia.test',
    password: password,
    role: role,
    username: username ?? phone,
  );
  if (err != null) throw StateError('createAccount failed: $err');
  final row = await db.login(phone: phone, password: password);
  if (row == null) throw StateError('login failed for $phone');
  return (row['id'] as num).toInt();
}

/// Registers an admin, a provider (approved + online) and a customer.
class TestActors {
  final int adminId;
  final int providerId;
  final int customerId;
  const TestActors({
    required this.adminId,
    required this.providerId,
    required this.customerId,
  });
}

Future<TestActors> seedActors(ServiaDatabase db) async {
  final adminId = await registerAndLogin(db,
      name: 'Root Admin', phone: '9000000001', role: 'admin', username: 'root');
  final providerId = await registerAndLogin(db,
      name: 'Pro Provider',
      phone: '9000000002',
      role: 'provider',
      username: 'proprovider');
  final customerId = await registerAndLogin(db,
      name: 'Cara Customer',
      phone: '9000000003',
      role: 'customer',
      username: 'cara');
  await db.setProviderVerification(
    userId: providerId,
    status: 'APPROVED',
    note: 'Verified in test',
    adminUserId: adminId,
  );
  await db.setProviderOnline(providerId, true);
  return TestActors(
    adminId: adminId,
    providerId: providerId,
    customerId: customerId,
  );
}

Future<String> createTestBooking(
  ServiaDatabase db, {
  int? customerUserId,
  String customerName = 'Cara Customer',
  String customerPhone = '9000000003',
  String serviceId = 'svc-ac',
  String serviceName = 'AC Deep Cleaning & Service',
  String categoryName = 'AC & Appliances',
  double price = 599,
  double discount = 50,
  String paymentMethod = 'Cash on Service',
}) async {
  final quote = discount > 0
      ? BookingQuoteLite.calculate(price: price, discount: discount)
      : BookingQuoteLite.calculate(price: price);
  return db.createBookingV2(
    customerUserId: customerUserId,
    customerName: customerName,
    customerPhone: customerPhone,
    serviceId: serviceId,
    serviceName: serviceName,
    categoryName: categoryName,
    price: price,
    discountAmount: quote.discount,
    taxAmount: quote.tax,
    totalAmount: quote.total,
    addressText: '12 Test Street, Gurgaon',
    scheduledDate: '2099-01-01',
    scheduledSlot: '09:00 AM - 10:00 AM',
    paymentMethod: paymentMethod,
  );
}

/// Mirrors `BookingQuote` (18% tax on price minus discount) for test fixtures.
class BookingQuoteLite {
  static ({double discount, double tax, double total}) calculate({
    required double price,
    double discount = 0,
  }) {
    final d = discount > price ? price : discount;
    final taxable = price - d;
    final tax = taxable * 0.18;
    return (discount: d, tax: tax, total: taxable + tax);
  }
}
