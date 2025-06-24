//
//  SQLite.swift
//  my-music-app
//
//  Created by Deepak Malkan on 10/10/24.
//
// Adapted from: https://stackoverflow.com/questions/24102775/accessing-an-sqlite-database-in-swift &
// https://www.kodeco.com/6620276-sqlite-with-swift-tutorial-getting-started

import Foundation
import SQLite3

fileprivate let ALL_USER_PLAYLIST_ID = Int32(-2)
fileprivate let NIL_PLAYLIST_ID = Int32(-1)

// Singleton Wrapper class to managing a sqlite db.
@available(macOS 10.15, *)
@available(iOS 13.0, *)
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
    private let MAIN_PLAYABLE_TABLE = "main_playable_table"
    private let MAIN_PLAYABLE_TABLE_V2 = "main_playable_table_v2"
    private let CURRENT_MAIN_PLAYABLE_TABLE = "main_playable_table_v2"
    private let PLAYLIST_ID = "playlist_id"
    private let PLAYLIST_NAME = "playlist_name"
    private let PLAYLIST_BASE_ID = "playlist_base_id"
    private let PLAYLIST_TYPE = "playlist_type"
    private let PLAYLIST_LAST_PLAY_TIME = "playlist_last_play_time"
    private let PLAYABLE_ID = "playable_id"
    private let PLAYABLE_COUNT = "playable_count"
    private let PLAYABLE_LIKE_DISLIKE = "playable_like_dislike"
    private let PLAYABLE_NAME = "playable_name"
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
                throw ErrorPlaylistSQLite.CannotOpenOrCreateDb(errorMessage)
            }
            
            // Create the necessary tables
            try createTables ()
            
            // Set the user version to 1
            setUserVersion (version: 1)
        }
        else {
            // Database opened successfully, check the user version
            let userVersion = try getUserVersion ()
            print ("Opened existing database with user_version: \(userVersion)")
            if userVersion < 1 {
                // If the user version is less than 1, we need to update the database schema
                print ("Updating database schema to version 1")
                try alterMainPlaylistTableToDbVersion1 ()
                
                // Set the user version to 1
                setUserVersion (version: 1)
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
            print ("Database version set to \(version)")
        } else {
            print ("Failed to set user_version")
        }
    }
    
    private func alterMainPlaylistTableToDbVersion1 () throws {
        let alterTableAddPlaytimeSQL = "ALTER TABLE \(MAIN_PLAYLIST_TABLE) ADD COLUMN \(PLAYLIST_LAST_PLAY_TIME) TEXT;"
        try prepareAndRunStatement (sqlString: alterTableAddPlaytimeSQL)
    }

    private func createTables () throws {
        try createMainPlaylistTable ()
        try createMainPlayableTable ()
        try createStaticPlaylistTable ()
        try createDynamicPlaylistTable ()
    }
    
    private func prepareStatement (sqlString: String) throws -> OpaquePointer? {
        var statement: OpaquePointer?
        if sqlite3_prepare_v2 (db, sqlString, -1, &statement, nil) != SQLITE_OK {
            sqlite3_finalize (statement)
            
            let errorMessage = String (cString: sqlite3_errmsg (db)!)
            throw ErrorPlaylistSQLite.CannotPrepareStatement(errorMessage)
        }
        
        return statement
    }
    
    // Just runs a single step. Do not call for a query that expects multiple rows be processed.
    private func runStatement (statement: OpaquePointer?, normalReturn: Int32) throws {
        if sqlite3_step (statement) != normalReturn {
            sqlite3_finalize (statement)
            
            let errorMessage = String (cString: sqlite3_errmsg (db)!)
            throw ErrorPlaylistSQLite.CannotRunStatement (errorMessage)
        }
    }
    
    private func prepareAndRunStatement (sqlString: String, normalReturn: Int32 = SQLITE_DONE) throws {
        let statement = try prepareStatement (sqlString: sqlString)
        try runStatement (statement: statement, normalReturn: normalReturn)
        
        // Finalize deletes the "statement" to free associated resources
        sqlite3_finalize (statement)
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
        //  1. The Playlist Name,
        //  2. The Playlist Type - whether Static or Dynamic or History.
        //  3. The Playlist Last Play Time - set using SQLITE's datetime function. (This field is added in version 1 of the db).
        // The rowid of the table is implicitly the Playlist's Persistent ID. The id of a deleted row is never reused.
        let createTableSQL = "CREATE TABLE IF NOT EXISTS \(MAIN_PLAYLIST_TABLE)(\(PLAYLIST_NAME) TEXT UNIQUE NOT NULL, \(PLAYLIST_TYPE) TEXT, \(PLAYLIST_LAST_PLAY_TIME) TEXT);"
        try prepareAndRunStatement (sqlString: createTableSQL)
    }
    
    private func checkForMainPlayableTableV1 () throws -> Bool {
        let querySQL = "SELECT name FROM sqlite_master WHERE type='table' AND name='\(MAIN_PLAYABLE_TABLE)';"
        let queryStatement = try prepareStatement(sqlString: querySQL)
        if sqlite3_step (queryStatement) == SQLITE_ROW {
            return true
        } else {
            return false
        }
    }
    
    private func createMainPlayableTableV2 () throws {
        // The MAIN_PLAYABLE_TABLE_V2 has three columns:
        //  1. The Playable Name,
        //  2. The Count - The number of times the Playable has been played to completion,
        //  3. The LikeOrDislike - A 3-state flag: 0 = Neither like or dislike (default state), 1 = Like, 2 = Dislike
        // The rowid of the table is implicitly the Playables's Persistent ID. The id of a deleted row is never reused.
        // MAIN_PLAYABLE_TABLE_V2 can be generated by altering MAIN_PLAYABLE_TABLE
        let createTableSQL = "CREATE TABLE IF NOT EXISTS \(MAIN_PLAYABLE_TABLE_V2)(\(PLAYABLE_NAME) TEXT UNIQUE NOT NULL, \(PLAYABLE_COUNT) INTEGER DEFAULT 0, \(PLAYABLE_LIKE_DISLIKE) INTEGER DEFAULT 0);"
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
        // 1.   The Playlist ID (same as rowid of the Playlist in the Main Playlist Table
        // 2.   The Playable ID - represents a playable in the Static Playlist's list of Playables. Same as rowid in CURRENT_MAIN_PLAYABLE_TABLE
        // There are as many rows associated with one Playlist ID, as there are Playables in the Static Playlist.
        // Note that we ask SQLite to not create a rowid, since we do not need it (yet). This helps optimize the table management.
        let createTableSQL = "CREATE TABLE IF NOT EXISTS \(STATIC_PLAYLIST_TABLE)(\(PLAYLIST_ID) INTEGER, \(PLAYABLE_ID) INTEGER, PRIMARY KEY(\(PLAYLIST_ID), \(PLAYABLE_ID)) FOREIGN KEY(\(PLAYLIST_ID)) REFERENCES \(MAIN_PLAYLIST_TABLE)(rowid) FOREIGN KEY(\(PLAYABLE_ID)) REFERENCES \(CURRENT_MAIN_PLAYABLE_TABLE)(rowid)) WITHOUT ROWID;"
        try prepareAndRunStatement (sqlString: createTableSQL)
    }
    
    // Inserts a row in the DYNAMIC_PLAYLIST_TABLE for a Dynamic or History Playlist.
    private func createDynamicPlaylistTable () throws {
        // The DYNAMIC_PLAYLIST_TABLE has two columns:
        // 1.   The Playlist ID (same as rowid of the Playlist in the Main Playlist Table)
        // 2.   The Base Playlist ID (same as rowid of the Playlist in the Main Playlist Table).
        //          If the ID is -1, then it implies AllPlaylist. The AllPlaylist is not stored in the Db.0
        // 3.   The Filter Expression of the Dynamic Playlist.
        // There is exactly one entry per Dynamic Playlist.
        // The Playlist ID is set as Primary. Per SQLite documentation, since this is INTEGER PRIMARY - it is the same as its rowid.
        let createTableSQL = "CREATE TABLE IF NOT EXISTS \(DYNAMIC_PLAYLIST_TABLE)(\(PLAYLIST_ID) INTEGER PRIMARY KEY NOT NULL, \(PLAYLIST_BASE_ID) INTEGER NOT NULL, \(FILTER_EXPRESSION) TEXT, FOREIGN KEY(\(PLAYLIST_ID)) REFERENCES \(MAIN_PLAYLIST_TABLE)(rowid));"
        try prepareAndRunStatement (sqlString: createTableSQL)
    }
    
    // Save an empty playlist, without any playables (for Static Playlist), or Filter Expression (for Dynamic/History Playlist)
    // Inserts a Playlist row in MAIN_PLAYLIST_TABLE.
    private func savePlaylist (playlistName: String, playlistType: PlaylistPersistentType) throws {
        let insertSQL = "INSERT INTO \(MAIN_PLAYLIST_TABLE) (\(PLAYLIST_NAME), \(PLAYLIST_TYPE)) VALUES (?, ?);"
        
        let insertStatement = try prepareStatement (sqlString: insertSQL)
        try bindText (statement: insertStatement, valueIndex: 1, value: playlistName)
        try bindText (statement: insertStatement, valueIndex: 2, value: playlistType.rawValue)
        
        try runStatement (statement: insertStatement, normalReturn: SQLITE_DONE)
        
        sqlite3_finalize (insertStatement)
    }
    
    // Save an empty Static Playlist by inserting a Playlist row in MAIN_PLAYLIST_TABLE of persistent type Static
    // Any Playables of the Playlist are entered in STATIC_PLAYLIST_TABLE.
    public func saveStaticPlaylist (playlistName: String) throws {
        try savePlaylist (playlistName: playlistName, playlistType: PlaylistPersistentType.Static)
    }
    
    // Save a Dynamic or History Playlist, optionally with a Filter Expression
    // A Playlist row is inserted in MAIN_PLAYLIST_TABLE of persistent type Dynamic.
    // The Base Playlist and Filter Expression are stored in DYNAMIC_PLAYLIST_TABLE.
    public func saveDynamicOrHistoryPlaylist (playlistName: String, basePlaylistName: String?, filterExpression: String? = nil, playlistType: PlaylistPersistentType) throws {
        try beginTransaction ()
        do {
            try savePlaylist (playlistName: playlistName, playlistType: playlistType)
            
            if basePlaylistName != nil || filterExpression != nil {
                try insertDynamicPlaylistRow (playlistName: playlistName, basePlaylistName: basePlaylistName, filterExpression: filterExpression)
            }
            try commitTransaction ()
        } catch let error {
            try rollbackTransaction ()
            throw error
        }
    }
    
    public func saveDynamicPlaylist (playlistName: String, basePlaylistName: String?, filterExpression: String? = nil) throws {
        try saveDynamicOrHistoryPlaylist (playlistName: playlistName, basePlaylistName: basePlaylistName, filterExpression: filterExpression, playlistType: PlaylistPersistentType.Dynamic)
    }
    
    public func saveHistoryPlaylist (playlistName: String, basePlaylistName: String?, filterExpression: String? = nil) throws {
        try saveDynamicOrHistoryPlaylist (playlistName: playlistName, basePlaylistName: basePlaylistName, filterExpression: filterExpression, playlistType: PlaylistPersistentType.History)
    }

    // PlaylistId is the rowid of MAIN_PLAYLIST_TABLE
    private func getPlaylistId (playlistName: String?) throws -> Int32 {
        guard let playlistName = playlistName else  { return NIL_PLAYLIST_ID }
        if playlistName == ALL_USER_PLAYLIST_NAME { return ALL_USER_PLAYLIST_ID }
        
        let querySQL = "SELECT rowid FROM \(MAIN_PLAYLIST_TABLE) WHERE \(PLAYLIST_NAME)='\(playlistName)';"
        let queryStatement = try prepareStatement (sqlString: querySQL)
        try runStatement (statement: queryStatement, normalReturn: SQLITE_ROW)
        
        let playlistId = getPlaylistIdAt (statement: queryStatement, atIndex: 0)
        
        sqlite3_finalize (queryStatement)
        return playlistId
    }
    
    private func getPlaylistName (playlistId: Int32) throws -> String {
        if playlistId == ALL_USER_PLAYLIST_ID { return ALL_USER_PLAYLIST_NAME }
        
        let querySQL = "SELECT \(PLAYLIST_NAME) FROM \(MAIN_PLAYLIST_TABLE) WHERE rowid='\(playlistId)';"
        let queryStatement = try prepareStatement (sqlString: querySQL)
        try runStatement (statement: queryStatement, normalReturn: SQLITE_ROW)
        
        let playlistName = try getPlaylistNameAt (statement: queryStatement, atIndex: 0)
        
        sqlite3_finalize (queryStatement)
        return playlistName
    }
    
    public func renamePlaylist (playlistName: String, newName: String) throws {
        let playlistId = try getPlaylistId (playlistName: playlistName)

        let updateSQL = "UPDATE \(MAIN_PLAYLIST_TABLE) SET \(PLAYLIST_NAME)='\(newName)' WHERE rowid=\(playlistId);"
        try prepareAndRunStatement (sqlString: updateSQL)
    }
    
    private func getPlaylistIdAt (statement: OpaquePointer?, atIndex: Int32) -> Int32 {
        return sqlite3_column_int (statement, atIndex)
    }
    
    private func getPlaylistNameAt (statement: OpaquePointer?, atIndex: Int32) throws -> String {
        guard let textValue = sqlite3_column_text (statement, atIndex) else {
            sqlite3_finalize (statement)
            throw ErrorPlaylistSQLite.InvalidPlaylistName ("PlaylistPersistentName is missing or invalid")
        }
        return String (cString: textValue)
    }
    
    private func getPlaylistTypeAt (statement: OpaquePointer?, atIndex: Int32) throws -> PlaylistPersistentType? {
        guard let textValue = sqlite3_column_text (statement, atIndex) else {
            sqlite3_finalize (statement)
            throw ErrorPlaylistSQLite.InvalidPlaylistType ("PlaylistPersistentType is missing or invalid")
        }
        let stringValue = String (cString: textValue)
        return PlaylistPersistentType (rawValue: stringValue)
    }
    
    private func getPlaylistLastPlayTime (statement: OpaquePointer?, atIndex: Int32) -> String? {
        guard let textValue = sqlite3_column_text (statement, atIndex) else {
            return nil
        }
        return String (cString: textValue)
    }
    
    // lastPlayTime is a string in ISO 8601 format, such as "2024-10-10T12:34:56Z"
    public func updatePlaylistLastPlayTime (playlistName: String, lastPlayTime: String) throws {
        let playlistId = try getPlaylistId (playlistName: playlistName)
        if playlistId <= 0 { return }

        let updateSQL = "UPDATE \(MAIN_PLAYLIST_TABLE) SET \(PLAYLIST_LAST_PLAY_TIME)='\(lastPlayTime)' WHERE rowid=\(playlistId);"
        try prepareAndRunStatement (sqlString: updateSQL)
    }
    
    private func getFilterExpressionAt (statement: OpaquePointer?, atIndex: Int32) throws -> String {
        guard let textValue = sqlite3_column_text (statement, atIndex) else {
            sqlite3_finalize (statement)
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
    
    private func getPlayableName (playableId: Int32) throws -> String {
        let querySQL = "SELECT \(PLAYABLE_NAME) FROM \(CURRENT_MAIN_PLAYABLE_TABLE) WHERE rowid=\(playableId)"
        
        let queryStatement = try prepareStatement (sqlString: querySQL)
        try runStatement (statement: queryStatement, normalReturn: SQLITE_ROW)
        
        let playableName = try getPlayableNameAt (statement: queryStatement, atIndex: 0)
        return playableName
    }

    private func getPlaylistType (playlistId: Int32) throws -> PlaylistPersistentType? {
        let querySQL = "SELECT \(PLAYLIST_TYPE) FROM \(MAIN_PLAYLIST_TABLE) WHERE rowid=\(playlistId)"
        
        let queryStatement = try prepareStatement (sqlString: querySQL)
        try runStatement (statement: queryStatement, normalReturn: SQLITE_ROW)
        
        let playlistType = try getPlaylistTypeAt (statement: queryStatement, atIndex: 0)
        
        sqlite3_finalize (queryStatement)
        return playlistType
    }
    
    public func deletePlaylist (playlistName: String) throws {
        let playlistId = try getPlaylistId (playlistName: playlistName)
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
            
            try commitTransaction ()
        } catch let error {
            try rollbackTransaction ()
            throw error
        }
    }
    
    private func getPlayableIdAt (statement: OpaquePointer?, atIndex: Int32) -> Int32 {
        return sqlite3_column_int (statement, atIndex)
    }
    
    private func getPlayableId (playableName: String) throws -> Int32 {
        let querySQL = "SELECT rowid FROM \(CURRENT_MAIN_PLAYABLE_TABLE) WHERE \(PLAYABLE_NAME)='\(playableName)';"
        let queryStatement = try prepareStatement (sqlString: querySQL)
        try runStatement (statement: queryStatement, normalReturn: SQLITE_ROW)
        let playableId = getPlayableIdAt (statement: queryStatement, atIndex: 0)
        sqlite3_finalize (queryStatement)
        return playableId
    }
    
    private func checkPlayableId (playableName: String) throws -> Int32? {
        let querySQL = "SELECT rowid FROM \(CURRENT_MAIN_PLAYABLE_TABLE) WHERE \(PLAYABLE_NAME)='\(playableName)';"
        let queryStatement = try prepareStatement (sqlString: querySQL)
        if sqlite3_step (queryStatement) == SQLITE_ROW {
            let playableId = getPlayableIdAt (statement: queryStatement, atIndex: 0)
            sqlite3_finalize (queryStatement)
            return playableId
        } else {
            return nil
        }
    }

    private func insertPlayable (playableName: String) throws {
        let insertSQL = "INSERT INTO \(CURRENT_MAIN_PLAYABLE_TABLE) (\(PLAYABLE_NAME)) VALUES (?);"
        
        let insertStatement = try prepareStatement (sqlString: insertSQL)
        try bindText (statement: insertStatement, valueIndex: 1, value: playableName)
        try runStatement (statement: insertStatement, normalReturn: SQLITE_DONE)
        
        sqlite3_finalize (insertStatement)
    }
    
    private func getOrInsertPlayableId (playableName: String) throws -> Int32 {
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
        if sqlite3_step (queryStatement) == SQLITE_ROW {
            let playableCount = getPlayableCountAt (statement: queryStatement, atIndex: 0)
            sqlite3_finalize (queryStatement)
            return playableCount
        } else {
            return nil
        }
    }
    
    public func setPlayableCount (playableName: String, count: Int32) throws {
        let playableId = try getOrInsertPlayableId (playableName: playableName)
        let updateSQL = "UPDATE \(CURRENT_MAIN_PLAYABLE_TABLE) SET \(PLAYABLE_COUNT)='\(count)' WHERE rowid=\(playableId);"
        let updateStatement = try prepareStatement (sqlString: updateSQL)
        try runStatement (statement: updateStatement, normalReturn: SQLITE_DONE)
        
        sqlite3_finalize (updateStatement)
    }
    
    private func getPlayableLikeOrDislikeAt (statement: OpaquePointer?, atIndex: Int32) -> PlayableLikeOrDislike? {
        return PlayableLikeOrDislike (rawValue: Int (sqlite3_column_int (statement, atIndex)))
    }
    
    public func getPlayableLikeOrDislike (playableName: String) throws -> PlayableLikeOrDislike? {
        let querySQL = "SELECT \(PLAYABLE_LIKE_DISLIKE) FROM \(CURRENT_MAIN_PLAYABLE_TABLE) WHERE \(PLAYABLE_NAME)='\(playableName)';"
        let queryStatement = try prepareStatement (sqlString: querySQL)
        if sqlite3_step (queryStatement) == SQLITE_ROW {
            let likeOrDislike = getPlayableLikeOrDislikeAt (statement: queryStatement, atIndex: 0)
            sqlite3_finalize (queryStatement)
            return likeOrDislike
        } else {
            return nil
        }
    }
    
    public func setPlayableLikeOrDislike (playableName: String, likeOrDislike: PlayableLikeOrDislike) throws {
        let playableId = try getOrInsertPlayableId (playableName: playableName)
        let updateSQL = "UPDATE \(CURRENT_MAIN_PLAYABLE_TABLE) SET \(PLAYABLE_LIKE_DISLIKE)='\(likeOrDislike.rawValue)' WHERE rowid=\(playableId);"
        let updateStatement = try prepareStatement (sqlString: updateSQL)
        try runStatement (statement: updateStatement, normalReturn: SQLITE_DONE)
        
        sqlite3_finalize (updateStatement)
    }
    
    public func addStaticPlaylistPlayable (playlistName: String, playableName: String) throws {
        try beginTransaction ()
        
        do {
            let playlistId = try getPlaylistId (playlistName: playlistName)
            let playableId = try getOrInsertPlayableId (playableName: playableName)
            let insertSQL = "INSERT INTO \(STATIC_PLAYLIST_TABLE) (\(PLAYLIST_ID), \(PLAYABLE_ID)) VALUES (?, ?);"
            
            let insertStatement = try prepareStatement (sqlString: insertSQL)
            try bindInt32 (statement: insertStatement, valueIndex: 1, value: playlistId)
            try bindInt32 (statement: insertStatement, valueIndex: 2, value: playableId)
            try runStatement (statement: insertStatement, normalReturn: SQLITE_DONE)
            
            sqlite3_finalize (insertStatement)
            
            try commitTransaction ()
        } catch let error {
            try rollbackTransaction ()
            throw error
        }
    }
    
    public func removeStaticPlaylistPlayable (playlistName: String, playableName: String) throws {
        let playlistId = try getPlaylistId (playlistName: playlistName)
        let playableId = try getPlayableId (playableName: playableName)
        let deleteSQL = "DELETE FROM \(STATIC_PLAYLIST_TABLE) WHERE \(PLAYLIST_ID)='\(playlistId)' AND \(PLAYABLE_ID)='\(playableId)';"
        
        let deleteStatement = try prepareStatement (sqlString: deleteSQL)
        try runStatement (statement: deleteStatement, normalReturn: SQLITE_DONE)
        
        sqlite3_finalize (deleteStatement)
    }
    
    public func insertDynamicPlaylistRow (playlistName: String, basePlaylistName: String?, filterExpression: String?) throws {
        let playlistId = try getPlaylistId (playlistName: playlistName)
        let basePlaylistId = try getPlaylistId (playlistName: basePlaylistName)
        let insertSQL = "INSERT INTO \(DYNAMIC_PLAYLIST_TABLE) (\(PLAYLIST_ID), \(PLAYLIST_BASE_ID), \(FILTER_EXPRESSION)) VALUES (?, ?, ?);"
        
        let insertStatement = try prepareStatement (sqlString: insertSQL)
        try bindInt32 (statement: insertStatement, valueIndex: 1, value: playlistId)
        try bindInt32 (statement: insertStatement, valueIndex: 2, value: basePlaylistId)
        if filterExpression != nil {
            try bindText (statement: insertStatement, valueIndex: 3, value: filterExpression!)
        }
        try runStatement (statement: insertStatement, normalReturn: SQLITE_DONE)
        
        sqlite3_finalize (insertStatement)
    }
    
    public func updateDynamicPlaylistFilterExpression (playlistName: String, filterExpression: String?) throws {
        let playlistId = try getPlaylistId (playlistName: playlistName)
        let filterExpression = filterExpression ?? ""
        let updateSQL = "UPDATE \(DYNAMIC_PLAYLIST_TABLE) SET \(FILTER_EXPRESSION)='\(filterExpression)' WHERE \(PLAYLIST_ID)=\(playlistId);"
        let updateStatement = try prepareStatement (sqlString: updateSQL)
        try runStatement (statement: updateStatement, normalReturn: SQLITE_DONE)
        
        sqlite3_finalize (updateStatement)
    }
    
    private func loadStaticPlaylist (staticPlaylist: PersistentStaticPlaylist, playlistId: Int32, allPlaylist: StaticPlaylist) throws {
        let querySQL = "SELECT \(PLAYABLE_ID) FROM \(STATIC_PLAYLIST_TABLE) WHERE \(PLAYLIST_ID) = \(playlistId);"
        let queryStatement = try prepareStatement (sqlString: querySQL)
        
        while sqlite3_step (queryStatement) == SQLITE_ROW {
            let playableId = getPlayableIdAt (statement: queryStatement, atIndex: 0)
            let playableName = try getPlayableName (playableId: playableId)
            let playable = allPlaylist.getPlayableFor (playableName: playableName)
            if playable != nil {
                staticPlaylist.addPlayableOnLoad (playable: playable!)
            }
            /*
            // Following code is old. Replaced by the software "if playable != nil" clause. Do not throw a hard error
            // if playable is not found in allPlaylist
            guard let playable = allPlaylist.getPlayableFor (playableName: playableName) else {
            // throw ErrorPlaylistSQLite.InvalidPlayableName ("Playable Name is missing or invalid")
            }
             */
        }
    }
    
    private func loadDynamicPlaylist (dynamicPlaylist: PersistentDynamicPlaylist, playlistId: Int32, playlistDict: [Int32: Playlist], allPlaylist: StaticPlaylist) throws {
        let querySQL = "SELECT \(PLAYLIST_BASE_ID), \(FILTER_EXPRESSION) FROM \(DYNAMIC_PLAYLIST_TABLE) WHERE \(PLAYLIST_ID) = \(playlistId);"
        let queryStatement = try prepareStatement (sqlString: querySQL)
        try runStatement (statement: queryStatement, normalReturn: SQLITE_ROW)
        let playlistBaseId = getPlaylistIdAt (statement: queryStatement, atIndex: 0)
        let filterExpression = try getFilterExpressionAt (statement: queryStatement, atIndex: 1)
    
        let basePlaylist = playlistBaseId == ALL_USER_PLAYLIST_ID ? allPlaylist : playlistDict[playlistBaseId]
        dynamicPlaylist.setBasePlaylistOnLoad (basePlaylist: basePlaylist)
        dynamicPlaylist.setFilterExpressionOnLoad (filterExpression: filterExpression)
    }
    
    // Essentially a clone of loadDynamicPlaylist, but for History Playlists.
    private func loadHistoryPlaylist (historyPlaylist: PersistentHistoryPlaylist, playlistId: Int32, playlistDict: [Int32: Playlist], allPlaylist: StaticPlaylist) throws {
        let querySQL = "SELECT \(PLAYLIST_BASE_ID), \(FILTER_EXPRESSION) FROM \(DYNAMIC_PLAYLIST_TABLE) WHERE \(PLAYLIST_ID) = \(playlistId);"
        let queryStatement = try prepareStatement (sqlString: querySQL)
        try runStatement (statement: queryStatement, normalReturn: SQLITE_ROW)
        let playlistBaseId = getPlaylistIdAt (statement: queryStatement, atIndex: 0)
        let filterExpression = try getFilterExpressionAt (statement: queryStatement, atIndex: 1)
    
        let basePlaylist = playlistBaseId == ALL_USER_PLAYLIST_ID ?
                allPlaylist : playlistDict[playlistBaseId] ??
                allPlaylist     // if playlistDict[playlistBaseId] is nil, then revert to the AllPlaylist

        historyPlaylist.setBasePlaylistOnLoad (basePlaylist: basePlaylist)
        historyPlaylist.setFilterExpressionOnLoad (filterExpression: filterExpression)
    }
    
    // Load all the playlists from the Db, and return as a dictionary keyed on the Playlist's name
    public func load (allPlaylist: StaticPlaylist) throws -> [String: Playlist] {
        var playlistIDDict = [Int32: Playlist] ()    // Dictionary to hold all the playlists, keyed on Playlist's Persistent ID.
        
        let querySQL = "SELECT rowid, \(PLAYLIST_NAME), \(PLAYLIST_TYPE), \(PLAYLIST_LAST_PLAY_TIME) FROM \(MAIN_PLAYLIST_TABLE);"
        let queryStatement = try prepareStatement (sqlString: querySQL)
        
        // Round 1 - load all the playlists
        while sqlite3_step (queryStatement) == SQLITE_ROW {
            let playlistId = getPlaylistIdAt (statement: queryStatement, atIndex: 0)
            
            let playlistName = try getPlaylistNameAt (statement: queryStatement, atIndex: 1)
            guard let playlistType = try getPlaylistTypeAt (statement: queryStatement, atIndex: 2) else {
                throw ErrorPlaylistSQLite.InvalidPlaylistType ("Playlist Type is missing or invalid")
            }
            let lastPlayTime = getPlaylistLastPlayTime (statement: queryStatement, atIndex: 3)
            
            var playlist: Playlist
            switch playlistType {
            case .Static:
                // Create an empty Static Playlist, with no Playables
                playlist = try PersistentStaticPlaylist (playlistDb: self, name: playlistName, description: "", loading: true)
            case .Dynamic:
                // Create an empty Dynamic Playlist, with no Base Playlist or Filter Expression
                playlist = try PersistentDynamicPlaylist (playlistDb: self, name: playlistName, description: "", loading: true)
            case .History:
                // Create an empty History Playlist, with no Base Playlist or Filter Expression
                playlist = try PersistentHistoryPlaylist (playlistDb: self, name: playlistName, description: "", loading: true)
            }
            playlist.set (lastPlayTime: lastPlayTime)
            playlistIDDict[playlistId] = playlist
        }
        
        // Round 2 - load data for each playlist in playlistDict1
        var playlistNameDict = [String: Playlist] ()   // Dictionary to hold all the playlists, keyed on Playlist's name.
        
        for (playlistId, playlist) in playlistIDDict {
            let staticPlaylist = playlist as? PersistentStaticPlaylist
            let dynamicPlaylist = playlist as? PersistentDynamicPlaylist
            let historyPlaylist = playlist as? PersistentHistoryPlaylist
            if staticPlaylist != nil {
                try loadStaticPlaylist (staticPlaylist: staticPlaylist!, playlistId: playlistId, allPlaylist: allPlaylist)
            }
            else if dynamicPlaylist != nil {
                try loadDynamicPlaylist (dynamicPlaylist: dynamicPlaylist!, playlistId: playlistId, playlistDict: playlistIDDict, allPlaylist: allPlaylist)
            }
            else if historyPlaylist != nil {
                try loadHistoryPlaylist (historyPlaylist: historyPlaylist!, playlistId: playlistId, playlistDict: playlistIDDict, allPlaylist: allPlaylist)
            } else {
                print ("Unexpected playlist type")
            }
            playlistNameDict[playlist.name] = playlist
        }
        
        return playlistNameDict
    }
}
