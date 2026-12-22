double _d(Object? v) => (v as num?)?.toDouble() ?? 0;
int _i(Object? v) => (v as num?)?.toInt() ?? 0;

class ServiceCategory {
  final String id;
  final String name;
  final String description;
  final String icon;
  final bool isActive;
  final int sortOrder;

  const ServiceCategory({
    required this.id,
    required this.name,
    this.description = '',
    this.icon = '',
    this.isActive = true,
    this.sortOrder = 0,
  });

  factory ServiceCategory.fromMap(Map<String, Object?> m) => ServiceCategory(
        id: '${m['id'] ?? ''}',
        name: '${m['name'] ?? ''}',
        description: '${m['description'] ?? ''}',
        icon: '${m['icon'] ?? ''}',
        isActive: _i(m['is_active'] ?? 1) == 1,
        sortOrder: _i(m['sort_order']),
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'description': description,
        'icon': icon,
        'is_active': isActive ? 1 : 0,
        'sort_order': sortOrder,
      };
}

class ServiceItem {
  final String id;
  final String categoryId;
  final String categoryName;
  final String name;
  final String description;
  final double price;
  final int durationMinutes;
  final String warranty;
  final String inclusions;
  final String exclusions;
  final double rating;
  final int reviewCount;
  final String availability;
  final bool isActive;

  const ServiceItem({
    required this.id,
    required this.categoryId,
    required this.categoryName,
    required this.name,
    this.description = '',
    required this.price,
    this.durationMinutes = 0,
    this.warranty = '',
    this.inclusions = '',
    this.exclusions = '',
    this.rating = 0,
    this.reviewCount = 0,
    this.availability = '',
    this.isActive = true,
  });

  List<String> get inclusionList => inclusions
      .split(',')
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();

  factory ServiceItem.fromMap(Map<String, Object?> m) => ServiceItem(
        id: '${m['id'] ?? ''}',
        categoryId: '${m['category_id'] ?? ''}',
        categoryName: '${m['category_name'] ?? ''}',
        name: '${m['name'] ?? ''}',
        description: '${m['description'] ?? ''}',
        price: _d(m['price']),
        durationMinutes: _i(m['duration_minutes']),
        warranty: '${m['warranty'] ?? ''}',
        inclusions: '${m['inclusions'] ?? ''}',
        exclusions: '${m['exclusions'] ?? ''}',
        rating: _d(m['rating']),
        reviewCount: _i(m['review_count']),
        availability: '${m['availability'] ?? ''}',
        isActive: _i(m['is_active'] ?? 1) == 1,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'category_id': categoryId,
        'category_name': categoryName,
        'name': name,
        'description': description,
        'price': price,
        'duration_minutes': durationMinutes,
        'warranty': warranty,
        'inclusions': inclusions,
        'exclusions': exclusions,
        'rating': rating,
        'review_count': reviewCount,
        'availability': availability,
        'is_active': isActive ? 1 : 0,
      };
}
