import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:app_quanly_giaidau/core/di/di.dart';
import 'package:app_quanly_giaidau/core/utils/json_parser.dart';

class CategoryModel {
  final String id;
  final String name;
  final String slug;
  final String description;
  final bool isActive;

  CategoryModel({
    required this.id,
    required this.name,
    required this.slug,
    required this.description,
    required this.isActive,
  });

  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    return CategoryModel(
      id: JsonParser.parseString(json['id']) ?? '',
      name: JsonParser.parseString(json['name']) ?? '',
      slug: JsonParser.parseString(json['slug']) ?? '',
      description: JsonParser.parseString(json['description']) ?? '',
      isActive: json['isActive'] == true || json['is_active'] == true,
    );
  }
}

final categoriesProvider = FutureProvider<List<CategoryModel>>((ref) async {
  final dio = ref.read(dioProvider);
  final response = await dio.get('/categories');
  final raw = response.data;
  // NestJS standard transform payload: { data: [...] } or direct list
  final data = raw is Map ? raw['data'] : raw;
  final dataList = data is List ? data : const <dynamic>[];
  return dataList
      .whereType<Map<String, dynamic>>()
      .map(CategoryModel.fromJson)
      .where((category) => category.isActive)
      .toList(growable: false);
});
