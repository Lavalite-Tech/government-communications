import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/chat_settings_model.dart';

class ChatSettingsService {
  static final ChatSettingsService _instance = ChatSettingsService._internal();
  factory ChatSettingsService() => _instance;
  ChatSettingsService._internal();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    String path = join(await getDatabasesPath(), 'chat_settings.db');
    
    // ✅ REMOVED: await deleteDatabase(path);
    // ⚠️ Only uncomment the line below if you need to reset the database for debugging
    // await deleteDatabase(path);
    
    print('📂 Database path: $path');
    
    return await openDatabase(
      path,
      version: 2,
      onCreate: _createDatabase,
      onUpgrade: _upgradeDatabase,
    );
  }

  Future<void> _createDatabase(Database db, int version) async {
    print('🏗️ Creating database schema...');
    
    await db.execute('''
      CREATE TABLE chat_settings(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id TEXT NOT NULL UNIQUE,
        sender_bubble_color INTEGER NOT NULL,
        receiver_bubble_color INTEGER NOT NULL,
        sender_text_color INTEGER NOT NULL,
        receiver_text_color INTEGER NOT NULL,
        use_custom_background INTEGER NOT NULL DEFAULT 0,
        background_image_path TEXT,
        background_opacity REAL NOT NULL DEFAULT 0.3,
        enable_message_sound INTEGER NOT NULL DEFAULT 1,
        enable_vibration INTEGER NOT NULL DEFAULT 1,
        bubble_style TEXT NOT NULL DEFAULT 'rounded',
        font_size REAL NOT NULL DEFAULT 14.0,
        font_family TEXT NOT NULL DEFAULT 'Roboto',
        created_at TEXT DEFAULT CURRENT_TIMESTAMP,
        updated_at TEXT DEFAULT CURRENT_TIMESTAMP
      )
    ''');
    
    // Create index for faster lookups
    await db.execute('''
      CREATE INDEX idx_user_id ON chat_settings(user_id)
    ''');
    
    print('✅ Database schema created');
  }

  Future<void> _upgradeDatabase(Database db, int oldVersion, int newVersion) async {
    print('⬆️ Upgrading database from version $oldVersion to $newVersion');
    
    if (oldVersion < 2) {
      // For version 1 to 2 upgrade, preserve existing data if possible
      // Drop and recreate only if schema is incompatible
      try {
        // Try to check if table exists and has correct structure
        final tables = await db.rawQuery(
          "SELECT name FROM sqlite_master WHERE type='table' AND name='chat_settings'"
        );
        
        if (tables.isEmpty) {
          // Table doesn't exist, create it
          await _createDatabase(db, newVersion);
        } else {
          // Table exists, check if we need to migrate
          // Add any new columns if they don't exist
          try {
            await db.execute('ALTER TABLE chat_settings ADD COLUMN created_at TEXT DEFAULT CURRENT_TIMESTAMP');
          } catch (e) {
            // Column already exists, ignore
          }
          
          try {
            await db.execute('ALTER TABLE chat_settings ADD COLUMN updated_at TEXT DEFAULT CURRENT_TIMESTAMP');
          } catch (e) {
            // Column already exists, ignore
          }
        }
      } catch (e) {
        print('⚠️ Error during upgrade, recreating table: $e');
        await db.execute('DROP TABLE IF EXISTS chat_settings');
        await _createDatabase(db, newVersion);
      }
    }
    
    print('✅ Database upgrade complete');
  }

  Future<ChatSettings> getSettings(String userId) async {
    try {
      final db = await database;
      
      print('🔍 Loading settings for user: $userId');
      
      final List<Map<String, dynamic>> maps = await db.query(
        'chat_settings',
        where: 'user_id = ?',
        whereArgs: [userId],
      );

      if (maps.isNotEmpty) {
        print('✅ Settings found in database:');
        print('   - ID: ${maps.first['id']}');
        print('   - Use custom background: ${maps.first['use_custom_background']}');
        print('   - Background path: ${maps.first['background_image_path']}');
        
        return ChatSettings.fromJson(maps.first);
      } else {
        print('⚠️ No settings found for user: $userId - returning defaults');
        // Return default settings WITHOUT an id (provider will know it's new)
        return ChatSettings.defaultSettings().copyWith(userId: userId);
      }
    } catch (e) {
      print('❌ Error loading settings: $e');
      return ChatSettings.defaultSettings().copyWith(userId: userId);
    }
  }

  Future<ChatSettings> saveSettings(ChatSettings settings) async {
    try {
      final db = await database;
      
      print('💾 Saving settings for user: ${settings.userId}');
      print('   - Current ID: ${settings.id}');
      print('   - Background: ${settings.backgroundImagePath}');
      print('   - Use custom: ${settings.useCustomBackground}');
      
      // Convert settings to JSON
      final Map<String, dynamic> data = settings.toJson();
      
      // CRITICAL: Remove id from data to prevent "SET id = NULL" error
      data.remove('id');
      
      // Add updated_at timestamp
      data['updated_at'] = DateTime.now().toIso8601String();
      
      // Check if settings already exist
      final existing = await db.query(
        'chat_settings',
        where: 'user_id = ?',
        whereArgs: [settings.userId],
      );

      if (existing.isNotEmpty) {
        // ✅ Update existing record
        final updateData = Map<String, dynamic>.from(data);
        updateData.remove('created_at'); // Don't update creation time
        
        final rowsAffected = await db.update(
          'chat_settings',
          updateData,
          where: 'user_id = ?',
          whereArgs: [settings.userId],
        );
        
        print('✅ Settings updated (rows affected: $rowsAffected)');
        
        // Return settings with the existing ID
        return settings.copyWith(id: existing.first['id'] as int);
      } else {
        // ✅ Insert new record
        data['created_at'] = DateTime.now().toIso8601String();
        
        final id = await db.insert(
          'chat_settings',
          data,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        
        print('✅ Settings created with ID: $id');
        
        // Return settings with the new ID
        return settings.copyWith(id: id);
      }
    } catch (e) {
      print('❌ Error saving settings: $e');
      rethrow;
    }
  }

  Future<void> deleteBackgroundImage(String userId) async {
    try {
      final db = await database;
      
      await db.update(
        'chat_settings',
        {
          'use_custom_background': 0,
          'background_image_path': null,
          'updated_at': DateTime.now().toIso8601String(),
        },
        where: 'user_id = ?',
        whereArgs: [userId],
      );
      
      print('✅ Background image deleted for user: $userId');
    } catch (e) {
      print('❌ Error deleting background image: $e');
      rethrow;
    }
  }

  Future<void> resetToDefaults(String userId) async {
    try {
      final defaultSettings = ChatSettings.defaultSettings().copyWith(userId: userId);
      await saveSettings(defaultSettings);
      print('✅ Settings reset to defaults for user: $userId');
    } catch (e) {
      print('❌ Error resetting settings: $e');
      rethrow;
    }
  }

  // ✅ Helper method to verify database contents
  Future<void> debugPrintAllSettings() async {
    try {
      final db = await database;
      final List<Map<String, dynamic>> maps = await db.query('chat_settings');
      
      print('🔍 === ALL SETTINGS IN DATABASE ===');
      print('   Total records: ${maps.length}');
      
      for (var map in maps) {
        print('   ---');
        print('   ID: ${map['id']}');
        print('   User ID: ${map['user_id']}');
        print('   Background: ${map['background_image_path']}');
        print('   Use Custom: ${map['use_custom_background']}');
        print('   Created: ${map['created_at']}');
        print('   Updated: ${map['updated_at']}');
      }
      print('   === END ===');
    } catch (e) {
      print('❌ Error printing settings: $e');
    }
  }

  // Helper method to clear all settings (useful for debugging)
  Future<void> clearAllSettings() async {
    try {
      final db = await database;
      await db.delete('chat_settings');
      print('🗑️ All settings cleared');
    } catch (e) {
      print('❌ Error clearing settings: $e');
    }
  }

  // Helper method to get database path (useful for debugging)
  Future<String> getDatabasePath() async {
    return join(await getDatabasesPath(), 'chat_settings.db');
  }
  
  // ✅ Helper to verify a specific user's settings
  Future<void> verifyUserSettings(String userId) async {
    try {
      final db = await database;
      final List<Map<String, dynamic>> maps = await db.query(
        'chat_settings',
        where: 'user_id = ?',
        whereArgs: [userId],
      );

      if (maps.isEmpty) {
        print('⚠️ No database record for user: $userId');
      } else {
        print('✅ Database record for user $userId:');
        print('   ${maps.first}');
      }
    } catch (e) {
      print('❌ Error verifying settings: $e');
    }
  }
}