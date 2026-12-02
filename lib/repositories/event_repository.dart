import '../core/database/app_database.dart';
import '../models/event_model.dart';

class EventRepository {
  const EventRepository(this._appDatabase);

  final AppDatabase _appDatabase;

  Future<List<EventModel>> getEventsByDate(String date) async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      'events',
      where: 'date = ?',
      whereArgs: [date],
      orderBy: 'is_completed ASC, id ASC',
    );
    return rows.map(EventModel.fromMap).toList(growable: false);
  }

  Future<void> toggleEventCompleted(int eventId, bool isCompleted) async {
    final db = await _appDatabase.database;
    await db.update(
      'events',
      {'is_completed': isCompleted ? 1 : 0},
      where: 'id = ?',
      whereArgs: [eventId],
    );
  }

  Future<List<EventModel>> getEventsByMonth(String yearMonth) async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      'events',
      where: 'date LIKE ?',
      whereArgs: ['$yearMonth-%'],
      orderBy: 'date ASC, id ASC',
    );
    return rows.map(EventModel.fromMap).toList(growable: false);
  }

  Future<List<EventModel>> getAllEvents() async {
    final db = await _appDatabase.database;
    final rows = await db.query('events', orderBy: 'date DESC, id DESC');
    return rows.map(EventModel.fromMap).toList(growable: false);
  }

  Future<int> insertEvent(EventModel event) async {
    final db = await _appDatabase.database;
    return db.insert('events', event.toMap());
  }

  Future<int> updateEvent(EventModel event) async {
    final db = await _appDatabase.database;
    return db.update(
      'events',
      event.toMap(),
      where: 'id = ?',
      whereArgs: [event.id],
    );
  }

  /// 刪除當日備忘／活動；已綁定該備忘的帳目會依外鍵 `ON DELETE SET NULL` 自動解除綁定而不遺失
  Future<int> deleteEvent(int eventId) async {
    final db = await _appDatabase.database;
    return db.delete('events', where: 'id = ?', whereArgs: [eventId]);
  }
}
