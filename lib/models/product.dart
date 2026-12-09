import '../core/utils.dart';

/// 제품(빵) 마스터
class Product {
  Product({
    required this.id,
    required this.name,
    required this.sellingPrice,
    this.isActive = true,
    this.category = '빵',
    this.unitLabel = '개',
    this.sortOrder = 0,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  final String id;
  String name;
  int sellingPrice;
  bool isActive;
  String category;
  String unitLabel;
  int sortOrder;
  final DateTime createdAt;

  /// 레시피/원가는 별도 계산되므로 여기서는 판매가만 보관한다.
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'sellingPrice': sellingPrice,
    'isActive': isActive,
    'category': category,
    'unitLabel': unitLabel,
    'sortOrder': sortOrder,
    'createdAt': createdAt.toIso8601String(),
  };

  factory Product.fromJson(Map<String, dynamic> json) => Product(
    id: toStr(json['id'], newId('p_')),
    name: toStr(json['name'], '이름없음'),
    sellingPrice: toInt(json['sellingPrice']),
    isActive: toBool(json['isActive'], true),
    category: toStr(json['category'], '빵'),
    unitLabel: toStr(json['unitLabel'], '개'),
    sortOrder: toInt(json['sortOrder']),
    createdAt: DateTime.tryParse(toStr(json['createdAt'])) ?? DateTime.now(),
  );

  Product copyWith({String? name, int? sellingPrice, bool? isActive}) =>
      Product(
        id: id,
        name: name ?? this.name,
        sellingPrice: sellingPrice ?? this.sellingPrice,
        isActive: isActive ?? this.isActive,
        category: category,
        unitLabel: unitLabel,
        sortOrder: sortOrder,
        createdAt: createdAt,
      );
}
