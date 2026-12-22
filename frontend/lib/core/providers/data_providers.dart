import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'repository_providers.dart';
import 'session_provider.dart';

final categoriesProvider = FutureProvider.autoDispose((ref) async {
  final list = await ref.watch(catalogRepositoryProvider).categories();
  return list.map((c) => c.toMap()).toList();
});

final activeCategoriesProvider = FutureProvider.autoDispose((ref) async {
  final list =
      await ref.watch(catalogRepositoryProvider).categories(activeOnly: true);
  return list.map((c) => c.toMap()).toList();
});

final servicesProvider = FutureProvider.autoDispose.family<
    List<Map<String, Object?>>,
    ({String? category, String? q, bool activeOnly})>((ref, args) async {
  final list = await ref.watch(catalogRepositoryProvider).services(
      category: args.category, q: args.q, activeOnly: args.activeOnly);
  return list.map((s) => s.toMap()).toList();
});

final myBookingsProvider =
    FutureProvider.autoDispose<List<Map<String, Object?>>>((ref) {
  final s = ref.watch(sessionProvider);
  if (!s.isLoggedIn) return Future.value(<Map<String, Object?>>[]);
  final repo = ref.watch(bookingRepositoryProvider);
  if (s.role == 'customer') {
    return repo.list(customerUserId: s.userId);
  }
  if (s.role == 'provider') {
    return repo.list(providerUserId: s.userId);
  }
  return repo.list();
});

final notificationsProvider =
    FutureProvider.autoDispose<List<Map<String, Object?>>>((ref) {
  final s = ref.watch(sessionProvider);
  if (!s.isLoggedIn) return Future.value(<Map<String, Object?>>[]);
  return ref
      .watch(supportRepositoryProvider)
      .notifications(userId: s.userId, role: s.role);
});

final addressesProvider = FutureProvider.autoDispose((ref) {
  final s = ref.watch(sessionProvider);
  if (s.userId == null) return Future.value(<Map<String, Object?>>[]);
  return ref.watch(catalogRepositoryProvider).addresses(s.userId!);
});

final favoritesProvider = FutureProvider.autoDispose((ref) {
  final s = ref.watch(sessionProvider);
  if (s.userId == null) return Future.value(<Map<String, Object?>>[]);
  return ref.watch(catalogRepositoryProvider).favorites(s.userId!);
});

final adminStatsProvider = FutureProvider.autoDispose(
    (ref) => ref.watch(adminRepositoryProvider).stats());

final ticketsProvider = FutureProvider.autoDispose((ref) {
  final s = ref.watch(sessionProvider);
  if (!s.isLoggedIn) return Future.value(<Map<String, Object?>>[]);
  final repo = ref.watch(supportRepositoryProvider);
  if (s.role == 'admin') return repo.tickets();
  return repo.tickets(userId: s.userId);
});

final allUsersProvider = FutureProvider.autoDispose.family((ref, String role) =>
    ref.watch(adminRepositoryProvider).users(role: role.isEmpty ? null : role));

final couponsProvider = FutureProvider.autoDispose((ref) async {
  final list = await ref.watch(catalogRepositoryProvider).coupons();
  return list.map((c) => c.toMap()).toList();
});

final refundsProvider = FutureProvider.autoDispose(
    (ref) => ref.watch(paymentRepositoryProvider).refunds());

final adminProvidersProvider = FutureProvider.autoDispose(
    (ref) => ref.watch(adminRepositoryProvider).providers());

final auditLogsProvider = FutureProvider.autoDispose(
    (ref) => ref.watch(adminRepositoryProvider).auditLogs());
