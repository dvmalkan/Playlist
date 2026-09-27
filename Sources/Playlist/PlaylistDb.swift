//
//  PlaylistDb.swift
//  my-music-app
//
//  Created by Deepak Malkan on 10/10/24.
//
// Initially adapted from: https://stackoverflow.com/questions/24102775/accessing-an-sqlite-database-in-swift &
// https://www.kodeco.com/6620276-sqlite-with-swift-tutorial-getting-started

import Foundation
import SQLite3
import MyUtilLib

fileprivate let APPLE_MUSIC_PLAYLIST_KEY_PREFIX = "**am**-"
fileprivate let DATABASE_VERSION = 6

// An AppleMusicPlaylist key is prefixed, to allow an AppleMusicPlaylist to have the same name as a regular Playlist.
// Prefixing the AppleMusicPlaylist's name (or key) distinguishes the database entry with that of a regular Playlist.
public func getAppleMusicPlaylistKeyWithPrefix (keyWithoutPrefix: String) -> String {
    return APPLE_MUSIC_PLAYLIST_KEY_PREFIX + keyWithoutPrefix
}

public func getAppleMusicPlaylistKeyWithoutPrefix (keyWithPrefix: String) -> String {
    if keyWithPrefix.hasPrefix (APPLE_MUSIC_PLAYLIST_KEY_PREFIX) {
        let startIndex = keyWithPrefix.index (keyWithPrefix.startIndex, offsetBy: APPLE_MUSIC_PLAYLIST_KEY_PREFIX.count)
        return String (keyWithPrefix[startIndex...])
    } else {
        return keyWithPrefix
    }
}

@available(macOS 13.0, *)
@available(iOS 16.0, *)
private func enableSQLLogging (db: OpaquePointer?) {
    // Mask for SQL statements
    let mask = UInt32 (SQLITE_TRACE_STMT)

    sqlite3_trace_v2 (db, mask, { (type, context, p, x) -> Int32 in
        if type == SQLITE_TRACE_STMT {
            
            // https://stackoverflow.com/questions/43593618/sqlite-trace-for-logging
            
            // The P argument is a pointer to the prepared statement.
            // The X argument is a pointer to a string which is the unexpanded SQL text
            // guard let pStmt = OpaquePointer (p), let cSql = x?.assumingMemoryBound (to: CChar.self) else { return 0 }
            // let sql = String (cString: cSql) // The unexpanded SQL text
            guard let pStmt = OpaquePointer (p) else { return 0 }
            let expandedSql = String (cString: sqlite3_expanded_sql(pStmt)) // The expanded SQL text
            AppLog.info ("SQLITE_TRACE_STMT: \(expandedSql)")
        }
        return 0
    }, nil)
}

// Singleton Wrapper class to managing a sqlite db.
@available(macOS 13.0, *)
@available(iOS 16.0, *)
public class PlaylistDb {
    var dbURL: URL
    var db: OpaquePointer?
    
    private let MAIN_PLAYLIST_TABLE = "main_playlist_table"
    private let STATIC_PLAYLIST_TABLE = "static_playlist_table"
    private let SMART_PLAYLIST_TABLE = "dynamic_playlist_table"
    private let PLAYLIST_ATTRIBUTE_TABLE = "playlist_attribute_table"
    private let MAIN_PLAYABLE_TABLE = "main_playable_table"
    private let MAIN_PLAYABLE_TABLE_V2 = "main_playable_table_v2"
    private let CURRENT_MAIN_PLAYABLE_TABLE = "main_playable_table_v2"
    private let LOCAL_PLAYABLE_ATTRIBUTE_TABLE = "local_playable_attribute_table"

    private let PLAYLIST_ID = "playlist_id"
    private let PLAYLIST_NAME = "playlist_name"
    private let PLAYLIST_BASE_ID = "playlist_base_id"
    private let PLAYLIST_TYPE = "playlist_type"
    private let PLAYLIST_CREATE_TIME = "playlist_create_time"
    private let PLAYLIST_LAST_PLAY_TIME = "playlist_last_play_time"
    private let PLAYABLE_ID = "playable_id"
    private let PLAYABLE_OLD_KEY = "playable_name"
    private let PLAYABLE_PRIMARY_KEY = "playable_primary_key"
    private let PLAYABLE_SECONDARY_ID = "playable_secondary_id"
    private let PLAYABLE_COUNT = "playable_count"
    private let PLAYABLE_LIKE_DISLIKE = "playable_like_dislike"
    private let PLAYABLE_LAST_PLAY_TIME = "playable_last_play_time"
    private let LOCAL_PLAYABLE_DATE_ADDED = "local_playable_create_time"
    private let LOCAL_PLAYABLE_ATTRIBUTES = "local_playable_attributes"

    private let FILTER_EXPRESSION = "filter_expression"
    
    private let DB_METADATA_TABLE = "db_metadata"
    private let METADATA_KEY = "metadata_key"
    private let METADATA_VALUE = "metadata_value"

    private let PLAYABLE_PRIMARY_KEYS_UPGRADED_TO_V5 = "playable_primary_keys_upgraded_to_v5"
    
    public init (dbURL: URL) {
        self.dbURL = dbURL
    }
    
    public func openOrCreate () throws {
        // first try to open an existing database
        if sqlite3_open_v2 (self.dbURL.path, &self.db, SQLITE_OPEN_READWRITE, nil) != SQLITE_OK {
            // try to create the database
            if sqlite3_open_v2 (self.dbURL.path, &self.db, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE, nil) != SQLITE_OK {
                sqlite3_close (self.db)
                self.db = nil
                
                let errorMessage = String (cString: sqlite3_errmsg (db)!)
                throw ErrorPlaylistSQLite.CannotOpenOrCreateDb (errorMessage)
            }
#if DEBUG
            // enableSQLLogging (db: db)
#endif
            
            // Create the necessary tables
            try createTables ()
            
            // Set the user version to DATABASE_VERSION
            setUserVersion (version: DATABASE_VERSION)
        }
        else {
#if DEBUG
            // enableSQLLogging (db: db)
#endif
            // Database opened successfully, check the user version
            let userVersion = try getUserVersion ()
            AppLog.info ("Opened existing database with user_version: \(userVersion)")
            if userVersion < DATABASE_VERSION {
                
                do {
                    try beginTransaction ()
                    
                    // If the user version is less than DATABASE_VERSION, we need to update the database schema
                    AppLog.info ("Updating database schema to version \(DATABASE_VERSION) from version \(userVersion)")
                    if userVersion < 1 {
                        try alterToDbVersion1 ()
                    }
                    if userVersion < 2 {
                        try alterToDbVersion2 ()
                    }
                    if userVersion < 3 {
                        try alterToDbVersion3 ()
                    }
                    if userVersion < 4 {
                        try alterToDbVersion4 ()
                    }
                    if userVersion < 5 {
                        // This represents a major change in how MAIN_PLAYABLE_TABLE is setup.
                        // The key fields of MAIN_PLAYABLE_TABLE is changed significantly
                        try alterToDbVersion5 ()
                    }
                    if userVersion < 6 {
                        // Nothing to alter. We only introduced a new table.
                        try createLocalPlayableAttributeTable ()
                    }
                    
                    // Set the user version to DATABASE_VERSION
                    setUserVersion (version: DATABASE_VERSION)
                    
                    try commitTransaction ()
                }
                catch {
                    // Some error when upgrading. Restore back to old.
                    try rollbackTransaction ()
                    throw error
                }
            }
        }
    }
    
    public func close () {
        sqlite3_close (self.db)
        self.db = nil
    }
    
    private func getUserVersion () throws -> Int {
        var version: Int = 0

        let sqlString = "PRAGMA user_version;"
        let statement = try prepareStatement (sqlString: sqlString)
        defer { sqlite3_finalize (statement) }
        
        try runStatement (statement: statement, normalReturn: SQLITE_ROW)
        version = Int (sqlite3_column_int (statement, 0))

        return version
    }
    
    private func setUserVersion (version: Int) {
        let sql = "PRAGMA user_version = \(version);"
        if sqlite3_exec (self.db, sql, nil, nil, nil) == SQLITE_OK {
            AppLog.info ("Database version set to \(version)")
        } else {
            AppLog.error ("Failed to set user_version")
        }
    }
    
    private func alterToDbVersion1 () throws {
        // In version 1, we add a Playlist's Last Play Time to MAIN_PLAYLIST_TABLE.
        let alterTableAddPlaytimeSQL = "ALTER TABLE \(MAIN_PLAYLIST_TABLE) ADD COLUMN \(PLAYLIST_LAST_PLAY_TIME) TEXT;"
        try prepareAndRunStatement (sqlString: alterTableAddPlaytimeSQL)
    }
    
    private func alterToDbVersion2 () throws {
        // In version 2, we move the Playlist's Last Play Time from MAIN_PLAYLIST_TABLE to a new table PLAYLIST_ATTRIBUTE_TABLE.
        // To do so, we remove the PLAYLIST_LAST_PLAY_TIME from MAIN_PLAYLIST_TABLE and move it to PLAYLIST_ATTRIBUTE_TABLE.
        let alterTableDropPlaytimeSQL = "ALTER TABLE \(MAIN_PLAYLIST_TABLE) DROP COLUMN \(PLAYLIST_LAST_PLAY_TIME);"
        try prepareAndRunStatement (sqlString: alterTableDropPlaytimeSQL)
        
        // Create the PLAYLIST_ATTRIBUTE_TABLE to store the Playlist Last Play Time.
        // We do not transfer the existing PLAYLIST_LAST_PLAY_TIME values to the new table. It is not a critical value.
        try createPlaylistAttributeTable ()
    }
    
    private func alterToDbVersion3 () throws {
        // In version 3, we add PLAYLIST_CREATE_TIME to PLAYLIST_ATTRIBUTE_TABLE.
        let alterTableAddPlaylistCreateTimeSQL = "ALTER TABLE \(PLAYLIST_ATTRIBUTE_TABLE) ADD COLUMN \(PLAYLIST_CREATE_TIME) TEXT;"
        try prepareAndRunStatement (sqlString: alterTableAddPlaylistCreateTimeSQL)
    }

    private func alterToDbVersion4 () throws {
        // In version 4, we add PLAYABLE_LAST_PLAY_TIME to CURRENT_MAIN_PLAYABLE_TABLE.
        let alterTableAddPlayableLastPlayTimeSQL = "ALTER TABLE \(CURRENT_MAIN_PLAYABLE_TABLE) ADD COLUMN \(PLAYABLE_LAST_PLAY_TIME) TEXT;"
        try prepareAndRunStatement (sqlString: alterTableAddPlayableLastPlayTimeSQL)
    }
    
    private func alterToDbVersion5 () throws {
        // In version 5, we redo how CURRENT_MAIN_PLAYABLE_TABLE stores the key.
        // The original(old) key was based of playable_name.
        // Altering the table is tricky, as the PLAYABLE_PRIMARY_KEY is a composite value.
        //
        // The upgrade to the new format is done as a multi-step process.
        // In this function, we
        // (1) Move the original key value to the primary key, and
        // (2) Add secondary id key column.
        //
        // Initially, both the dbSource portion of the primary key and secondary key columns will be null,
        // to be filled in later by the app after loading all the playables.
        let alterTableRenamePrimaryKeySQL = "ALTER TABLE \(CURRENT_MAIN_PLAYABLE_TABLE) RENAME COLUMN \(PLAYABLE_OLD_KEY) TO \(PLAYABLE_PRIMARY_KEY);"
        try prepareAndRunStatement (sqlString: alterTableRenamePrimaryKeySQL)
        let alterTableAddSecondaryKeySQL = "ALTER TABLE \(CURRENT_MAIN_PLAYABLE_TABLE) ADD COLUMN \(PLAYABLE_SECONDARY_ID) TEXT;"
        try prepareAndRunStatement (sqlString: alterTableAddSecondaryKeySQL)
        
        try createDbMetadataTable ()
        try setMetadataBool (key: PLAYABLE_PRIMARY_KEYS_UPGRADED_TO_V5, value: false)
    }
    
    private struct PlayableUpgradeRow {
        let rowId: Int64
        let primaryKey: String
    }
    
    private func deletePlayableReferencesFromStaticPlaylistTable (rowId: Int64) throws {
        let deleteSQL = "DELETE FROM \(STATIC_PLAYLIST_TABLE) WHERE \(PLAYABLE_ID)=\(rowId);"
        try prepareAndRunStatement (sqlString: deleteSQL)
    }
    
    private func deletePlayableReferencesFromLocalPlayableAttributeTable (rowId: Int64) throws {
        let deleteSQL = "DELETE FROM \(LOCAL_PLAYABLE_ATTRIBUTE_TABLE) WHERE \(PLAYABLE_ID)=\(rowId);"
        try prepareAndRunStatement (sqlString: deleteSQL)
    }
    
    private func deletePlayableFromMainPlayableTable (rowId: Int64) throws {
        let deleteSQL = "DELETE FROM \(CURRENT_MAIN_PLAYABLE_TABLE) WHERE rowid=\(rowId);"
        try prepareAndRunStatement (sqlString: deleteSQL)
    }
    
    public func completeUpgradeToVersion5 (allPlaylist: Playlist) throws {
        guard let allPlayables = allPlaylist.playables else { return }
        
        if try !self.isPlayablePrimaryKeyUpgradeComplete () {
            var playableRows: [PlayableUpgradeRow] = []

            let querySQL = "SELECT rowid, \(PLAYABLE_PRIMARY_KEY) FROM \(CURRENT_MAIN_PLAYABLE_TABLE);"
            let queryStatement = try prepareStatement (sqlString: querySQL)

            do {
                while true {
                    let result = sqlite3_step (queryStatement)

                    if result == SQLITE_ROW {
                        let rowId = sqlite3_column_int64 (queryStatement, 0)

                        guard let primaryKeyText = sqlite3_column_text (queryStatement, 1) else {
                            throw ErrorPlaylistSQLite.InvalidPlayableKey ("Playable primary key is missing or invalid")
                        }

                        let primaryKey = String (cString: primaryKeyText)

                        playableRows.append (PlayableUpgradeRow (rowId: rowId, primaryKey: primaryKey))
                    } else if result == SQLITE_DONE {
                        break
                    } else {
                        let errorMessage = String (cString: sqlite3_errmsg (db)!)
                        throw ErrorPlaylistSQLite.CannotRunStatement (errorMessage)
                    }
                }
            } catch {
                sqlite3_finalize (queryStatement)
                throw error
            }

            sqlite3_finalize (queryStatement)

            try beginTransaction ()
            do {
                for playableRow in playableRows {
                    var playableFound = false
                    for playable in allPlayables {
                        var playableKey: PlayableKey?
                        switch playable.key.dbSource {
                        case .LOCAL_FOLDER:
                            let primaryIDWithoutExtension = NSString (string: playable.key.primaryID).deletingPathExtension
                            if primaryIDWithoutExtension == playableRow.primaryKey {
                                playableKey = PlayableKey (playableKey: playable.key)
                                playableFound = true
                            }
                        case .MP_MEDIA:
                            if playable.key.secondaryID == playableRow.primaryKey {
                                playableKey = PlayableKey (playableKey: playable.key)
                                playableFound = true
                            }
                        case .none:
                            // if dbSource is nil, do nothing
                            break
                        }
                    
                        if let playableKey {
                            let updateSQL = """
                                UPDATE \(CURRENT_MAIN_PLAYABLE_TABLE)
                                    SET \(PLAYABLE_PRIMARY_KEY)=?, \(PLAYABLE_SECONDARY_ID)=?
                                    WHERE rowid=?;
                                """
                            let updateStatement = try prepareStatement (sqlString: updateSQL)
                            defer { sqlite3_finalize (updateStatement) }
                            
                            let dbPrimaryKey = playableKey.getDbPrimaryKey ()
                            try bindText (statement: updateStatement, valueIndex: 1, value: dbPrimaryKey)
                            
                            if let upgradedSecondaryId = playableKey.secondaryID {
                                try bindText (statement: updateStatement, valueIndex: 2, value: upgradedSecondaryId)
                            } else {
                                try bindNull (statement: updateStatement, valueIndex: 2)
                            }
                            
                            try bindInt64 (statement: updateStatement, valueIndex: 3, value: playableRow.rowId)
                            try runStatement (statement: updateStatement, normalReturn: SQLITE_DONE)
                            
                            break // for allPlayables. We found the matching playable
                        }
                    } // for allPlayables
                    
                    if !playableFound {
                        try deletePlayableReferencesFromStaticPlaylistTable (rowId: playableRow.rowId)
                        try deletePlayableFromMainPlayableTable (rowId: playableRow.rowId)
                    }
                    
                }   // for playableRows

                try self.setPlayablePrimaryKeyUpgradeComplete ()
                try commitTransaction ()
            } catch {
                try rollbackTransaction ()
                throw error
            }
        }
    }

    private func createTables () throws {
        try createMainPlaylistTable ()
        try createMainPlayableTable ()
        try createStaticPlaylistTable ()
        try createSmartPlaylistTable ()
        try createPlaylistAttributeTable ()
        try createLocalPlayableAttributeTable ()
        try createDbMetadataTable ()
    }
    
    private func prepareStatement (sqlString: String) throws -> OpaquePointer? {
        var statement: OpaquePointer?
        if sqlite3_prepare_v2 (db, sqlString, -1, &statement, nil) != SQLITE_OK {
            sqlite3_finalize (statement)
            
            let errorMessage = String (cString: sqlite3_errmsg (db)!)
            throw ErrorPlaylistSQLite.CannotPrepareStatement (errorMessage)
        }
        
        return statement
    }
    
    // Just runs a single step. Do not call for a query that expects multiple rows be processed.
    private func runStatement (statement: OpaquePointer?, normalReturn: Int32) throws {
        if sqlite3_step (statement) != normalReturn {
            let errorMessage = String (cString: sqlite3_errmsg (db)!)
            throw ErrorPlaylistSQLite.CannotRunStatement (errorMessage)
        }
    }
    
    private func prepareAndRunStatement (sqlString: String, normalReturn: Int32 = SQLITE_DONE) throws {
        let statement = try prepareStatement (sqlString: sqlString)
        defer { sqlite3_finalize (statement) }
        
        try runStatement (statement: statement, normalReturn: normalReturn)
    }
    
    private func bindText (statement: OpaquePointer?, valueIndex: Int, value: String) throws {
        if sqlite3_bind_text (statement, Int32(valueIndex), NSString(string: value).utf8String, -1, nil) != SQLITE_OK {
            sqlite3_finalize (statement)
            
            let errorMessage = String (cString: sqlite3_errmsg (db)!)
            throw ErrorPlaylistSQLite.CannotBind (errorMessage)
        }
    }
    
    // https://www.sqlite.org/c3ref/bind_blob.html
    private func bindInt32 (statement: OpaquePointer?, valueIndex: Int, value: Int32) throws {
        if sqlite3_bind_int (statement, Int32(valueIndex), value) != SQLITE_OK {
            sqlite3_finalize (statement)
            
            let errorMessage = String (cString: sqlite3_errmsg (db)!)
            throw ErrorPlaylistSQLite.CannotBind (errorMessage)
        }
    }
    
    private func bindInt64 (statement: OpaquePointer?, valueIndex: Int, value: Int64) throws {
        if sqlite3_bind_int64 (statement, Int32(valueIndex), value) != SQLITE_OK {
            sqlite3_finalize (statement)
            
            let errorMessage = String (cString: sqlite3_errmsg (db)!)
            throw ErrorPlaylistSQLite.CannotBind (errorMessage)
        }
    }
    
    private func beginTransaction () throws {
        try prepareAndRunStatement (sqlString: "BEGIN")
    }
    
    private func commitTransaction () throws {
        try prepareAndRunStatement (sqlString: "COMMIT")
    }
    
    private func rollbackTransaction () throws {
        try prepareAndRunStatement (sqlString: "ROLLBACK")
    }
    
    private func createMainPlaylistTable () throws {
        // The MAIN_PLAYLIST_TABLE has two columns:
        //  1. The Playlist Name (key). All Playlists need to have unique names, except documented above for AppleMusicPlaylist
        //  2. The Playlist Type - whether Static or Smart or AutoGenerated or AppleMusic.
        // The rowid of the table is implicitly the Playlist's Persistent ID. The id of a deleted row is never reused.
        let createTableSQL = """
            CREATE TABLE IF NOT EXISTS \(MAIN_PLAYLIST_TABLE)
            (
                \(PLAYLIST_NAME) TEXT UNIQUE NOT NULL,
                \(PLAYLIST_TYPE) TEXT
            );
            """
        
        try prepareAndRunStatement (sqlString: createTableSQL)
        
        //  There was temporarily a third column: The Playlist Last Play Time - set using SQLITE's datetime function.
        //      (This field is added in version 1 of the db and removed in version 2 of the db.
        //       In version 2, the field was moved into the PLAYLIST_ATTRIBUTE_TABLE).
    }
    
    private func checkForMainPlayableTableV1 () throws -> Bool {
        let querySQL = "SELECT name FROM sqlite_master WHERE type='table' AND name='\(MAIN_PLAYABLE_TABLE)';"
        let queryStatement = try prepareStatement(sqlString: querySQL)
        defer { sqlite3_finalize (queryStatement) }
        
        if sqlite3_step (queryStatement) == SQLITE_ROW {
            return true
        } else {
            return false
        }
    }
    
    private func createMainPlayableTableV2 () throws {
        // The MAIN_PLAYABLE_TABLE_V2 has five columns:
        //  1. The Playable Primary Key. All Playables need to have unique keys.
        //  The new primary key is a composition of two values;
        //  (a) a playable dbSource - this is null when transitioning from DbVersion4 to 5,
        //          but later setup by the app after loading all the playables.
        //  (b) the playable primary id - this is not null.
        // There is a provision of a secondary id (which is optional and does not need to be unique).
        // In the situation when a playable's primary id value changes, the secondary id can be used to find the playable.
        // The logic for secondary id usage (this will be implemented only when we have a case when the primary id changes):
        //      The secondary (a combination of playable db source and secondary id) lookup is successful only
        //      when a single playable row is returned.
        //      In this case, then playable's primary id (and thus the primary key) is to be updated to its new value.
        //  2. The Secondary ID as described above.
        // The rest of the columns consist of editable attributes commmon to all Playables.
        //  3. The Count - The number of times the Playable has been played to completion,
        //  4. The LikeOrDislike - A 3-state flag: 0 = Neither like or dislike (default state), 1 = Like, 2 = Dislike
        //  5. The LastPlayTime - the last time the playable of played (not necessarily to completion).
        // The rowid of the table is implicitly the Playables's Persistent ID. The id of a deleted row is never reused.
        let createTableSQL = """
            CREATE TABLE IF NOT EXISTS \(MAIN_PLAYABLE_TABLE_V2)
            (
                \(PLAYABLE_PRIMARY_KEY) TEXT UNIQUE NOT NULL,
                \(PLAYABLE_SECONDARY_ID) TEXT,
                \(PLAYABLE_COUNT) INTEGER DEFAULT 0,
                \(PLAYABLE_LIKE_DISLIKE) INTEGER DEFAULT 0,
                \(PLAYABLE_LAST_PLAY_TIME) TEXT
            );
            """
        
        try prepareAndRunStatement (sqlString: createTableSQL)
    }
    
    // This function alters the MAIN_PLAYABLE_TABLE to MAIN_PLAYABLE_TABLE_V2. It was done before using versioning at the DB level.
    private func alterMainPlayableTableV1toV2 () throws {
        let alterTableRenameSQL = "ALTER TABLE \(MAIN_PLAYABLE_TABLE) RENAME to \(MAIN_PLAYABLE_TABLE_V2);"
        try prepareAndRunStatement (sqlString: alterTableRenameSQL)
        let alterTableAddCountSQL = "ALTER TABLE \(MAIN_PLAYABLE_TABLE_V2) ADD COLUMN \(PLAYABLE_COUNT) INTEGER DEFAULT 0;"
        try prepareAndRunStatement (sqlString: alterTableAddCountSQL)
        let alterTableAddLikeDislikeSQL = "ALTER TABLE \(MAIN_PLAYABLE_TABLE_V2) ADD COLUMN \(PLAYABLE_LIKE_DISLIKE) INTEGER DEFAULT 0;"
        try prepareAndRunStatement (sqlString: alterTableAddLikeDislikeSQL)
    }

    private func createMainPlayableTable () throws {
        if try checkForMainPlayableTableV1 () {
            try alterMainPlayableTableV1toV2 ()
        } else {
            try createMainPlayableTableV2 ()
        }
        
        /* OLD .. This table is not created anymore. Code is kept for documentation purposes.
        // The MAIN_PLAYABLE_TABLE has one column:
        //  1. The Playable Name,
        // The rowid of the table is implicitly the Playables's Persistent ID.
        let createTableSQL = "CREATE TABLE IF NOT EXISTS \(MAIN_PLAYABLE_TABLE)(\(PLAYABLE_NAME) TEXT UNIQUE NOT NULL);"
        try prepareAndRunStatement (sqlString: createTableSQL)
         */
    }
    
    private func createLocalPlayableAttributeTable () throws {
        // The LOCAL_PLAYABLE_ATTRIBUTE_TABLE (This table was added in version 6 of the db) has the three columns:
        // 1.   The Playable ID (key) - same as rowid of the Playable in the Main Playable Table.
        // 2.   The Playable Date Added - string in ISO 860 format. Represents the time when the Playable was imported/added.
        // 3.   The Playable Attributes - a JSON string of name-value pairs. Any attribute value here overrides the value stored elsewhere.
        //
        let createTableSQL = """
            CREATE TABLE IF NOT EXISTS \(LOCAL_PLAYABLE_ATTRIBUTE_TABLE)
            (
                \(PLAYABLE_ID) INTEGER PRIMARY KEY NOT NULL,
                \(LOCAL_PLAYABLE_DATE_ADDED) TEXT,
                \(LOCAL_PLAYABLE_ATTRIBUTES) TEXT,
                FOREIGN KEY(\(PLAYABLE_ID)) REFERENCES \(CURRENT_MAIN_PLAYABLE_TABLE)(rowid)
            );
            """
        try prepareAndRunStatement (sqlString: createTableSQL)
    }

    private func createStaticPlaylistTable () throws {
        // The STATIC_PLAYLIST_TABLE has two columns:
        // 1.   The Playlist ID (same as rowid of the Playlist in the Main Playlist Table).
        // 2.   The Playable ID - represents a playable in the Static Playlist's list of Playables.
        //      Same as rowid in CURRENT_MAIN_PLAYABLE_TABLE.
        // The combination of Playlist ID & Playable ID is the table key.
        // There are as many rows associated with one Playlist ID, as there are Playables in the Static Playlist.
        // Note that we ask SQLite to not create a rowid, since we do not need it (yet). This helps optimize the table management.
        let createTableSQL = """
            CREATE TABLE IF NOT EXISTS \(STATIC_PLAYLIST_TABLE)
            (
                \(PLAYLIST_ID) INTEGER,
                \(PLAYABLE_ID) INTEGER,
                PRIMARY KEY(\(PLAYLIST_ID), \(PLAYABLE_ID))
                FOREIGN KEY(\(PLAYLIST_ID)) REFERENCES \(MAIN_PLAYLIST_TABLE)(rowid)
                FOREIGN KEY(\(PLAYABLE_ID)) REFERENCES \(CURRENT_MAIN_PLAYABLE_TABLE)(rowid)
            ) WITHOUT ROWID;
            """
        try prepareAndRunStatement (sqlString: createTableSQL)
    }
    
    private func createSmartPlaylistTable () throws {
        // The SMART_PLAYLIST_TABLE has two columns:
        // 1.   The Playlist ID (key) - same as rowid of the Playlist in the Main Playlist Table
        // 2.   The Base Playlist ID (normally, the same as rowid of the Playlist in the Main Playlist Table).
        //          If the ID is -1, then it implies AllPlaylist. The AllPlaylist is not stored in the Db.
        // 3.   The Filter Expression of the Smart Playlist.
        // There is exactly one entry per Smart Playlist.
        // The Playlist ID is set as Primary. Per SQLite documentation, since this is INTEGER PRIMARY - it is the same as its rowid.
        let createTableSQL = """
            CREATE TABLE IF NOT EXISTS \(SMART_PLAYLIST_TABLE)
            (
                \(PLAYLIST_ID) INTEGER PRIMARY KEY NOT NULL,
                \(PLAYLIST_BASE_ID) INTEGER NOT NULL,
                \(FILTER_EXPRESSION) TEXT,
                FOREIGN KEY(\(PLAYLIST_ID)) REFERENCES \(MAIN_PLAYLIST_TABLE)(rowid)
            );
            """
        try prepareAndRunStatement (sqlString: createTableSQL)
    }
    
    private func createPlaylistAttributeTable () throws {
        // The PLAYLIST_ATTRIBUTE_TABLE (This table was added in version 2 of the db) has three columns:
        // 1.   The Playlist ID (key) - same as rowid of the Playlist in the Main Playlist Table.
        // 2.   The Playlist Last Play Time - string in ISO 8601 format, such as "2024-10-10T12:34:56Z".
        // 3.   The Playlist Create Time - string in ISO 860 format. This field was added in version 3 of the db.
        let createTableSQL = """
            CREATE TABLE IF NOT EXISTS \(PLAYLIST_ATTRIBUTE_TABLE)
            (
                \(PLAYLIST_ID) INTEGER PRIMARY KEY NOT NULL,
                \(PLAYLIST_LAST_PLAY_TIME) TEXT,
                \(PLAYLIST_CREATE_TIME) TEXT
            );
            """
        try prepareAndRunStatement (sqlString: createTableSQL)
    }

    private func createDbMetadataTable () throws {
        // The DB_METADATA_TABLE (This table was added in version 5 of the db) is a key-value pair table.
        // It has has two columns:
        // 1. METADATA_KEY - represents the key - as a string.
        // 2. METADATA_VALUE - represents the value - also as a string.
        let createTableSQL = """
            CREATE TABLE IF NOT EXISTS \(DB_METADATA_TABLE)
            (
                \(METADATA_KEY) TEXT PRIMARY KEY NOT NULL,
                \(METADATA_VALUE) TEXT
            );
            """
        try prepareAndRunStatement (sqlString: createTableSQL)
    }

    private func setMetadataValue (key: String, value: String) throws {
        let insertOrReplaceSQL = """
            INSERT OR REPLACE INTO \(DB_METADATA_TABLE)
                (\(METADATA_KEY), \(METADATA_VALUE))
                VALUES (?, ?);
            """
        let statement = try prepareStatement (sqlString: insertOrReplaceSQL)
        defer { sqlite3_finalize (statement) }

        try bindText (statement: statement, valueIndex: 1, value: key)
        try bindText (statement: statement, valueIndex: 2, value: value)

        try runStatement (statement: statement, normalReturn: SQLITE_DONE)
    }

    private func getMetadataValue (key: String) throws -> String? {
        let querySQL = "SELECT \(METADATA_VALUE) FROM \(DB_METADATA_TABLE) WHERE \(METADATA_KEY)=?;"
        let statement = try prepareStatement (sqlString: querySQL)
        defer { sqlite3_finalize (statement) }

        try bindText (statement: statement, valueIndex: 1, value: key)

        guard sqlite3_step (statement) == SQLITE_ROW else {
            return nil
        }

        guard let textValue = sqlite3_column_text (statement, 0) else {
            return nil
        }

        return String (cString: textValue)
    }

    private func setMetadataBool (key: String, value: Bool) throws {
        try setMetadataValue (key: key, value: value ? "true" : "false")
    }

    private func getMetadataBool (key: String, defaultValue: Bool = false) throws -> Bool {
        guard let value = try getMetadataValue (key: key) else {
            return defaultValue
        }

        return value == "true"
    }
    
    private func isPlayablePrimaryKeyUpgradeComplete () throws -> Bool {
        // Key needs to exist and set to false for the upgrade to proceed.
        // If the key does not exist, then assume that no upgrade is required.
        return try getMetadataBool (key: PLAYABLE_PRIMARY_KEYS_UPGRADED_TO_V5, defaultValue: true)
    }

    private func setPlayablePrimaryKeyUpgradeComplete () throws {
        try setMetadataBool (key: PLAYABLE_PRIMARY_KEYS_UPGRADED_TO_V5, value: true)
    }
    
    // Save an empty playlist, without any playables (for Static Playlist), or Filter Expression (for Smart/AutoGenerated Playlist)
    // Inserts a Playlist row in MAIN_PLAYLIST_TABLE.
    // Returns the rowid of the newly created Playlist.
    private func savePlaylist (dbKey: String, playlistType: PlaylistPersistentType) throws -> Int64 {
        let insertSQL = "INSERT INTO \(MAIN_PLAYLIST_TABLE) (\(PLAYLIST_NAME), \(PLAYLIST_TYPE)) VALUES (?, ?);"
        
        let insertStatement = try prepareStatement (sqlString: insertSQL)
        defer { sqlite3_finalize (insertStatement) }
        
        try bindText (statement: insertStatement, valueIndex: 1, value: dbKey)
        try bindText (statement: insertStatement, valueIndex: 2, value: playlistType.rawValue)
        
        try runStatement (statement: insertStatement, normalReturn: SQLITE_DONE)
        let playlistRowId = sqlite3_last_insert_rowid (db)
        
        return playlistRowId
    }
    
    // Save an empty Static Playlist by inserting a Playlist row in MAIN_PLAYLIST_TABLE of persistent type Static
    // Any Playables of the Playlist are entered in STATIC_PLAYLIST_TABLE.
    // Returns the rowid of the newly created Playlist.
    public func saveStaticPlaylist (dbKey: String) throws -> Int64 {
        return try savePlaylist (dbKey: dbKey, playlistType: PlaylistPersistentType.Static)
    }
    
    // Save an empty AppleMusic Playlist by inserting a Playlist row in MAIN_PLAYLIST_TABLE of persistent type AppleMusic
    // An AppleMusic Playlist is always empty, in that we do not store its Playables. These always come from Apple Music.
    // Its key (or mediaID) is stored as the Playlist Name, with a prefix that further identifies the AppleMusic Playlist.
    public func saveAppleMusicPlaylist (dbKey: String) throws -> Int64 {
        // Returns the rowid of the newly created Playlist.
        return try savePlaylist (dbKey: dbKey, playlistType: PlaylistPersistentType.AppleMusic)
    }
    
    // Save a Smart or AutoGenerated Playlist, optionally with a Filter Expression
    // A Playlist row is inserted in MAIN_PLAYLIST_TABLE of persistent type Smart.
    // The Base Playlist and Filter Expression are stored in SMART_PLAYLIST_TABLE.
    // Returns the rowid of the newly created Playlist.
    private func saveSmartOrAutoGeneratedPlaylist (dbKey: String, basePlaylistRowId: Int64, filterExpression: String, playlistType: PlaylistPersistentType) throws -> Int64 {
        try beginTransaction ()
        do {
            let playlistRowId = try savePlaylist (dbKey: dbKey, playlistType: playlistType)
            
            try insertSmartPlaylistRow (playlistRowId: playlistRowId, basePlaylistRowId: basePlaylistRowId, filterExpression: filterExpression)
            try commitTransaction ()
            
            return playlistRowId
        } catch let error {
            try rollbackTransaction ()
            throw error
        }
    }
    
    public func saveSmartPlaylist (dbKey: String, basePlaylistRowId: Int64, filterExpression: String) throws -> Int64 {
        return try saveSmartOrAutoGeneratedPlaylist (dbKey: dbKey, basePlaylistRowId: basePlaylistRowId, filterExpression: filterExpression, playlistType: PlaylistPersistentType.Smart)
    }
    
    public func saveAutoGeneratedPlaylist (dbKey: String, basePlaylistRowId: Int64, filterExpression: String) throws -> Int64 {
        return try saveSmartOrAutoGeneratedPlaylist (dbKey: dbKey, basePlaylistRowId: basePlaylistRowId, filterExpression: filterExpression, playlistType: PlaylistPersistentType.AutoGenerated)
    }

    // PlaylistRowId is the rowid of MAIN_PLAYLIST_TABLE
    private func getPlaylistRowId (playlistName: String?) throws -> Int64 {
        guard let playlistName = playlistName else  { return NIL_PLAYLIST_ID }
        if playlistName == ALL_PLAYLIST_NAME { return ALL_PLAYLIST_ID }
        
        let querySQL = "SELECT rowid FROM \(MAIN_PLAYLIST_TABLE) WHERE \(PLAYLIST_NAME)=?;"
        let queryStatement = try prepareStatement (sqlString: querySQL)
        defer { sqlite3_finalize (queryStatement) }
        
        try bindText (statement: queryStatement, valueIndex: 1, value: playlistName)

        try runStatement (statement: queryStatement, normalReturn: SQLITE_ROW)
        
        let playlistRowId = getPlaylistRowIdAt (statement: queryStatement, atIndex: 0)
        return playlistRowId
    }
    
    private func getPlaylistName (playlistRowId: Int64) throws -> String {
        if playlistRowId == ALL_PLAYLIST_ID { return ALL_PLAYLIST_NAME }
        
        let querySQL = "SELECT \(PLAYLIST_NAME) FROM \(MAIN_PLAYLIST_TABLE) WHERE rowid='\(playlistRowId)';"
        let queryStatement = try prepareStatement (sqlString: querySQL)
        defer { sqlite3_finalize (queryStatement) }
        
        try runStatement (statement: queryStatement, normalReturn: SQLITE_ROW)
        
        let playlistName = try getPlaylistNameAt (statement: queryStatement, atIndex: 0)
        return playlistName
    }
    
    // Only local playlists can be renamed.
    public func renameLocalPlaylist (key: String, newName: String) throws {
        let playlistRowId = try getPlaylistRowId (playlistName: key)

        let updateSQL = "UPDATE \(MAIN_PLAYLIST_TABLE) SET \(PLAYLIST_NAME)='\(newName)' WHERE rowid=\(playlistRowId);"
        try prepareAndRunStatement (sqlString: updateSQL)
    }
    
    private func getPlaylistRowIdAt (statement: OpaquePointer?, atIndex: Int32) -> Int64 {
        return sqlite3_column_int64 (statement, atIndex)
    }
    
    private func getPlaylistNameAt (statement: OpaquePointer?, atIndex: Int32) throws -> String {
        guard let textValue = sqlite3_column_text (statement, atIndex) else {
            throw ErrorPlaylistSQLite.InvalidPlaylistName ("PlaylistPersistentName is missing or invalid")
        }
        return String (cString: textValue)
    }
    
    private func getPlaylistTypeAt (statement: OpaquePointer?, atIndex: Int32) throws -> PlaylistPersistentType? {
        guard let textValue = sqlite3_column_text (statement, atIndex) else {
            throw ErrorPlaylistSQLite.InvalidPlaylistType ("PlaylistPersistentType is missing or invalid")
        }
        let stringValue = String (cString: textValue)
        return PlaylistPersistentType (rawValue: stringValue)
    }
    
    // Get the time field (such as last play time or create time) at the given index from the statement.
    // Assumption: The time field is stored as a TEXT in ISO 8601 format.
    private func getTimeFieldAt (statement: OpaquePointer?, atIndex: Int32) -> String? {
        guard let textValue = sqlite3_column_text (statement, atIndex) else {
            return nil
        }
        return String (cString: textValue)
    }
    
    private func getPlaylistAttributeRowIdAt (statement: OpaquePointer?, atIndex: Int32) -> Int64 {
        return sqlite3_column_int64 (statement, atIndex)
    }
    
    private func checkPlaylistAttributeRowId (playlistRowId: Int64) throws -> Int64? {
        let querySQL = "SELECT rowid FROM \(PLAYLIST_ATTRIBUTE_TABLE) WHERE \(PLAYLIST_ID)='\(playlistRowId)';"
        let queryStatement = try prepareStatement (sqlString: querySQL)
        defer { sqlite3_finalize (queryStatement) }
        
        if sqlite3_step (queryStatement) == SQLITE_ROW {
            let attributeRowId = getPlaylistAttributeRowIdAt (statement: queryStatement, atIndex: 0)
            return attributeRowId
        } else {
            return nil
        }
    }
    
    // Updates the "fieldName" field in the PLAYLIST_ATTRIBUTE_TABLE for the given playlistName to the current time.
    private func updatePlaylistTimeField (dbKey: String, fieldName: String) throws -> String {
        let now = Date ()
        let formatter = ISO8601DateFormatter ()
        // timeValue is a string in ISO 8601 format, such as "2024-10-10T12:34:56Z"
        let timeValue = formatter.string (from: now)
        
        let playlistRowId = try getPlaylistRowId (playlistName: dbKey)
        if playlistRowId <= 0 { return timeValue }     // returns the current time, even if the playlist does not exist.
        
        if let playlistAttributeRowId = try checkPlaylistAttributeRowId (playlistRowId: playlistRowId) {
            let updateSQL = "UPDATE \(PLAYLIST_ATTRIBUTE_TABLE) SET \(fieldName)='\(timeValue)' WHERE rowid=\(playlistAttributeRowId);"
            try prepareAndRunStatement (sqlString: updateSQL)
        } else {
            let insertSQL = """
                INSERT INTO \(PLAYLIST_ATTRIBUTE_TABLE)
                    (\(PLAYLIST_ID), \(fieldName))
                    VALUES (?,?);
                """
            
            let insertStatement = try prepareStatement (sqlString: insertSQL)
            defer { sqlite3_finalize (insertStatement) }
            
            try bindInt64 (statement: insertStatement, valueIndex: 1, value: playlistRowId)
            try bindText (statement: insertStatement, valueIndex: 2, value: timeValue)
            try runStatement (statement: insertStatement, normalReturn: SQLITE_DONE)
        }
        return timeValue
    }
    
    public func updatePlaylistLastPlayTime (dbKey: String) throws -> String {
        return try updatePlaylistTimeField (dbKey: dbKey, fieldName: PLAYLIST_LAST_PLAY_TIME)
    }
    
    public func updatePlaylistCreateTime (playlistName: String) throws -> String {
        return try updatePlaylistTimeField (dbKey: playlistName, fieldName: PLAYLIST_CREATE_TIME)
    }
    
    private func getFilterExpressionAt (statement: OpaquePointer?, atIndex: Int32) throws -> String {
        guard let textValue = sqlite3_column_text (statement, atIndex) else {
            throw ErrorPlaylistSQLite.InvalidFilterExpression ("FilterExpression Value is missing or invalid")
        }
        return String (cString: textValue)
    }
    
    private func getPlayableKeyAt (statement: OpaquePointer?, atIndex: Int32) throws -> String {
        guard let textValue = sqlite3_column_text (statement, atIndex) else {
            sqlite3_finalize (statement)
            throw ErrorPlaylistSQLite.InvalidPlayableKey ("Playable Key is missing or invalid")
        }
        return String (cString: textValue)
    }
    
    private func getOptionalTextAt (statement: OpaquePointer?, atIndex: Int32) -> String? {
        guard sqlite3_column_type (statement, atIndex) != SQLITE_NULL,
              let textValue = sqlite3_column_text (statement, atIndex) else {
            return nil
        }

        return String (cString: textValue)
    }
    
    private func getPlayableKey (playableRowID: Int64) throws -> PlayableKey {
        let querySQL = """
            SELECT \(PLAYABLE_PRIMARY_KEY), \(PLAYABLE_SECONDARY_ID)
                FROM \(CURRENT_MAIN_PLAYABLE_TABLE)
                WHERE rowid=\(playableRowID)
            """

        let queryStatement = try prepareStatement (sqlString: querySQL)
        defer { sqlite3_finalize (queryStatement) }

        try runStatement (statement: queryStatement, normalReturn: SQLITE_ROW)

        let primaryKey = try getPlayableKeyAt (statement: queryStatement, atIndex: 0)
        let secondaryID = getOptionalTextAt (statement: queryStatement, atIndex: 1)

        return PlayableKey (dbPrimaryKey: primaryKey, secondaryID: secondaryID)
    }

    private func getPlaylistType (playlistRowId: Int64) throws -> PlaylistPersistentType? {
        let querySQL = "SELECT \(PLAYLIST_TYPE) FROM \(MAIN_PLAYLIST_TABLE) WHERE rowid=\(playlistRowId)"
        
        let queryStatement = try prepareStatement (sqlString: querySQL)
        defer { sqlite3_finalize (queryStatement) }
        
        try runStatement (statement: queryStatement, normalReturn: SQLITE_ROW)
        
        let playlistType = try getPlaylistTypeAt (statement: queryStatement, atIndex: 0)
        return playlistType
    }
    
    public func deletePlaylist (dbKey: String) throws {
        let playlistRowId = try getPlaylistRowId (playlistName: dbKey)
        guard let playlistType = try getPlaylistType (playlistRowId: playlistRowId) else {
            throw ErrorPlaylistSQLite.InvalidPlaylistType ("PlaylistPersistentType is missing or invalid")
        }
        
        let playlistTable = playlistType == PlaylistPersistentType.Static ? STATIC_PLAYLIST_TABLE : SMART_PLAYLIST_TABLE
        
        // Begin an explicit transaction, since we are going operate on multiple tables.
        try beginTransaction ()
        do {
            let deleteSQL1 = "DELETE FROM \(playlistTable) WHERE \(PLAYLIST_ID)=\(playlistRowId);"
            try prepareAndRunStatement (sqlString: deleteSQL1)
            
            let deleteSQL2 = "DELETE FROM \(MAIN_PLAYLIST_TABLE) WHERE rowid=\(playlistRowId);"
            try prepareAndRunStatement (sqlString: deleteSQL2)
            
            let deleteSQL3 = "DELETE FROM \(PLAYLIST_ATTRIBUTE_TABLE) WHERE \(PLAYLIST_ID)=\(playlistRowId);"
            try prepareAndRunStatement (sqlString: deleteSQL3)
            
            try commitTransaction ()
        } catch let error {
            try rollbackTransaction ()
            throw error
        }
    }
    
    private func getPlayableRowIdAt (statement: OpaquePointer?, atIndex: Int32) -> Int64 {
        return sqlite3_column_int64 (statement, atIndex)
    }
    
    private func getPlayableRowId (playableKey: PlayableKey) throws -> Int64 {
        let querySQL = "SELECT rowid FROM \(CURRENT_MAIN_PLAYABLE_TABLE) WHERE \(PLAYABLE_PRIMARY_KEY)=?;"
        let queryStatement = try prepareStatement (sqlString: querySQL)
        defer { sqlite3_finalize (queryStatement) }
        
        let dbPrimaryKey = playableKey.getDbPrimaryKey ()
        try bindText (statement: queryStatement, valueIndex: 1, value: dbPrimaryKey)

        try runStatement (statement: queryStatement, normalReturn: SQLITE_ROW)
        let playableRowId = getPlayableRowIdAt (statement: queryStatement, atIndex: 0)
        return playableRowId
    }
    
    private func checkPlayableRowId (playableKey: PlayableKey) throws -> Int64? {
        let querySQL = "SELECT rowid FROM \(CURRENT_MAIN_PLAYABLE_TABLE) WHERE \(PLAYABLE_PRIMARY_KEY)=?;"
        let queryStatement = try prepareStatement (sqlString: querySQL)
        defer { sqlite3_finalize (queryStatement) }
        
        let dbPrimaryKey = playableKey.getDbPrimaryKey ()
        try bindText (statement: queryStatement, valueIndex: 1, value: dbPrimaryKey)

        if sqlite3_step (queryStatement) == SQLITE_ROW {
            let playableRowId = getPlayableRowIdAt (statement: queryStatement, atIndex: 0)
            return playableRowId
        } else {
            return nil
        }
    }

    private func bindNull (statement: OpaquePointer?, valueIndex: Int) throws {
        if sqlite3_bind_null (statement, Int32(valueIndex)) != SQLITE_OK {
            sqlite3_finalize (statement)

            let errorMessage = String (cString: sqlite3_errmsg(db)!)
            throw ErrorPlaylistSQLite.CannotBind (errorMessage)
        }
    }
    
    private func insertPlayable (playableKey: PlayableKey) throws {
        let insertSQL = """
            INSERT INTO \(CURRENT_MAIN_PLAYABLE_TABLE)
            (\(PLAYABLE_PRIMARY_KEY), \(PLAYABLE_SECONDARY_ID))
            VALUES (?, ?);
            """

        let insertStatement = try prepareStatement (sqlString: insertSQL)
        defer { sqlite3_finalize (insertStatement) }

        let dbPrimaryKey = playableKey.getDbPrimaryKey ()
        try bindText (statement: insertStatement, valueIndex: 1, value: dbPrimaryKey)

        if let secondaryID = playableKey.secondaryID {
            try bindText (statement: insertStatement, valueIndex: 2, value: secondaryID)
        } else {
            try bindNull (statement: insertStatement, valueIndex: 2)
        }

        try runStatement (statement: insertStatement, normalReturn: SQLITE_DONE)
    }
    
    private func getOrInsertPlayableRowId (playableKey: PlayableKey) throws -> Int64 {
        if let playableRowId = try checkPlayableRowId (playableKey: playableKey) {
            return playableRowId
        } else {
            try insertPlayable (playableKey: playableKey)
            return try getPlayableRowId (playableKey: playableKey)
        }
    }
    
    private func getPlayableCountAt (statement: OpaquePointer?, atIndex: Int32) -> Int32 {
        return sqlite3_column_int (statement, atIndex)
    }
    
    public func getPlayableCount (playableKey: PlayableKey) throws -> Int32? {
        let querySQL = "SELECT \(PLAYABLE_COUNT) FROM \(CURRENT_MAIN_PLAYABLE_TABLE) WHERE \(PLAYABLE_PRIMARY_KEY)=?;"
        let queryStatement = try prepareStatement (sqlString: querySQL)
        defer { sqlite3_finalize (queryStatement) }
        
        let dbPrimaryKey = playableKey.getDbPrimaryKey ()
        try bindText (statement: queryStatement, valueIndex: 1, value: dbPrimaryKey)

        if sqlite3_step (queryStatement) == SQLITE_ROW {
            let playableCount = getPlayableCountAt (statement: queryStatement, atIndex: 0)
            return playableCount
        } else {
            return nil
        }
    }
    
    public func updatePlayableCount (playableKey: PlayableKey, count: Int32) throws {
        let playableRowId = try getOrInsertPlayableRowId (playableKey: playableKey)
        let updateSQL = "UPDATE \(CURRENT_MAIN_PLAYABLE_TABLE) SET \(PLAYABLE_COUNT)='\(count)' WHERE rowid=\(playableRowId);"
        let updateStatement = try prepareStatement (sqlString: updateSQL)
        defer { sqlite3_finalize (updateStatement) }
        
        try runStatement (statement: updateStatement, normalReturn: SQLITE_DONE)
    }
    
    private func getPlayableLikeOrDislikeAt (statement: OpaquePointer?, atIndex: Int32) -> PlayableLikeOrDislike? {
        return PlayableLikeOrDislike (rawValue: Int (sqlite3_column_int (statement, atIndex)))
    }
    
    public func getPlayableLikeOrDislike (playableKey: PlayableKey) throws -> PlayableLikeOrDislike? {
        let querySQL = "SELECT \(PLAYABLE_LIKE_DISLIKE) FROM \(CURRENT_MAIN_PLAYABLE_TABLE) WHERE \(PLAYABLE_PRIMARY_KEY)=?;"
        let queryStatement = try prepareStatement (sqlString: querySQL)
        defer { sqlite3_finalize (queryStatement) }
        
        let dbPrimaryKey = playableKey.getDbPrimaryKey ()
        try bindText (statement: queryStatement, valueIndex: 1, value: dbPrimaryKey)

        if sqlite3_step (queryStatement) == SQLITE_ROW {
            let likeOrDislike = getPlayableLikeOrDislikeAt (statement: queryStatement, atIndex: 0)
            return likeOrDislike
        } else {
            return nil
        }
    }
    
    public func updatePlayableLikeOrDislike (playableKey: PlayableKey, likeOrDislike: PlayableLikeOrDislike) throws {
        let playableRowId = try getOrInsertPlayableRowId (playableKey: playableKey)
        let updateSQL = """
            UPDATE \(CURRENT_MAIN_PLAYABLE_TABLE)
                SET \(PLAYABLE_LIKE_DISLIKE)='\(likeOrDislike.rawValue)'
                WHERE rowid=\(playableRowId);
            """
        
        let updateStatement = try prepareStatement (sqlString: updateSQL)
        defer { sqlite3_finalize (updateStatement) }
        
        try runStatement (statement: updateStatement, normalReturn: SQLITE_DONE)
    }
    
    public func getPlayableLastPlayTime (playableKey: PlayableKey) throws -> String? {
        let querySQL = "SELECT \(PLAYABLE_LAST_PLAY_TIME) FROM \(CURRENT_MAIN_PLAYABLE_TABLE) WHERE \(PLAYABLE_PRIMARY_KEY)=?;"
        let queryStatement = try prepareStatement (sqlString: querySQL)
        defer { sqlite3_finalize (queryStatement) }
        
        let dbPrimaryKey = playableKey.getDbPrimaryKey ()
        try bindText (statement: queryStatement, valueIndex: 1, value: dbPrimaryKey)

        if sqlite3_step (queryStatement) == SQLITE_ROW {
            let lastPlayTime = getTimeFieldAt (statement: queryStatement, atIndex: 0)
            return lastPlayTime
        } else {
            return nil
        }
    }
    
    public func updatePlayableLastPlayTime (playableKey: PlayableKey) throws -> String {
        let now = Date ()
        let formatter = ISO8601DateFormatter ()
        // timeValue is a string in ISO 8601 format, such as "2024-10-10T12:34:56Z"
        let timeValue = formatter.string (from: now)
        
        let playableRowId = try getOrInsertPlayableRowId (playableKey: playableKey)
        if playableRowId <= 0 { return timeValue }     // returns the current time, even if the playable row is not created or found.
        
        let updateSQL = "UPDATE \(CURRENT_MAIN_PLAYABLE_TABLE) SET \(PLAYABLE_LAST_PLAY_TIME)='\(timeValue)' WHERE rowid=\(playableRowId);"
        try prepareAndRunStatement (sqlString: updateSQL)

        return timeValue
    }
    
    public func getLocalPlayableDateAdded (playableKey: PlayableKey) throws -> String? {
        guard playableKey.dbSource == .LOCAL_FOLDER else { return nil }
        
        guard let playableRowId = try checkPlayableRowId (playableKey: playableKey) else { return nil }
        let querySQL = "SELECT \(LOCAL_PLAYABLE_DATE_ADDED) FROM \(LOCAL_PLAYABLE_ATTRIBUTE_TABLE) WHERE \(PLAYABLE_ID)=\(playableRowId);"
        let queryStatement = try prepareStatement (sqlString: querySQL)
        defer { sqlite3_finalize (queryStatement) }
        
        if sqlite3_step (queryStatement) == SQLITE_ROW {
            let dateAdded = getTimeFieldAt (statement: queryStatement, atIndex: 0)
            return dateAdded
        } else {
            return nil
        }
    }
    
    @discardableResult
    public func updateLocalPlayableDateAdded (playableKey: PlayableKey) throws -> String {
        let now = Date ()
        let formatter = ISO8601DateFormatter ()
        // timeValue is a string in ISO 8601 format, such as "2024-10-10T12:34:56Z"
        let timeValue = formatter.string (from: now)
        
        let playableRowId = try getOrInsertPlayableRowId (playableKey: playableKey)
        if playableRowId <= 0 { return timeValue }     // returns the current time, even if the playable row is not created or found.
        
        let insertOrReplaceSQL = """
            INSERT OR REPLACE INTO \(LOCAL_PLAYABLE_ATTRIBUTE_TABLE)
                (\(PLAYABLE_ID), \(LOCAL_PLAYABLE_DATE_ADDED))
                VALUES (?, ?);
            """
        let statement = try prepareStatement (sqlString: insertOrReplaceSQL)
        defer { sqlite3_finalize (statement) }

        try bindInt64 (statement: statement, valueIndex: 1, value: playableRowId)
        try bindText (statement: statement, valueIndex: 2, value: timeValue)
        
        try runStatement (statement: statement, normalReturn: SQLITE_DONE)
        
        return timeValue
    }
    
    public func getLocalPlayableOverrideAttributes (playableKey: PlayableKey) throws -> String? {
        guard playableKey.dbSource == .LOCAL_FOLDER else { return nil }
        
        guard let playableRowId = try checkPlayableRowId (playableKey: playableKey) else { return nil }
        let querySQL = "SELECT \(LOCAL_PLAYABLE_ATTRIBUTES) FROM \(LOCAL_PLAYABLE_ATTRIBUTE_TABLE) WHERE \(PLAYABLE_ID)=\(playableRowId);"
        let queryStatement = try prepareStatement (sqlString: querySQL)
        defer { sqlite3_finalize (queryStatement) }
        
        if sqlite3_step (queryStatement) == SQLITE_ROW {
            let overrideAttributes = getOptionalTextAt (statement: queryStatement, atIndex: 0)
            return overrideAttributes
        } else {
            return nil
        }
    }
    
    public func updateLocalPlayableOverrideAttributes (playableKey: PlayableKey, overrideAttributes: String) throws {
        let playableRowId = try getOrInsertPlayableRowId (playableKey: playableKey)
        if playableRowId <= 0 { return }
        
        let insertOrReplaceSQL = """
            INSERT OR REPLACE INTO \(LOCAL_PLAYABLE_ATTRIBUTE_TABLE)
                (\(PLAYABLE_ID), \(LOCAL_PLAYABLE_ATTRIBUTES))
                VALUES (?, ?);
            """
        let statement = try prepareStatement (sqlString: insertOrReplaceSQL)
        defer { sqlite3_finalize (statement) }

        try bindInt64 (statement: statement, valueIndex: 1, value: playableRowId)
        try bindText (statement: statement, valueIndex: 2, value: overrideAttributes)
        
        try runStatement (statement: statement, normalReturn: SQLITE_DONE)
    }
    
    public func addStaticPlaylistPlayable (dbKey: String, playableKey: PlayableKey) throws {
        try beginTransaction ()
        
        do {
            let playlistRowId = try getPlaylistRowId (playlistName: dbKey)
            let playableRowId = try getOrInsertPlayableRowId (playableKey: playableKey)
            let insertSQL = "INSERT INTO \(STATIC_PLAYLIST_TABLE) (\(PLAYLIST_ID), \(PLAYABLE_ID)) VALUES (?, ?);"
            
            let insertStatement = try prepareStatement (sqlString: insertSQL)
            defer { sqlite3_finalize (insertStatement) }
            
            try bindInt64 (statement: insertStatement, valueIndex: 1, value: playlistRowId)
            try bindInt64 (statement: insertStatement, valueIndex: 2, value: playableRowId)
            try runStatement (statement: insertStatement, normalReturn: SQLITE_DONE)
            
            try commitTransaction ()
        } catch let error {
            try rollbackTransaction ()
            throw error
        }
    }
    
    // Remove a playable from given static playlist. Does not delete the playable.
    public func removeStaticPlaylistPlayable (dbKey: String, playableKey: PlayableKey) throws {
        let playlistRowId = try getPlaylistRowId (playlistName: dbKey)
        let playableRowId = try getPlayableRowId (playableKey: playableKey)
        let deleteSQL = "DELETE FROM \(STATIC_PLAYLIST_TABLE) WHERE \(PLAYLIST_ID)='\(playlistRowId)' AND \(PLAYABLE_ID)='\(playableRowId)';"
        
        let deleteStatement = try prepareStatement (sqlString: deleteSQL)
        defer { sqlite3_finalize (deleteStatement) }
        
        try runStatement (statement: deleteStatement, normalReturn: SQLITE_DONE)
    }
    
    // Delete a playable by its key.
    // This is valid to do currently only for a FolderPlaylist.
    public func deletePlayable (playableKey: PlayableKey) throws {
        try beginTransaction ()
        do {
            let playableRowId = try getPlayableRowId (playableKey: playableKey)
            
            // First remove all its references
            try deletePlayableReferencesFromStaticPlaylistTable (rowId: playableRowId)
            try deletePlayableReferencesFromLocalPlayableAttributeTable (rowId: playableRowId)

            // Now delete the playable
            try deletePlayableFromMainPlayableTable (rowId: playableRowId)
            
            try commitTransaction ()
        } catch {
            try rollbackTransaction ()
            throw error
        }
    }
    
    private func insertSmartPlaylistRow (playlistRowId: Int64, basePlaylistRowId: Int64, filterExpression: String) throws {
        let insertSQL = """
            INSERT INTO \(SMART_PLAYLIST_TABLE)
                (\(PLAYLIST_ID), \(PLAYLIST_BASE_ID), \(FILTER_EXPRESSION))
                VALUES (?, ?, ?);
            """
        
        let insertStatement = try prepareStatement (sqlString: insertSQL)
        defer { sqlite3_finalize (insertStatement) }
        
        try bindInt64 (statement: insertStatement, valueIndex: 1, value: playlistRowId)
        try bindInt64 (statement: insertStatement, valueIndex: 2, value: basePlaylistRowId)
        try bindText (statement: insertStatement, valueIndex: 3, value: filterExpression)
        try runStatement (statement: insertStatement, normalReturn: SQLITE_DONE)
    }
    
    public func updateSmartPlaylistFilterExpression (dbKey: String, filterExpression: String?) throws {
        let playlistRowId = try getPlaylistRowId (playlistName: dbKey)
        let filterExpression = filterExpression ?? ""
        let updateSQL = """
            UPDATE \(SMART_PLAYLIST_TABLE)
                SET \(FILTER_EXPRESSION)='\(filterExpression)'
                WHERE \(PLAYLIST_ID)=\(playlistRowId);
            """
        
        let updateStatement = try prepareStatement (sqlString: updateSQL)
        defer { sqlite3_finalize (updateStatement) }
        
        try runStatement (statement: updateStatement, normalReturn: SQLITE_DONE)
    }
    
    private func loadStaticPlaylist (staticPlaylist: PersistentStaticPlaylist, playlistRowId: Int64, allPlaylist: Playlist) throws {
        let querySQL = "SELECT \(PLAYABLE_ID) FROM \(STATIC_PLAYLIST_TABLE) WHERE \(PLAYLIST_ID) = \(playlistRowId);"
        let queryStatement = try prepareStatement (sqlString: querySQL)
        defer { sqlite3_finalize (queryStatement) }

        while sqlite3_step (queryStatement) == SQLITE_ROW {
            let playableRowId = getPlayableRowIdAt (statement: queryStatement, atIndex: 0)
            let playableKey = try getPlayableKey (playableRowID: playableRowId)
            if let playable = allPlaylist.getPlayableFor (playableKey: playableKey) {
                staticPlaylist.addPlayableOnLoad (playable: playable)
            }
        }
    }
    
    private func loadSmartPlaylist (smartPlaylist: PersistentSmartPlaylist, playlistRowId: Int64, playlistDict: [Int64: Playlist], allPlaylist: Playlist) throws {
        let querySQL = """
            SELECT \(PLAYLIST_BASE_ID), \(FILTER_EXPRESSION)
                FROM \(SMART_PLAYLIST_TABLE)
                WHERE \(PLAYLIST_ID) = \(playlistRowId);
            """
        
        let queryStatement = try prepareStatement (sqlString: querySQL)
        defer { sqlite3_finalize (queryStatement) }
        
        try runStatement (statement: queryStatement, normalReturn: SQLITE_ROW)
        let playlistBaseId = getPlaylistRowIdAt (statement: queryStatement, atIndex: 0)
        let filterExpression = try getFilterExpressionAt (statement: queryStatement, atIndex: 1)
    
        let basePlaylist = playlistBaseId == ALL_PLAYLIST_ID ? allPlaylist : playlistDict[playlistBaseId]
        smartPlaylist.setBasePlaylistOnLoad (basePlaylist: basePlaylist)
        smartPlaylist.setFilterExpressionOnLoad (filterExpression: filterExpression)
    }
    
    // Essentially a clone of loadSmartPlaylist, but for AutoGenerated Playlists.
    private func loadAutoGeneratedPlaylist (autoGeneratedPlaylist: PersistentAutoGeneratedPlaylist, playlistRowId: Int64, playlistDict: [Int64: Playlist], allPlaylist: Playlist) throws {
        let querySQL = """
                SELECT \(PLAYLIST_BASE_ID), \(FILTER_EXPRESSION)
                    FROM \(SMART_PLAYLIST_TABLE)
                    WHERE \(PLAYLIST_ID) = \(playlistRowId);
                """
        
        let queryStatement = try prepareStatement (sqlString: querySQL)
        defer { sqlite3_finalize (queryStatement) }
        
        try runStatement (statement: queryStatement, normalReturn: SQLITE_ROW)
        let playlistBaseId = getPlaylistRowIdAt (statement: queryStatement, atIndex: 0)
        let filterExpression = try getFilterExpressionAt (statement: queryStatement, atIndex: 1)
    
        let basePlaylist = playlistBaseId == ALL_PLAYLIST_ID ?
                allPlaylist : playlistDict[playlistBaseId] ??
                allPlaylist     // if playlistDict[playlistBaseId] is nil, then revert to the AllPlaylist

        autoGeneratedPlaylist.setBasePlaylistOnLoad (basePlaylist: basePlaylist)
        autoGeneratedPlaylist.setFilterExpressionOnLoad (filterExpression: filterExpression)
    }
    
    private func loadPlaylistAttributes (playlist: Playlist, playlistRowId: Int64) throws -> (lastPlayTime: String?, createTime: String?) {
        let querySQL = """
            SELECT \(PLAYLIST_LAST_PLAY_TIME), \(PLAYLIST_CREATE_TIME)
                FROM \(PLAYLIST_ATTRIBUTE_TABLE)
                WHERE \(PLAYLIST_ID)='\(playlistRowId)';
            """
        
        let queryStatement = try prepareStatement (sqlString: querySQL)
        defer { sqlite3_finalize (queryStatement) }

        var createTime: String?
        var lastPlayTime: String?
        while sqlite3_step (queryStatement) == SQLITE_ROW {
            lastPlayTime = getTimeFieldAt (statement: queryStatement, atIndex: 0)
            createTime = getTimeFieldAt (statement: queryStatement, atIndex: 1)
        }
        return (lastPlayTime, createTime)
    }
    
    // Load the playlists from the Db, and return as a dictionary keyed on the Playlist's name
    public func loadPlaylists (allPlaylist: Playlist, loadAppleMusicPlaylists: Bool) throws -> [String: Playlist] {
        var playlistIDDict = [Int64: Playlist] ()    // Dictionary to hold all the playlists, keyed on Playlist's Persistent ID.
        
        let querySQL = "SELECT rowid, \(PLAYLIST_NAME), \(PLAYLIST_TYPE) FROM \(MAIN_PLAYLIST_TABLE);"
        let queryStatement = try prepareStatement (sqlString: querySQL)
        defer { sqlite3_finalize (queryStatement) }

        // Round 1 - load all the playlists
        while sqlite3_step (queryStatement) == SQLITE_ROW {
            let playlistRowId = getPlaylistRowIdAt (statement: queryStatement, atIndex: 0)
            
            let playlistName = try getPlaylistNameAt (statement: queryStatement, atIndex: 1)
            guard let playlistType = try getPlaylistTypeAt (statement: queryStatement, atIndex: 2) else {
                throw ErrorPlaylistSQLite.InvalidPlaylistType ("Playlist Type is missing or invalid")
            }
            
            var playlist: Playlist?
            switch playlistType {
            case .Static:
                // Create an empty Static Playlist, with no Playables
                playlist = try PersistentStaticPlaylist (playlistDb: self, name: playlistName, description: STATIC_PLAYLIST_DESCRIPTION, loading: true)
            case .Smart:
                // Create an empty Smart Playlist, with no Base Playlist or Filter Expression
                playlist = try PersistentSmartPlaylist (playlistDb: self, name: playlistName, description: SMART_PLAYLIST_DESCRIPTION)
            case .AutoGenerated:
                // Create an empty AutoGenerated Playlist, with no Base Playlist or Filter Expression
                playlist = try PersistentAutoGeneratedPlaylist (playlistDb: self, name: playlistName, description: AUTO_GENERATED_PLAYLIST_DESCRIPTION)
            case .AppleMusic:
                if loadAppleMusicPlaylists {
                    let key = getAppleMusicPlaylistKeyWithoutPrefix (keyWithPrefix: playlistName)
                    playlist = try PersistentAppleMusicPlaylist (playlistDb: self, key: key, description: APPLE_MUSIC_PLAYLIST_DESCRIPTION)
                }
            }
            if let playlist = playlist {
                playlist.set (persistentID: playlistRowId)  // Set the Persistent ID of the Playlist
                playlistIDDict[playlistRowId] = playlist
            }
        }
        
        // Round 2 - load data and attributes for each playlist in playlistDict1
        var playlistNameDict = [String: Playlist] ()   // Dictionary to hold all the playlists, keyed on Playlist's name.
        
        for (playlistRowId, playlist) in playlistIDDict {
            let dictKey = playlist.getDbKey ()
            
            // load data for the playlist
            if let staticPlaylist = playlist as? PersistentStaticPlaylist {
                try loadStaticPlaylist (staticPlaylist: staticPlaylist, playlistRowId: playlistRowId, allPlaylist: allPlaylist)
            }
            else if let smartPlaylist = playlist as? PersistentSmartPlaylist {
                try loadSmartPlaylist (smartPlaylist: smartPlaylist, playlistRowId: playlistRowId, playlistDict: playlistIDDict, allPlaylist: allPlaylist)
            }
            else if let autoGeneratedPlaylist = playlist as? PersistentAutoGeneratedPlaylist {
                try loadAutoGeneratedPlaylist (autoGeneratedPlaylist: autoGeneratedPlaylist, playlistRowId: playlistRowId, playlistDict: playlistIDDict, allPlaylist: allPlaylist)
            }
            else if playlist is PersistentAppleMusicPlaylist {
                // Nothing to do. An AppleMusic Playlist's data is loaded later using the Apple Music API.
            } else {
                AppLog.error ("Unexpected playlist type")
            }
            
            
            // load attributes for the playlist
            let (lastPlayTime, createTime) = try loadPlaylistAttributes (playlist: playlist, playlistRowId: playlistRowId)
            playlist.set (lastPlayTime: lastPlayTime)
            playlist.set (createTime: createTime)
            
            playlistNameDict[dictKey] = playlist
        }
        
        return playlistNameDict
    }
}
