import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/user_profile.dart';
import '../models/schedule.dart';
import '../models/meal.dart';
import '../models/exercise.dart';
import '../models/water_record.dart';
import '../models/ingredient.dart';

class DatabaseService {
  static Database? _db;

  static Future<Database> get database async {
    _db ??= await _initDB();
    return _db!;
  }

  static Future<Database> _initDB() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'aura.db');

    return openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE user_profile (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            gender TEXT NOT NULL,
            age INTEGER NOT NULL,
            heightCm REAL NOT NULL,
            weightKg REAL NOT NULL,
            goal TEXT NOT NULL,
            activityLevel TEXT NOT NULL,
            createdAt TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE schedule (
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            description TEXT,
            startTime TEXT NOT NULL,
            endTime TEXT NOT NULL,
            category TEXT NOT NULL DEFAULT 'other',
            isRecurring INTEGER NOT NULL DEFAULT 0,
            recurrenceRule TEXT,
            completed INTEGER NOT NULL DEFAULT 0,
            createdAt TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE meals (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            time TEXT NOT NULL,
            mealType TEXT NOT NULL,
            calories REAL NOT NULL,
            proteinGrams REAL NOT NULL DEFAULT 0,
            fatGrams REAL NOT NULL DEFAULT 0,
            carbGrams REAL NOT NULL DEFAULT 0,
            notes TEXT,
            imagePath TEXT,
            createdAt TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE exercises (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            startTime TEXT NOT NULL,
            endTime TEXT NOT NULL,
            type TEXT NOT NULL,
            caloriesBurned REAL NOT NULL,
            notes TEXT,
            setsCompleted INTEGER,
            repsPerSet INTEGER,
            weightKg REAL,
            createdAt TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE water (
            id TEXT PRIMARY KEY,
            time TEXT NOT NULL,
            ml INTEGER NOT NULL,
            createdAt TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE ingredients (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            quantity REAL NOT NULL,
            unit TEXT NOT NULL DEFAULT '克',
            category TEXT NOT NULL DEFAULT '其他',
            addedAt TEXT NOT NULL,
            expiresAt TEXT
          )
        ''');
      },
    );
  }

  // ========== User Profile ==========

  static Future<void> saveProfile(UserProfile profile) async {
    final db = await database;
    await db.insert('user_profile', profile.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static Future<UserProfile?> getProfile() async {
    final db = await database;
    final results = await db.query('user_profile', limit: 1);
    if (results.isEmpty) return null;
    return UserProfile.fromMap(results.first);
  }

  static Future<void> updateWeight(double newWeight) async {
    final db = await database;
    await db.update('user_profile', {'weightKg': newWeight});
  }

  // ========== Schedule ==========

  static Future<void> saveSchedule(ScheduleItem item) async {
    final db = await database;
    await db.insert('schedule', item.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static Future<List<ScheduleItem>> getScheduleForDate(DateTime date) async {
    final db = await database;
    final startOfDay =
        DateTime(date.year, date.month, date.day).toIso8601String();
    final endOfDay =
        DateTime(date.year, date.month, date.day, 23, 59, 59).toIso8601String();

    final results = await db.query(
      'schedule',
      where: 'startTime >= ? AND startTime <= ?',
      whereArgs: [startOfDay, endOfDay],
      orderBy: 'startTime ASC',
    );
    return results.map((m) => ScheduleItem.fromMap(m)).toList();
  }

  static Future<List<ScheduleItem>> getUpcomingSchedule({int limit = 5}) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    final results = await db.query(
      'schedule',
      where: 'startTime >= ? AND completed = 0',
      whereArgs: [now],
      orderBy: 'startTime ASC',
      limit: limit,
    );
    return results.map((m) => ScheduleItem.fromMap(m)).toList();
  }

  static Future<void> toggleScheduleComplete(String id, bool completed) async {
    final db = await database;
    await db.update('schedule', {'completed': completed ? 1 : 0},
        where: 'id = ?', whereArgs: [id]);
  }

  static Future<void> deleteSchedule(String id) async {
    final db = await database;
    await db.delete('schedule', where: 'id = ?', whereArgs: [id]);
  }

  // ========== Meals ==========

  static Future<void> saveMeal(MealRecord meal) async {
    final db = await database;
    await db.insert('meals', meal.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static Future<List<MealRecord>> getMealsForDate(DateTime date) async {
    final db = await database;
    final startOfDay =
        DateTime(date.year, date.month, date.day).toIso8601String();
    final endOfDay =
        DateTime(date.year, date.month, date.day, 23, 59, 59).toIso8601String();

    final results = await db.query(
      'meals',
      where: 'time >= ? AND time <= ?',
      whereArgs: [startOfDay, endOfDay],
      orderBy: 'time ASC',
    );
    return results.map((m) => MealRecord.fromMap(m)).toList();
  }

  static Future<double> getTodayCalories() async {
    final meals = await getMealsForDate(DateTime.now());
    double total = 0;
    for (final m in meals) {
      total += m.calories;
    }
    return total;
  }

  static Future<void> deleteMeal(String id) async {
    final db = await database;
    await db.delete('meals', where: 'id = ?', whereArgs: [id]);
  }

  // ========== Exercises ==========

  static Future<void> saveExercise(ExerciseRecord exercise) async {
    final db = await database;
    await db.insert('exercises', exercise.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static Future<List<ExerciseRecord>> getExercisesForDate(DateTime date) async {
    final db = await database;
    final startOfDay =
        DateTime(date.year, date.month, date.day).toIso8601String();
    final endOfDay =
        DateTime(date.year, date.month, date.day, 23, 59, 59).toIso8601String();

    final results = await db.query(
      'exercises',
      where: 'startTime >= ? AND startTime <= ?',
      whereArgs: [startOfDay, endOfDay],
      orderBy: 'startTime ASC',
    );
    return results.map((m) => ExerciseRecord.fromMap(m)).toList();
  }

  static Future<List<ExerciseRecord>> getExercisesForWeek(
      DateTime weekStart) async {
    final db = await database;
    final weekEnd = weekStart.add(const Duration(days: 7));

    final results = await db.query(
      'exercises',
      where: 'startTime >= ? AND startTime < ?',
      whereArgs: [weekStart.toIso8601String(), weekEnd.toIso8601String()],
      orderBy: 'startTime ASC',
    );
    return results.map((m) => ExerciseRecord.fromMap(m)).toList();
  }

  static Future<void> deleteExercise(String id) async {
    final db = await database;
    await db.delete('exercises', where: 'id = ?', whereArgs: [id]);
  }

  // ========== Water ==========

  static Future<void> saveWater(WaterRecord record) async {
    final db = await database;
    await db.insert('water', record.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static Future<List<WaterRecord>> getWaterForDate(DateTime date) async {
    final db = await database;
    final startOfDay =
        DateTime(date.year, date.month, date.day).toIso8601String();
    final endOfDay =
        DateTime(date.year, date.month, date.day, 23, 59, 59).toIso8601String();

    final results = await db.query(
      'water',
      where: 'time >= ? AND time <= ?',
      whereArgs: [startOfDay, endOfDay],
      orderBy: 'time ASC',
    );
    return results.map((m) => WaterRecord.fromMap(m)).toList();
  }

  static Future<int> getTotalWaterForDate(DateTime date) async {
    final records = await getWaterForDate(date);
    int total = 0;
    for (final r in records) {
      total += r.ml;
    }
    return total;
  }

  static Future<void> deleteWater(String id) async {
    final db = await database;
    await db.delete('water', where: 'id = ?', whereArgs: [id]);
  }

  // ========== Ingredients ==========

  static Future<void> saveIngredient(Ingredient item) async {
    final db = await database;
    await db.insert('ingredients', item.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static Future<List<Ingredient>> getIngredients() async {
    final db = await database;
    final results =
        await db.query('ingredients', orderBy: 'expiresAt ASC, addedAt DESC');
    return results.map((m) => Ingredient.fromMap(m)).toList();
  }

  static Future<void> deleteIngredient(String id) async {
    final db = await database;
    await db.delete('ingredients', where: 'id = ?', whereArgs: [id]);
  }

  static Future<void> updateIngredientQuantity(
      String id, double quantity) async {
    final db = await database;
    await db.update('ingredients', {'quantity': quantity},
        where: 'id = ?', whereArgs: [id]);
  }
}
