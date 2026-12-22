import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();

  static Database? _database;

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
      version: 1,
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
            endTime TEXT
          )
        ''');
      },
    );
  }

  Future<int> saveJourney(Map<String, dynamic> journey) async {
    final db = await database;

    return await db.insert(
      'journeys',
      journey,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Map<String, dynamic>>> getJourneys() async {
    final db = await database;

    return await db.query('journeys', orderBy: 'id DESC');
  }

  Future<int> deleteJourney(int id) async {
    final db = await database;

    return await db.delete('journeys', where: 'id = ?', whereArgs: [id]);
  }
}
