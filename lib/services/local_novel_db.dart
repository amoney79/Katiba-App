import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/novel.dart';

class LocalNovelDb {
  static Database? _db;

  static Future<Database> get database async {
    if (_db != null) return _db!;
    final dbPath = await getDatabasesPath();
    _db = await openDatabase(
      join(dbPath, 'storyland_offline.db'),
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE novels (
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            author TEXT NOT NULL,
            genre TEXT NOT NULL,
            synopsis TEXT NOT NULL,
            cover_url TEXT,
            chapters_json TEXT NOT NULL,
            updated_at TEXT
          )
        ''');
      },
    );
    return _db!;
  }

  /// Replace or update all cached novels from Supabase
  static Future<void> cacheNovels(List<Novel> novels) async {
    final db = await database;
    final batch = db.batch();

    for (final novel in novels) {
      batch.insert(
        'novels',
        {
          'id': novel.id,
          'title': novel.title,
          'author': novel.author,
          'genre': novel.genre,
          'synopsis': novel.synopsis,
          'cover_url': novel.imageUrl,
          'chapters_json': jsonEncode(
            novel.chapters.map((c) => {
              'number': c.number,
              'title': c.title,
              'content': c.content,
            }).toList(),
          ),
          'updated_at': DateTime.now().toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  /// Upsert a single novel (call this after adding/editing a chapter)
  static Future<void> upsertNovel(Novel novel) async {
    await cacheNovels([novel]);
  }

  /// Load all cached novels when offline or on cold startup
  static Future<List<Novel>> getCachedNovels() async {
    final db = await database;
    final rows = await db.query('novels', orderBy: 'updated_at DESC');

    return rows.map((row) {
      final List<dynamic> decodedChapters = jsonDecode(row['chapters_json'] as String);
      final chapters = decodedChapters.map((c) => Chapter(
        number: c['number'] as int,
        title: c['title'] as String,
        content: c['content'] as String,
      )).toList();

      return Novel(
        id: row['id'] as String,
        title: row['title'] as String,
        author: row['author'] as String,
        genre: row['genre'] as String,
        synopsis: row['synopsis'] as String,
        imageUrl: row['cover_url'] as String,
        chapters: chapters,
        views: '',
      );
    }).toList();
  }
}