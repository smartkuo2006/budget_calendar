import 'package:sqflite/sqflite.dart';
import '../core/database/app_database.dart';
import '../models/category_model.dart';

/// 當分類已被歷史帳目參照時，阻擋直接硬刪除的專屬例外
class CategoryInUseException implements Exception {
  const CategoryInUseException(this.usageCount);
  final int usageCount;

  @override
  String toString() => '此分類已有 $usageCount 筆記帳明細使用中，無法直接刪除。';
}

class CategoryRepository {
  const CategoryRepository(this._appDatabase);

  final AppDatabase _appDatabase;

  Future<List<CategoryModel>> getAllCategories() async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      'categories',
      orderBy: 'sort_order ASC, id ASC',
    );
    return rows.map(CategoryModel.fromMap).toList(growable: false);
  }

  Future<List<CategoryModel>> getCategoriesByType(TransactionType type) async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      'categories',
      where: 'type = ?',
      whereArgs: [type.dbValue],
      orderBy: 'sort_order ASC, id ASC',
    );
    return rows.map(CategoryModel.fromMap).toList(growable: false);
  }

  Future<int> insertCategory(CategoryModel category) async {
    final db = await _appDatabase.database;
    return db.insert('categories', category.toMap());
  }

  Future<int> updateCategory(CategoryModel category) async {
    final db = await _appDatabase.database;
    return db.update(
      'categories',
      category.toMap(),
      where: 'id = ?',
      whereArgs: [category.id],
    );
  }

  Future<void> deleteCategory(int categoryId) async {
    final db = await _appDatabase.database;
    final countResult = await db.rawQuery(
      'SELECT COUNT(*) AS cnt FROM transactions WHERE category_id = ?',
      [categoryId],
    );
    final usageCount = Sqflite.firstIntValue(countResult) ?? 0;
    if (usageCount > 0) {
      throw CategoryInUseException(usageCount);
    }
    await db.delete('categories', where: 'id = ?', whereArgs: [categoryId]);
  }

  Future<void> addQuickNote(int categoryId, String quickNote) async {
    final trimmed = quickNote.trim();
    if (trimmed.isEmpty) return;

    final db = await _appDatabase.database;
    final rows = await db.query(
      'categories',
      where: 'id = ?',
      whereArgs: [categoryId],
      limit: 1,
    );
    if (rows.isEmpty) return;

    final category = CategoryModel.fromMap(rows.first);
    if (category.quickNotes.contains(trimmed)) return;

    final updated = category.copyWith(
      quickNotes: [...category.quickNotes, trimmed],
    );
    await updateCategory(updated);
  }

  Future<void> removeQuickNote(int categoryId, String quickNote) async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      'categories',
      where: 'id = ?',
      whereArgs: [categoryId],
      limit: 1,
    );
    if (rows.isEmpty) return;

    final category = CategoryModel.fromMap(rows.first);
    final updated = category.copyWith(
      quickNotes: category.quickNotes.where((n) => n != quickNote).toList(),
    );
    await updateCategory(updated);
  }
}
