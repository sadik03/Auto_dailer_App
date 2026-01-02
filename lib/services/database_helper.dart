import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:auto_dialer_by_sadik/models/contact_model.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('dialer.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path, 
      version: 2, 
      onCreate: _createDB,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('ALTER TABLE contacts ADD COLUMN last_called_at TEXT');
    }
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE lists (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        created_at TEXT NOT NULL,
        total_count INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE contacts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        list_id INTEGER NOT NULL,
        name TEXT,
        phone_number TEXT NOT NULL,
        notes TEXT,
        status TEXT NOT NULL,
        retry_count INTEGER NOT NULL DEFAULT 0,
        last_called_at TEXT,
        FOREIGN KEY (list_id) REFERENCES lists (id) ON DELETE CASCADE
      )
    ''');
  }

  Future<int> createList(ContactListModel list) async {
    final db = await instance.database;
    return await db.insert('lists', list.toMap());
  }

  Future<void> insertContacts(int listId, List<ContactModel> contacts) async {
    final db = await instance.database;
    Batch batch = db.batch();
    for (var contact in contacts) {
      batch.insert('contacts', contact.toMap(listId));
    }
    await batch.commit(noResult: true);
  }

  Future<List<ContactListModel>> getAllLists() async {
    final db = await instance.database;
    final result = await db.query('lists', orderBy: 'created_at DESC');
    return result.map((json) => ContactListModel.fromMap(json)).toList();
  }

  Future<List<ContactModel>> getContactsForList(int listId) async {
    final db = await instance.database;
    final result = await db.query(
      'contacts', 
      where: 'list_id = ?', 
      whereArgs: [listId],
    );
    return result.map((json) => ContactModel.fromMap(json)).toList();
  }

  Future<void> updateContact(ContactModel contact) async {
    final db = await instance.database;
    await db.update(
      'contacts',
      contact.toMap(contact.listId!),
      where: 'id = ?',
      whereArgs: [contact.id],
    );
  }

  // Reporting Methods
  
  // Get counts by status within a date range
  Future<Map<String, int>> getStatsByDateRange(DateTime start, DateTime end) async {
    final db = await instance.database;
    
    
    final result = await db.rawQuery('''
      SELECT status, COUNT(*) as count 
      FROM contacts 
      WHERE last_called_at >= ? AND last_called_at <= ?
      GROUP BY status
    ''', [start.toIso8601String(), end.toIso8601String()]);
    
    Map<String, int> stats = {};
    for (var row in result) {
      stats[row['status'] as String] = row['count'] as int;
    }
    return stats;
  }
  
  Future<List<ContactModel>> getContactsForExport(DateTime? start, DateTime? end) async {
    final db = await instance.database;
    String whereClause = '';
    List<dynamic> args = [];
    
    if (start != null && end != null) {
      whereClause = 'WHERE last_called_at >= ? AND last_called_at <= ?';
      args = [start.toIso8601String(), end.toIso8601String()];
    }
    
    final result = await db.query('contacts', where: whereClause.isEmpty ? null : whereClause, whereArgs: args);
    return result.map((json) => ContactModel.fromMap(json)).toList();
  }

  Future<void> deleteList(int id) async {
    final db = await instance.database;
    await db.delete(
      'lists',
      where: 'id = ?',
      whereArgs: [id],
    );
    //  delete should handle contacts
    await db.delete(
      'contacts',
      where: 'list_id = ?',
      whereArgs: [id],
    );
  }
}
