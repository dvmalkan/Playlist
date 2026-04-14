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
fileprivate let DATABASE_VERSION = 4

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

@available(macOS 12.0, *)
@available(iOS 15.0, *)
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
@available(macOS 12.0, *)
@available(iOS 15.0, *)
public class PlaylistDb {
    // Mark it as an unsafe shared instance, to avoid compilation error.
    // We need to determine if this is safe, or we need to make all "write" calls thread-safe.
    // We expect two types of write calls:
    // (1) Calls which store playlists. This is what we have currently.
    // (2) Calls which profile user behavior, essentially in the form of R/W properties. Such as Playable count.
    // The first is largely safe, since all edits to Playlist is expected to be done through the primary user-interface, i.e. the
    // primary device (such as an iPhone). No edits will be supported from the secondary device (CarPlay).
    nonisolated(unsafe) private static var sharedInstance: PlaylistDb?
    
    var dbURL: URL
    var db: OpaquePointer?
    
    private let MAIN_PLAYLIST_TABLE = "main_playlist_table"
    private let STATIC_PLAYLIST_TABLE = "static_playlist_table"
    private let DYNAMIC_PLAYLIST_TABLE = "dynamic_playlist_table"
    private let PLAYLIST_ATTRIBUTE_TABLE = "playlist_attribute_table"
    private let MAIN_PLAYABLE_TABLE = "main_playable_table"
    private let MAIN_PLAYABLE_TABLE_V2 = "main_playable_table_v2"
    private let CURRENT_MAIN_PLAYABLE_TABLE = "main_playable_table_v2"
    private let PLAYLIST_ID = "playlist_id"
    private let PLAYLIST_NAME = "playlist_name"
    private let PLAYLIST_BASE_ID = "playlist_base_id"
    private let PLAYLIST_TYPE = "playlist_type"
    private let PLAYLIST_CREATE_TIME = "playlist_create_time"
    private let PLAYLIST_LAST_PLAY_TIME = "playlist_last_play_time"
    private let PLAYABLE_ID = "playable_id"
    private let PLAYABLE_NAME = "playable_name"
    private let PLAYABLE_COUNT = "playable_count"
    private let PLAYABLE_LIKE_DISLIKE = "playable_like_dislike"
    private let PLAYABLE_LAST_PLAY_TIME = "playable_last_play_time"
    private let FILTER_EXPRESSION = "filter_expression"
    
    init (dbURL: URL) {
        self.dbURL = dbURL
    }
    
    public static func initShared (dbURL: URL) -> PlaylistDb {
        if nil == sharedInstance {
            sharedInstance = PlaylistDb (dbURL: dbURL)
        }
        
        return sharedInstance!
    }
    
    public static func shared () -> PlaylistDb {
        return sharedInstance!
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
                // If the user version is less than DATABASE_VERSION, we need to update the database schema
                AppLog.info ("Updating database schema to version \(DATABASE_VERSION) from version \(userVersion)")
                if userVersion < 1 {
                    try alterToDbVersion1 ()
                }
                if userVersion < 2 {
                    try alterToDbVersion2 ()
                } else if userVersion < 3 {
                    try alterToDbVersion3 ()
                } else if userVersion < 4 {
                    try alterToDbVersion4 ()
                }
                
                // Set the user version to DATABASE_VERSION
                setUserVersion (version: DATABASE_VERSION)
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
        try runStatement (statement: statement, normalReturn: SQLITE_ROW)
        version = Int (sqlite3_column_int (statement, 0))

        sqlite3_finalize (statement)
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

    private func createTables () throws {
        try createMainPlaylistTable ()
        try createMainPlayableTable ()
        try createStaticPlaylistTable ()
        try createDynamicPlaylistTable ()
        try createPlaylistAttributeTable ()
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
            throw ErrorPlaylistSQLite.CannotBind(errorMessage)
        }
    }
    
    // https://www.sqlite.org/c3ref/bind_blob.html
    private func bindInt32 (statement: OpaquePointer?, valueIndex: Int, value: Int32) throws {
        if sqlite3_bind_int (statement, Int32(valueIndex), value) != SQLITE_OK {
            sqlite3_finalize (statement)
            
            let errorMessage = String (cString: sqlite3_errmsg (db)!)
            throw ErrorPlaylistSQLite.CannotBind(errorMessage)
        }
    }
    
    private func bindInt64 (statement: OpaquePointer?, valueIndex: Int, value: Int64) throws {
        if sqlite3_bind_int64 (statement, Int32(valueIndex), value) != SQLITE_OK {
            sqlite3_finalize (statement)
            
            let errorMessage = String (cString: sqlite3_errmsg (db)!)
            throw ErrorPlaylistSQLite.CannotBind(errorMessage)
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
        //  2. The Playlist Type - whether Static or Dynamic or AutoGenerated or AppleMusic.
        // The rowid of the table is implicitly the Playlist's Persistent ID. The id of a deleted row is never reused.
        let createTableSQL = "CREATE TABLE IF NOT EXISTS \(MAIN_PLAYLIST_TABLE)(\(PLAYLIST_NAME) TEXT UNIQUE NOT NULL, \(PLAYLIST_TYPE) TEXT);"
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
        // The MAIN_PLAYABLE_TABLE_V2 has three columns:
        //  1. The Playable Name (key). All Playables need to have unique names.
        //  2. The Count - The number of times the Playable has been played to completion,
        //  3. The LikeOrDislike - A 3-state flag: 0 = Neither like or dislike (default state), 1 = Like, 2 = Dislike
        // The rowid of the table is implicitly the Playables's Persistent ID. The id of a deleted row is never reused.
        let createTableSQL = "CREATE TABLE IF NOT EXISTS \(MAIN_PLAYABLE_TABLE_V2)(\(PLAYABLE_NAME) TEXT UNIQUE NOT NULL, \(PLAYABLE_COUNT) INTEGER DEFAULT 0, \(PLAYABLE_LIKE_DISLIKE) INTEGER DEFAULT 0, \(PLAYABLE_LAST_PLAY_TIME) TEXT);"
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
    
    private func createStaticPlaylistTable () throws {
        // The STATIC_PLAYLIST_TABLE has two columns:
        // 1.   The Playlist ID (same as rowid of the Playlist in the Main Playlist Table).
        // 2.   The Playable ID - represents a playable in the Static Playlist's list of Playables.
        //      Same as rowid in CURRENT_MAIN_PLAYABLE_TABLE.
        // The combination of Playlist ID & Playable ID is the table key.
        // There are as many rows associated with one Playlist ID, as there are Playables in the Static Playlist.
        // Note that we ask SQLite to not create a rowid, since we do not need it (yet). This helps optimize the table management.
        let createTableSQL = "CREATE TABLE IF NOT EXISTS \(STATIC_PLAYLIST_TABLE)(\(PLAYLIST_ID) INTEGER, \(PLAYABLE_ID) INTEGER, PRIMARY KEY(\(PLAYLIST_ID), \(PLAYABLE_ID)) FOREIGN KEY(\(PLAYLIST_ID)) REFERENCES \(MAIN_PLAYLIST_TABLE)(rowid) FOREIGN KEY(\(PLAYABLE_ID)) REFERENCES \(CURRENT_MAIN_PLAYABLE_TABLE)(rowid)) WITHOUT ROWID;"
        try prepareAndRunStatement (sqlString: createTableSQL)
    }
    
    private func createDynamicPlaylistTable () throws {
        // The DYNAMIC_PLAYLIST_TABLE has two columns:
        // 1.   The Playlist ID (key) - same as rowid of the Playlist in the Main Playlist Table
        // 2.   The Base Playlist ID (normally, the same as rowid of the Playlist in the Main Playlist Table).
        //          If the ID is -1, then it implies AllPlaylist. The AllPlaylist is not stored in the Db.
        // 3.   The Filter Expression of the Dynamic Playlist.
        // There is exactly one entry per Dynamic Playlist.
        // The Playlist ID is set as Primary. Per SQLite documentation, since this is INTEGER PRIMARY - it is the same as its rowid.
        let createTableSQL = "CREATE TABLE IF NOT EXISTS \(DYNAMIC_PLAYLIST_TABLE)(\(PLAYLIST_ID) INTEGER PRIMARY KEY NOT NULL, \(PLAYLIST_BASE_ID) INTEGER NOT NULL, \(FILTER_EXPRESSION) TEXT, FOREIGN KEY(\(PLAYLIST_ID)) REFERENCES \(MAIN_PLAYLIST_TABLE)(rowid));"
        try prepareAndRunStatement (sqlString: createTableSQL)
    }
    
    private func createPlaylistAttributeTable () throws {
        // The PLAYLIST_ATTRIBUTE_TABLE (This table was added in version 2 of the db) has three columns:
        // 1.   The Playlist ID (key) - same as rowid of the Playlist in the Main Playlist Table.
        // 2.   The Playlist Last Play Time - stored as a string in ISO 8601 format, such as "2024-10-10T12:34:56Z".
        // 3.   The Playlist Create Time - stored as a string in ISO 860 format. This field was added in version 3 of the db.
        let createTableSQL = "CREATE TABLE IF NOT EXISTS \(PLAYLIST_ATTRIBUTE_TABLE)(\(PLAYLIST_ID) INTEGER PRIMARY KEY NOT NULL, \(PLAYLIST_LAST_PLAY_TIME) TEXT, \(PLAYLIST_CREATE_TIME) TEXT);"
        try prepareAndRunStatement (sqlString: createTableSQL)
    }

    
    // Save an empty playlist, without any playables (for Static Playlist), or Filter Expression (for Dynamic/AutoGenerated Playlist)
    // Inserts a Playlist row in MAIN_PLAYLIST_TABLE.
    // Returns the rowid of the newly created Playlist.
    private func savePlaylist (dbKey: String, playlistType: PlaylistPersistentType) throws -> Int64 {
        let insertSQL = "INSERT INTO \(MAIN_PLAYLIST_TABLE) (\(PLAYLIST_NAME), \(PLAYLIST_TYPE)) VALUES (?, ?);"
        
        let insertStatement = try prepareStatement (sqlString: insertSQL)
        defer { sqlite3_finalize (insertStatement) }
        
        try bindText (statement: insertStatement, valueIndex: 1, value: dbKey)
        try bindText (statement: insertStatement, valueIndex: 2, value: playlistType.rawValue)
        
        try runStatement (statement: insertStatement, normalReturn: SQLITE_DONE)
        let playlistId = sqlite3_last_insert_rowid (db)
        
        return playlistId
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
    
    // Save a Dynamic or AutoGenerated Playlist, optionally with a Filter Expression
    // A Playlist row is inserted in MAIN_PLAYLIST_TABLE of persistent type Dynamic.
    // The Base Playlist and Filter Expression are stored in DYNAMIC_PLAYLIST_TABLE.
    // Returns the rowid of the newly created Playlist.
    private func saveDynamicOrAutoGeneratedPlaylist (dbKey: String, basePlaylistId: Int64, filterExpression: String, playlistType: PlaylistPersistentType) throws -> Int64 {
        try beginTransaction ()
        do {
            let playlistId = try savePlaylist (dbKey: dbKey, playlistType: playlistType)
            
            try insertDynamicPlaylistRow (playlistId: playlistId, basePlaylistId: basePlaylistId, filterExpression: filterExpression)
            try commitTransaction ()
            
            return playlistId
        } catch let error {
            try rollbackTransaction ()
            throw error
        }
    }
    
    public func saveDynamicPlaylist (dbKey: String, basePlaylistId: Int64, filterExpression: String) throws -> Int64 {
        return try saveDynamicOrAutoGeneratedPlaylist (dbKey: dbKey, basePlaylistId: basePlaylistId, filterExpression: filterExpression, playlistType: PlaylistPersistentType.Dynamic)
    }
    
    public func saveAutoGeneratedPlaylist (dbKey: String, basePlaylistId: Int64, filterExpression: String) throws -> Int64 {
        return try saveDynamicOrAutoGeneratedPlaylist (dbKey: dbKey, basePlaylistId: basePlaylistId, filterExpression: filterExpression, playlistType: PlaylistPersistentType.AutoGenerated)
    }

    // PlaylistId is the rowid of MAIN_PLAYLIST_TABLE
    private func getPlaylistId (playlistName: String?) throws -> Int64 {
        guard let playlistName = playlistName else  { return NIL_PLAYLIST_ID }
        if playlistName == ALL_PLAYLIST_NAME { return ALL_PLAYLIST_ID }
        
        let querySQL = "SELECT rowid FROM \(MAIN_PLAYLIST_TABLE) WHERE \(PLAYLIST_NAME)='\(playlistName)';"
        let queryStatement = try prepareStatement (sqlString: querySQL)
        defer { sqlite3_finalize (queryStatement) }
        
        try runStatement (statement: queryStatement, normalReturn: SQLITE_ROW)
        
        let playlistId = getPlaylistIdAt (statement: queryStatement, atIndex: 0)
        return playlistId
    }
    
    private func getPlaylistName (playlistId: Int64) throws -> String {
        if playlistId == ALL_PLAYLIST_ID { return ALL_PLAYLIST_NAME }
        
        let querySQL = "SELECT \(PLAYLIST_NAME) FROM \(MAIN_PLAYLIST_TABLE) WHERE rowid='\(playlistId)';"
        let queryStatement = try prepareStatement (sqlString: querySQL)
        defer { sqlite3_finalize (queryStatement) }
        
        try runStatement (statement: queryStatement, normalReturn: SQLITE_ROW)
        
        let playlistName = try getPlaylistNameAt (statement: queryStatement, atIndex: 0)
        return playlistName
    }
    
    // Only local playlists can be renamed.
    public func renameLocalPlaylist (key: String, newName: String) throws {
        let playlistId = try getPlaylistId (playlistName: key)

        let updateSQL = "UPDATE \(MAIN_PLAYLIST_TABLE) SET \(PLAYLIST_NAME)='\(newName)' WHERE rowid=\(playlistId);"
        try prepareAndRunStatement (sqlString: updateSQL)
    }
    
    private func getPlaylistIdAt (statement: OpaquePointer?, atIndex: Int32) -> Int64 {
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
    
    private func checkPlaylistAttributeRowId (playlistId: Int64) throws -> Int64? {
        let querySQL = "SELECT rowid FROM \(PLAYLIST_ATTRIBUTE_TABLE) WHERE \(PLAYLIST_ID)='\(playlistId)';"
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
        
        let playlistId = try getPlaylistId (playlistName: dbKey)
        if playlistId <= 0 { return timeValue }     // returns the current time, even if the playlist does not exist.
        
        if let playlistAttributeRowId = try checkPlaylistAttributeRowId (playlistId: playlistId) {
            let updateSQL = "UPDATE \(PLAYLIST_ATTRIBUTE_TABLE) SET \(fieldName)='\(timeValue)' WHERE rowid=\(playlistAttributeRowId);"
            try prepareAndRunStatement (sqlString: updateSQL)
        } else {
            let insertSQL = "INSERT INTO \(PLAYLIST_ATTRIBUTE_TABLE) (\(PLAYLIST_ID), \(fieldName)) VALUES (?,?);"
            
            let insertStatement = try prepareStatement (sqlString: insertSQL)
            defer { sqlite3_finalize (insertStatement) }
            
            try bindInt64 (statement: insertStatement, valueIndex: 1, value: playlistId)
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
    
    private func getPlayableNameAt (statement: OpaquePointer?, atIndex: Int32) throws -> String {
        guard let textValue = sqlite3_column_text (statement, atIndex) else {
            sqlite3_finalize (statement)
            throw ErrorPlaylistSQLite.InvalidPlayableName ("Playable Name is missing or invalid")
        }
        return String (cString: textValue)
    }
    
    private func getPlayableName (playableId: Int64) throws -> String {
        let querySQL = "SELECT \(PLAYABLE_NAME) FROM \(CURRENT_MAIN_PLAYABLE_TABLE) WHERE rowid=\(playableId)"
        
        let queryStatement = try prepareStatement (sqlString: querySQL)
        defer { sqlite3_finalize (queryStatement) }
        
        try runStatement (statement: queryStatement, normalReturn: SQLITE_ROW)
        
        let playableName = try getPlayableNameAt (statement: queryStatement, atIndex: 0)
        return playableName
    }

    private func getPlaylistType (playlistId: Int64) throws -> PlaylistPersistentType? {
        let querySQL = "SELECT \(PLAYLIST_TYPE) FROM \(MAIN_PLAYLIST_TABLE) WHERE rowid=\(playlistId)"
        
        let queryStatement = try prepareStatement (sqlString: querySQL)
        defer { sqlite3_finalize (queryStatement) }
        
        try runStatement (statement: queryStatement, normalReturn: SQLITE_ROW)
        
        let playlistType = try getPlaylistTypeAt (statement: queryStatement, atIndex: 0)
        return playlistType
    }
    
    public func deletePlaylist (dbKey: String) throws {
        let playlistId = try getPlaylistId (playlistName: dbKey)
        guard let playlistType = try getPlaylistType (playlistId: playlistId) else {
            throw ErrorPlaylistSQLite.InvalidPlaylistType ("PlaylistPersistentType is missing or invalid")
        }
        
        let playlistTable = playlistType == PlaylistPersistentType.Static ? STATIC_PLAYLIST_TABLE : DYNAMIC_PLAYLIST_TABLE
        
        // Begin an explicit transaction, since we are going operate on multiple tables.
        try beginTransaction ()
        do {
            let deleteSQL1 = "DELETE FROM \(playlistTable) WHERE \(PLAYLIST_ID)=\(playlistId);"
            try prepareAndRunStatement (sqlString: deleteSQL1)
            
            let deleteSQL2 = "DELETE FROM \(MAIN_PLAYLIST_TABLE) WHERE rowid=\(playlistId);"
            try prepareAndRunStatement (sqlString: deleteSQL2)
            
            let deleteSQL3 = "DELETE FROM \(PLAYLIST_ATTRIBUTE_TABLE) WHERE \(PLAYLIST_ID)=\(playlistId);"
            try prepareAndRunStatement (sqlString: deleteSQL3)
            
            try commitTransaction ()
        } catch let error {
            try rollbackTransaction ()
            throw error
        }
    }
    
    private func getPlayableIdAt (statement: OpaquePointer?, atIndex: Int32) -> Int64 {
        return sqlite3_column_int64 (statement, atIndex)
    }
    
    private func getPlayableId (playableName: String) throws -> Int64 {
        let querySQL = "SELECT rowid FROM \(CURRENT_MAIN_PLAYABLE_TABLE) WHERE \(PLAYABLE_NAME)='\(playableName)';"
        let queryStatement = try prepareStatement (sqlString: querySQL)
        defer { sqlite3_finalize (queryStatement) }
        
        try runStatement (statement: queryStatement, normalReturn: SQLITE_ROW)
        let playableId = getPlayableIdAt (statement: queryStatement, atIndex: 0)
        return playableId
    }
    
    private func checkPlayableId (playableName: String) throws -> Int64? {
        let querySQL = "SELECT rowid FROM \(CURRENT_MAIN_PLAYABLE_TABLE) WHERE \(PLAYABLE_NAME)='\(playableName)';"
        let queryStatement = try prepareStatement (sqlString: querySQL)
        defer { sqlite3_finalize (queryStatement) }
        
        if sqlite3_step (queryStatement) == SQLITE_ROW {
            let playableId = getPlayableIdAt (statement: queryStatement, atIndex: 0)
            return playableId
        } else {
            return nil
        }
    }

    private func insertPlayable (playableName: String) throws {
        let insertSQL = "INSERT INTO \(CURRENT_MAIN_PLAYABLE_TABLE) (\(PLAYABLE_NAME)) VALUES (?);"
        
        let insertStatement = try prepareStatement (sqlString: insertSQL)
        defer { sqlite3_finalize (insertStatement) }
        
        try bindText (statement: insertStatement, valueIndex: 1, value: playableName)
        try runStatement (statement: insertStatement, normalReturn: SQLITE_DONE)
    }
    
    private func getOrInsertPlayableId (playableName: String) throws -> Int64 {
        if let playableId = try checkPlayableId (playableName: playableName) {
            return playableId
        } else {
            try insertPlayable (playableName: playableName)
            return try getPlayableId (playableName: playableName)
        }
    }
    
    private func getPlayableCountAt (statement: OpaquePointer?, atIndex: Int32) -> Int32 {
        return sqlite3_column_int (statement, atIndex)
    }
    
    public func getPlayableCount (playableName: String) throws -> Int32? {
        let querySQL = "SELECT \(PLAYABLE_COUNT) FROM \(CURRENT_MAIN_PLAYABLE_TABLE) WHERE \(PLAYABLE_NAME)='\(playableName)';"
        let queryStatement = try prepareStatement (sqlString: querySQL)
        defer { sqlite3_finalize (queryStatement) }
        
        if sqlite3_step (queryStatement) == SQLITE_ROW {
            let playableCount = getPlayableCountAt (statement: queryStatement, atIndex: 0)
            return playableCount
        } else {
            return nil
        }
    }
    
    public func updatePlayableCount (playableName: String, count: Int32) throws {
        let playableId = try getOrInsertPlayableId (playableName: playableName)
        let updateSQL = "UPDATE \(CURRENT_MAIN_PLAYABLE_TABLE) SET \(PLAYABLE_COUNT)='\(count)' WHERE rowid=\(playableId);"
        let updateStatement = try prepareStatement (sqlString: updateSQL)
        defer { sqlite3_finalize (updateStatement) }
        
        try runStatement (statement: updateStatement, normalReturn: SQLITE_DONE)
    }
    
    private func getPlayableLikeOrDislikeAt (statement: OpaquePointer?, atIndex: Int32) -> PlayableLikeOrDislike? {
        return PlayableLikeOrDislike (rawValue: Int (sqlite3_column_int (statement, atIndex)))
    }
    
    public func getPlayableLikeOrDislike (playableName: String) throws -> PlayableLikeOrDislike? {
        let querySQL = "SELECT \(PLAYABLE_LIKE_DISLIKE) FROM \(CURRENT_MAIN_PLAYABLE_TABLE) WHERE \(PLAYABLE_NAME)='\(playableName)';"
        let queryStatement = try prepareStatement (sqlString: querySQL)
        defer { sqlite3_finalize (queryStatement) }
        
        if sqlite3_step (queryStatement) == SQLITE_ROW {
            let likeOrDislike = getPlayableLikeOrDislikeAt (statement: queryStatement, atIndex: 0)
            return likeOrDislike
        } else {
            return nil
        }
    }
    
    public func updatePlayableLikeOrDislike (playableName: String, likeOrDislike: PlayableLikeOrDislike) throws {
        let playableId = try getOrInsertPlayableId (playableName: playableName)
        let updateSQL = "UPDATE \(CURRENT_MAIN_PLAYABLE_TABLE) SET \(PLAYABLE_LIKE_DISLIKE)='\(likeOrDislike.rawValue)' WHERE rowid=\(playableId);"
        let updateStatement = try prepareStatement (sqlString: updateSQL)
        defer { sqlite3_finalize (updateStatement) }
        
        try runStatement (statement: updateStatement, normalReturn: SQLITE_DONE)
    }
    
    public func getPlayableLastPlayTime (playableName: String) throws -> String? {
        let querySQL = "SELECT \(PLAYABLE_LAST_PLAY_TIME) FROM \(CURRENT_MAIN_PLAYABLE_TABLE) WHERE \(PLAYABLE_NAME)='\(playableName)';"
        let queryStatement = try prepareStatement (sqlString: querySQL)
        defer { sqlite3_finalize (queryStatement) }
        
        if sqlite3_step (queryStatement) == SQLITE_ROW {
            let lastPlayTime = getTimeFieldAt (statement: queryStatement, atIndex: 0)
            return lastPlayTime
        } else {
            return nil
        }
    }
    
    public func updatePlayableLastPlayTime (playableName: String) throws -> String {
        let now = Date ()
        let formatter = ISO8601DateFormatter ()
        // timeValue is a string in ISO 8601 format, such as "2024-10-10T12:34:56Z"
        let timeValue = formatter.string (from: now)
        
        let playableId = try getOrInsertPlayableId (playableName: playableName)
        if playableId <= 0 { return timeValue }     // returns the current time, even if the playlist does not exist.
        
        let updateSQL = "UPDATE \(CURRENT_MAIN_PLAYABLE_TABLE) SET \(PLAYABLE_LAST_PLAY_TIME)='\(timeValue)' WHERE rowid=\(playableId);"
        try prepareAndRunStatement (sqlString: updateSQL)

        return timeValue
    }
    
    public func addStaticPlaylistPlayable (dbKey: String, playableName: String) throws {
        try beginTransaction ()
        
        do {
            let playlistId = try getPlaylistId (playlistName: dbKey)
            let playableId = try getOrInsertPlayableId (playableName: playableName)
            let insertSQL = "INSERT INTO \(STATIC_PLAYLIST_TABLE) (\(PLAYLIST_ID), \(PLAYABLE_ID)) VALUES (?, ?);"
            
            let insertStatement = try prepareStatement (sqlString: insertSQL)
            defer { sqlite3_finalize (insertStatement) }
            
            try bindInt64 (statement: insertStatement, valueIndex: 1, value: playlistId)
            try bindInt64 (statement: insertStatement, valueIndex: 2, value: playableId)
            try runStatement (statement: insertStatement, normalReturn: SQLITE_DONE)
            
            try commitTransaction ()
        } catch let error {
            try rollbackTransaction ()
            throw error
        }
    }
    
    // Remove a playable from given static playlist. Does not delete the playable.
    public func removeStaticPlaylistPlayable (dbKey: String, playableName: String) throws {
        let playlistId = try getPlaylistId (playlistName: dbKey)
        let playableId = try getPlayableId (playableName: playableName)
        let deleteSQL = "DELETE FROM \(STATIC_PLAYLIST_TABLE) WHERE \(PLAYLIST_ID)='\(playlistId)' AND \(PLAYABLE_ID)='\(playableId)';"
        
        let deleteStatement = try prepareStatement (sqlString: deleteSQL)
        defer { sqlite3_finalize (deleteStatement) }
        
        try runStatement (statement: deleteStatement, normalReturn: SQLITE_DONE)
    }
    
    // Delete a playable from the main playable table (represented by CURRENT_MAIN_PLAYABLE_TABLE) by its unique name
    // This is valid to do currently only for a FolderPlaylist. Deleting otherwise will reset the Playable's attributes, such a PlayCount.
    public func deletePlayable (playableName: String) throws {
        let deleteSQL = "DELETE FROM \(CURRENT_MAIN_PLAYABLE_TABLE) WHERE \(PLAYABLE_NAME)='\(playableName)';"
        
        let deleteStatement = try prepareStatement (sqlString: deleteSQL)
        defer { sqlite3_finalize (deleteStatement) }
        
        try runStatement( statement: deleteStatement, normalReturn: SQLITE_DONE)
    }
    
    private func insertDynamicPlaylistRow (playlistId: Int64, basePlaylistId: Int64, filterExpression: String) throws {
        let insertSQL = "INSERT INTO \(DYNAMIC_PLAYLIST_TABLE) (\(PLAYLIST_ID), \(PLAYLIST_BASE_ID), \(FILTER_EXPRESSION)) VALUES (?, ?, ?);"
        
        let insertStatement = try prepareStatement (sqlString: insertSQL)
        defer { sqlite3_finalize (insertStatement) }
        
        try bindInt64 (statement: insertStatement, valueIndex: 1, value: playlistId)
        try bindInt64 (statement: insertStatement, valueIndex: 2, value: basePlaylistId)
        try bindText (statement: insertStatement, valueIndex: 3, value: filterExpression)
        try runStatement (statement: insertStatement, normalReturn: SQLITE_DONE)
    }
    
    public func updateDynamicPlaylistFilterExpression (dbKey: String, filterExpression: String?) throws {
        let playlistId = try getPlaylistId (playlistName: dbKey)
        let filterExpression = filterExpression ?? ""
        let updateSQL = "UPDATE \(DYNAMIC_PLAYLIST_TABLE) SET \(FILTER_EXPRESSION)='\(filterExpression)' WHERE \(PLAYLIST_ID)=\(playlistId);"
        let updateStatement = try prepareStatement (sqlString: updateSQL)
        defer { sqlite3_finalize (updateStatement) }
        
        try runStatement (statement: updateStatement, normalReturn: SQLITE_DONE)
    }
    
    private func loadStaticPlaylist (staticPlaylist: PersistentStaticPlaylist, playlistId: Int64, allPlaylist: Playlist) throws {
        let querySQL = "SELECT \(PLAYABLE_ID) FROM \(STATIC_PLAYLIST_TABLE) WHERE \(PLAYLIST_ID) = \(playlistId);"
        let queryStatement = try prepareStatement (sqlString: querySQL)
        defer { sqlite3_finalize (queryStatement) }

        while sqlite3_step (queryStatement) == SQLITE_ROW {
            let playableId = getPlayableIdAt (statement: queryStatement, atIndex: 0)
            let playableName = try getPlayableName (playableId: playableId)
            if let playable = allPlaylist.getPlayableFor (playableName: playableName) {
                staticPlaylist.addPlayableOnLoad (playable: playable)
            }
        }
    }
    
    private func loadDynamicPlaylist (dynamicPlaylist: PersistentDynamicPlaylist, playlistId: Int64, playlistDict: [Int64: Playlist], allPlaylist: Playlist) throws {
        let querySQL = "SELECT \(PLAYLIST_BASE_ID), \(FILTER_EXPRESSION) FROM \(DYNAMIC_PLAYLIST_TABLE) WHERE \(PLAYLIST_ID) = \(playlistId);"
        let queryStatement = try prepareStatement (sqlString: querySQL)
        defer { sqlite3_finalize (queryStatement) }
        
        try runStatement (statement: queryStatement, normalReturn: SQLITE_ROW)
        let playlistBaseId = getPlaylistIdAt (statement: queryStatement, atIndex: 0)
        let filterExpression = try getFilterExpressionAt (statement: queryStatement, atIndex: 1)
    
        let basePlaylist = playlistBaseId == ALL_PLAYLIST_ID ? allPlaylist : playlistDict[playlistBaseId]
        dynamicPlaylist.setBasePlaylistOnLoad (basePlaylist: basePlaylist)
        dynamicPlaylist.setFilterExpressionOnLoad (filterExpression: filterExpression)
    }
    
    // Essentially a clone of loadDynamicPlaylist, but for AutoGenerated Playlists.
    private func loadAutoGeneratedPlaylist (autoGeneratedPlaylist: PersistentAutoGeneratedPlaylist, playlistId: Int64, playlistDict: [Int64: Playlist], allPlaylist: Playlist) throws {
        let querySQL = "SELECT \(PLAYLIST_BASE_ID), \(FILTER_EXPRESSION) FROM \(DYNAMIC_PLAYLIST_TABLE) WHERE \(PLAYLIST_ID) = \(playlistId);"
        let queryStatement = try prepareStatement (sqlString: querySQL)
        defer { sqlite3_finalize (queryStatement) }
        
        try runStatement (statement: queryStatement, normalReturn: SQLITE_ROW)
        let playlistBaseId = getPlaylistIdAt (statement: queryStatement, atIndex: 0)
        let filterExpression = try getFilterExpressionAt (statement: queryStatement, atIndex: 1)
    
        let basePlaylist = playlistBaseId == ALL_PLAYLIST_ID ?
                allPlaylist : playlistDict[playlistBaseId] ??
                allPlaylist     // if playlistDict[playlistBaseId] is nil, then revert to the AllPlaylist

        autoGeneratedPlaylist.setBasePlaylistOnLoad (basePlaylist: basePlaylist)
        autoGeneratedPlaylist.setFilterExpressionOnLoad (filterExpression: filterExpression)
    }
    
    private func loadPlaylistAttributes (playlist: Playlist, playlistId: Int64) throws -> (lastPlayTime: String?, createTime: String?) {
        let querySQL = "SELECT \(PLAYLIST_LAST_PLAY_TIME), \(PLAYLIST_CREATE_TIME) FROM \(PLAYLIST_ATTRIBUTE_TABLE) WHERE \(PLAYLIST_ID)='\(playlistId)';"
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
            let playlistId = getPlaylistIdAt (statement: queryStatement, atIndex: 0)
            
            let playlistName = try getPlaylistNameAt (statement: queryStatement, atIndex: 1)
            guard let playlistType = try getPlaylistTypeAt (statement: queryStatement, atIndex: 2) else {
                throw ErrorPlaylistSQLite.InvalidPlaylistType ("Playlist Type is missing or invalid")
            }
            
            var playlist: Playlist?
            switch playlistType {
            case .Static:
                // Create an empty Static Playlist, with no Playables
                playlist = try PersistentStaticPlaylist (playlistDb: self, name: playlistName, description: STATIC_PLAYLIST_DESCRIPTION, loading: true)
            case .Dynamic:
                // Create an empty Dynamic Playlist, with no Base Playlist or Filter Expression
                playlist = try PersistentDynamicPlaylist (playlistDb: self, name: playlistName, description: DYNAMIC_PLAYLIST_DESCRIPTION)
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
                playlist.set (persistentID: playlistId)  // Set the Persistent ID of the Playlist
                playlistIDDict[playlistId] = playlist
            }
        }
        
        // Round 2 - load data and attributes for each playlist in playlistDict1
        var playlistNameDict = [String: Playlist] ()   // Dictionary to hold all the playlists, keyed on Playlist's name.
        
        for (playlistId, playlist) in playlistIDDict {
            let dictKey = playlist.getDbKey ()
            
            // load data for the playlist
            if let staticPlaylist = playlist as? PersistentStaticPlaylist {
                try loadStaticPlaylist (staticPlaylist: staticPlaylist, playlistId: playlistId, allPlaylist: allPlaylist)
            }
            else if let dynamicPlaylist = playlist as? PersistentDynamicPlaylist {
                try loadDynamicPlaylist (dynamicPlaylist: dynamicPlaylist, playlistId: playlistId, playlistDict: playlistIDDict, allPlaylist: allPlaylist)
            }
            else if let autoGeneratedPlaylist = playlist as? PersistentAutoGeneratedPlaylist {
                try loadAutoGeneratedPlaylist (autoGeneratedPlaylist: autoGeneratedPlaylist, playlistId: playlistId, playlistDict: playlistIDDict, allPlaylist: allPlaylist)
            }
            else if playlist is PersistentAppleMusicPlaylist {
                // Nothing to do. An AppleMusic Playlist's data is loaded later using the Apple Music API.
            } else {
                AppLog.error ("Unexpected playlist type")
            }
            
            
            // load attributes for the playlist
            let (lastPlayTime, createTime) = try loadPlaylistAttributes (playlist: playlist, playlistId: playlistId)
            playlist.set (lastPlayTime: lastPlayTime)
            playlist.set (createTime: createTime)
            
            playlistNameDict[dictKey] = playlist
        }
        
        return playlistNameDict
    }
}
