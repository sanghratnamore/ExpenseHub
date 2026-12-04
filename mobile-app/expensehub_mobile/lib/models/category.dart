class Category {
  final String id;
  final String name;
  final String? type;

  Category({
    required this.id,
    required this.name,
    this.type,
  });

  factory Category.fromJson(Map<String, dynamic> json) {
    return Category(
      id: json['id']?.toString() ?? '',
      name: json['name'] ?? 'Unnamed',
      type: json['type'] ?? json['categoryType'],
    );
  }

  Map<String, dynamic> toJson() {
  return {
    'id': id,
    'name': name,
    'type': type,
  };
}
}