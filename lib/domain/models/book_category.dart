/// Immutable domain entity representing a dynamic inventory/investment category.
class BookCategory {
  /// Creates a [BookCategory].
  const BookCategory({
    required this.id,
    required this.name,
    this.description = '',
    this.colorValue = 0xFF1F4E5F,
    required this.createdAt,
  });

  /// Parses a [BookCategory] from JSON.
  factory BookCategory.fromJson(Map<String, dynamic> json) {
    return BookCategory(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      description: json['description'] as String? ?? '',
      colorValue: (json['color_value'] as num?)?.toInt() ?? 0xFF1F4E5F,
      createdAt:
          DateTime.tryParse(json['created_at'] as String? ?? '') ??
          DateTime.now(),
    );
  }

  final String id;
  final String name;
  final String description;
  final int colorValue;
  final DateTime createdAt;

  /// Returns an updated copy of this category.
  BookCategory copyWith({
    String? id,
    String? name,
    String? description,
    int? colorValue,
  }) {
    return BookCategory(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      colorValue: colorValue ?? this.colorValue,
      createdAt: createdAt,
    );
  }

  /// Serializes this category to JSON.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'name': name,
    'description': description,
    'color_value': colorValue,
    'created_at': createdAt.toIso8601String(),
  };

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is BookCategory &&
        other.id == id &&
        other.name == name &&
        other.description == description &&
        other.colorValue == colorValue;
  }

  @override
  int get hashCode => Object.hash(id, name, description, colorValue);
}

/// Starter dynamic categories initialized once for new installations and
/// completely editable or removable by the store owner.
List<BookCategory> buildStarterBookCategories({DateTime? now}) {
  final stamp = now ?? DateTime(2026, 1, 1);
  return [
    BookCategory(
      id: 'old_combine_invested',
      name: 'Old Combined Invested Books',
      description: 'Previous cycle shared / combined investment inventory',
      colorValue: 0xFF1F4E5F,
      createdAt: stamp,
    ),
    BookCategory(
      id: 'old_personal_invested',
      name: 'Old Personal Invested Books',
      description: 'Previous cycle personal investment stock',
      colorValue: 0xFF7C3AED,
      createdAt: stamp,
    ),
    BookCategory(
      id: 'this_year_personal_invested',
      name: 'This Year Personal Invested Books',
      description: 'Current year personal investment purchases',
      colorValue: 0xFF0D9488,
      createdAt: stamp,
    ),
    BookCategory(
      id: 'this_year_combined_invested',
      name: 'This Year Combined Invested Books',
      description: 'Current year combined / shared investment stock',
      colorValue: 0xFFB45309,
      createdAt: stamp,
    ),
  ];
}
