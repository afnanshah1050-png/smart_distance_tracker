import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();

  static Database? _database;

  /// Changes whenever a journey is saved or deleted.
  static final ValueNotifier<int> changes = ValueNotifier(0);

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;

    _database = await _initDB('journey_history.db');
    return _database!;
  }

  Future<Database> _initDB(String fileName) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, fileName);

    return await openDatabase(
      path,
      version: 3,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE journeys (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            startLocation TEXT,
            destination TEXT,
            travelMode TEXT,
            outboundDistance REAL,
            returnDistance REAL,
            totalDistance REAL,
            duration INTEGER,
            averageSpeed REAL,
            maxSpeed REAL,
            startTime TEXT,
            endTime TEXT,
            steps INTEGER NOT NULL DEFAULT 0,
            route TEXT
          )
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute(
            'ALTER TABLE journeys ADD COLUMN steps INTEGER NOT NULL DEFAULT 0',
          );
        }
        if (oldVersion < 3) {
          await db.execute('ALTER TABLE journeys ADD COLUMN route TEXT');
        }
      },
    );
  }

  Future<int> saveJourney(Map<String, dynamic> journey) async {
    final db = await database;

    final id = await db.insert(
      'journeys',
      journey,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    changes.value++;
    return id;
  }

  Future<List<Map<String, dynamic>>> getJourneys() async {
    final db = await database;

    return await db.query('journeys', orderBy: 'id DESC');
  }

  Future<int> deleteJourney(int id) async {
    final db = await database;

    final count = await db.delete('journeys', where: 'id = ?', whereArgs: [id]);
    changes.value++;
    return count;
  }

  /// Total km of journeys started on [day] (yyyy-MM-dd).
  Future<double> distanceForDay(String day) async {
    final db = await database;
    final rows = await db.rawQuery(
      'SELECT SUM(totalDistance) AS km FROM journeys WHERE startTime LIKE ?',
      ['$day%'],
    );
    return (rows.first['km'] as num?)?.toDouble() ?? 0;
  }
}
