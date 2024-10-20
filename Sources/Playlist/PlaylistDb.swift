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

class PlaylistDb {
    var dbName: String
    var db: OpaquePointer?
    
    private let MAIN_PLAYLIST_TABLE = "main_playlist_table"
    private let STATIC_PLAYLIST_TABLE = "static_playlist_table"
    private let DYNAMIC_PLAYLIST_TABLE = "dynamic_playlist_table"
    private let PLAYLIST_ID = "playlist_id"
    private let PLAYLIST_NAME = "playlist_name"
    private let PLAYLIST_TYPE = "playlist_type"
    private let PLAYABLE_NAME = "playable_name"
    private let FILTER_EXPRESSION = "filter_expression"
    
    init (dbName: String) {
        self.dbName = dbName
    }
    
    public func openOrCreate () throws {
        // first try to open an existing database
        if sqlite3_open_v2 (self.dbName, &self.db, SQLITE_OPEN_READWRITE, nil) != SQLITE_OK {
            // try to create the database
            if sqlite3_open_v2 (self.dbName, &self.db, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE, nil) != SQLITE_OK {
                sqlite3_close (self.db)
                self.db = nil
                
                let errorMessage = String (cString: sqlite3_errmsg (db)!)
                throw ErrorPlaylistSQLite.CannotOpenOrCreateDb(errorMessage)
            }
        }
        
        // Create tables, if necessary
        try createTables ()
    }
    
    public func close () {
        sqlite3_close (self.db)
        self.db = nil
    }
    
    private func createTables () throws {
        try createMainPlaylistTable ()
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
    
    private func runStatement (statement: OpaquePointer?, normalReturn: Int32) throws {
        if sqlite3_step (statement) != normalReturn {
            sqlite3_finalize (statement)
            
            let errorMessage = String (cString: sqlite3_errmsg (db)!)
            throw ErrorPlaylistSQLite.CannotRunStatement(errorMessage)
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
    
    private func bindInt32 (statement: OpaquePointer?, valueIndex: Int, value: Int32) throws {
        if sqlite3_bind_int (statement, Int32(valueIndex), value) != SQLITE_OK {
            sqlite3_finalize (statement)
            
            let errorMessage = String (cString: sqlite3_errmsg (db)!)
            throw ErrorPlaylistSQLite.CannotBind(errorMessage)
        }
    }

    private func beginTransaction () throws {
        try prepareAndRunStatement(sqlString: "BEGIN")
    }
    
    private func commitTransaction () throws {
        try prepareAndRunStatement(sqlString: "COMMIT")
    }
    
    private func rollbackTransaction () throws {
        try prepareAndRunStatement(sqlString: "ROLLBACK")
    }

    private func createMainPlaylistTable () throws {
        let createTableSQL = "CREATE TABLE IF NOT EXISTS \(MAIN_PLAYLIST_TABLE)(\(PLAYLIST_NAME) TEXT UNIQUE NOT NULL, \(PLAYLIST_TYPE) TEXT);"
        try prepareAndRunStatement (sqlString: createTableSQL)
    }
    
    private func createStaticPlaylistTable () throws {
        let createTableSQL = "CREATE TABLE IF NOT EXISTS \(STATIC_PLAYLIST_TABLE)(\(PLAYLIST_ID) INTEGER, \(PLAYABLE_NAME) TEXT NOT NULL, PRIMARY KEY(\(PLAYLIST_ID), \(PLAYABLE_NAME)) FOREIGN KEY(\(PLAYLIST_ID)) REFERENCES \(MAIN_PLAYLIST_TABLE)(rowid)) WITHOUT ROWID;"
        try prepareAndRunStatement (sqlString: createTableSQL)
    }
    
    private func createDynamicPlaylistTable () throws {
        let createTableSQL = "CREATE TABLE IF NOT EXISTS \(DYNAMIC_PLAYLIST_TABLE)(\(PLAYLIST_ID) INTEGER PRIMARY KEY NOT NULL, \(FILTER_EXPRESSION) TEXT, FOREIGN KEY(\(PLAYLIST_ID)) REFERENCES \(MAIN_PLAYLIST_TABLE)(rowid));"
        try prepareAndRunStatement (sqlString: createTableSQL)
    }
    
    private func createPlaylist (playlistName: String, playlistType: PlaylistPersistentType) throws {
        let insertSQL = "INSERT INTO \(MAIN_PLAYLIST_TABLE) (\(PLAYLIST_NAME), \(PLAYLIST_TYPE)) VALUES (?, ?);"

        let insertStatement = try prepareStatement (sqlString: insertSQL)
        try bindText (statement: insertStatement, valueIndex: 1, value: playlistName)
        try bindText (statement: insertStatement, valueIndex: 2, value: playlistType.rawValue)
        
        try runStatement (statement: insertStatement, normalReturn: SQLITE_DONE)
        
        sqlite3_finalize (insertStatement)
    }
    
    public func createStaticPlaylist (playlistName: String) throws {
        try createPlaylist (playlistName: playlistName, playlistType: PlaylistPersistentType.Static)
    }

    public func createDynamicPlaylist (playlistName: String, filterExpression: String? = nil) throws {
        try beginTransaction ()
        do {
            try createPlaylist (playlistName: playlistName, playlistType: PlaylistPersistentType.Dynamic)
            guard let filterExpression = filterExpression else {
                try commitTransaction ()
                return
            }
            
            try insertDynamicPlaylistFilterExpression (playlistName: playlistName, filterExpression: filterExpression)
            try commitTransaction ()
        } catch let error {
            try rollbackTransaction ()
            throw error
        }
    }
    
    // PlaylistId is the rowid of MAIN_PLAYLIST_TABLE
    private func getPlaylistId (playlistName: String) throws -> Int32 {
        let querySQL = "SELECT rowid FROM \(MAIN_PLAYLIST_TABLE) WHERE \(PLAYLIST_NAME)='\(playlistName)';"

        let queryStatement = try prepareStatement(sqlString: querySQL)
        try runStatement (statement: queryStatement, normalReturn: SQLITE_ROW)
        let rowId = sqlite3_column_int (queryStatement, 0)

        sqlite3_finalize (queryStatement)
        return rowId
    }
    
    public func renamePlaylist (playlistName: String, newName: String) throws {
        let playlistId = try getPlaylistId (playlistName: playlistName)
        let updateSQL = "UPDATE \(MAIN_PLAYLIST_TABLE) SET \(PLAYLIST_NAME)='\(newName)' WHERE rowid=\(playlistId);"
        try prepareAndRunStatement (sqlString: updateSQL)
    }
    
    private func getPlaylistType (playlistId: Int32) throws -> PlaylistPersistentType? {
        let querySQL = "SELECT \(PLAYLIST_TYPE) FROM \(MAIN_PLAYLIST_TABLE) WHERE rowid=\(playlistId)"
        
        let queryStatement = try prepareStatement (sqlString: querySQL)
        try runStatement (statement: queryStatement, normalReturn: SQLITE_ROW)
        guard let textValue = sqlite3_column_text (queryStatement, 0) else {
            throw ErrorPlaylistSQLite.InvalidPlaylistType ("PlaylistPersistentType is missing or invalid")
        }
        let stringValue = String (cString: textValue)
        let playlistType = PlaylistPersistentType (rawValue: stringValue)

        sqlite3_finalize (queryStatement)
        return playlistType
    }
    
    public func deletePlaylist (playlistName: String) throws {
        let playlistId = try getPlaylistId (playlistName: playlistName)
        guard let playlistType = try getPlaylistType (playlistId: playlistId) else {
            throw ErrorPlaylistSQLite.InvalidPlaylistType ("PlaylistPersistentType is missing or invalid")
        }
        
        let playlistTable = playlistType == PlaylistPersistentType.Static ? STATIC_PLAYLIST_TABLE : DYNAMIC_PLAYLIST_TABLE
        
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

    public func addStaticPlaylistPlayable (playlistName: String, playableName: String) throws {
        let playlistId = try getPlaylistId (playlistName: playlistName)
        let insertSQL = "INSERT INTO \(STATIC_PLAYLIST_TABLE) (\(PLAYLIST_ID), \(PLAYABLE_NAME)) VALUES (?, ?);"

        let insertStatement = try prepareStatement (sqlString: insertSQL)
        try bindInt32 (statement: insertStatement, valueIndex: 1, value: playlistId)
        try bindText (statement: insertStatement, valueIndex: 2, value: playableName)
        try runStatement (statement: insertStatement, normalReturn: SQLITE_DONE)
        
        sqlite3_finalize (insertStatement)
    }
    
    public func removeStaticPlaylistPlayable (playlistName: String, playableName: String) throws {
        let playlistId = try getPlaylistId (playlistName: playlistName)
        let deleteSQL = "DELETE FROM \(STATIC_PLAYLIST_TABLE) WHERE \(PLAYLIST_ID)='\(playlistId)' AND \(PLAYABLE_NAME)='\(playableName)';"

        let deleteStatement = try prepareStatement (sqlString: deleteSQL)
        try runStatement (statement: deleteStatement, normalReturn: SQLITE_DONE)

       sqlite3_finalize (deleteStatement)
    }

    public func insertDynamicPlaylistFilterExpression (playlistName: String, filterExpression: String) throws {
        let playlistId = try getPlaylistId (playlistName: playlistName)
        let insertSQL = "INSERT INTO \(DYNAMIC_PLAYLIST_TABLE) (\(PLAYLIST_ID), \(FILTER_EXPRESSION)) VALUES (?, ?);"

        let insertStatement = try prepareStatement (sqlString: insertSQL)
        try bindInt32 (statement: insertStatement, valueIndex: 1, value: playlistId)
        try bindText (statement: insertStatement, valueIndex: 2, value: filterExpression)
        try runStatement (statement: insertStatement, normalReturn: SQLITE_DONE)
        
        sqlite3_finalize (insertStatement)
    }

    public func updateDynamicPlaylistFilterExpression (playlistName: String, filterExpression: String) throws {
        let playlistId = try getPlaylistId (playlistName: playlistName)
        let updateSQL = "UPDATE \(DYNAMIC_PLAYLIST_TABLE) SET \(FILTER_EXPRESSION)='\(filterExpression)' WHERE \(PLAYLIST_ID)=\(playlistId);"
        let updateStatement = try prepareStatement (sqlString: updateSQL)
        try runStatement (statement: updateStatement, normalReturn: SQLITE_DONE)
        
        sqlite3_finalize (updateStatement)
    }
    
    /* Reference code from the links above
    static func exec_sql (db: OpaquePointer?) {
        if sqlite3_exec (db, "create table if not exists test (id integer primary key autoincrement, name text)", nil, nil, nil) != SQLITE_OK {
            let errmsg = String (cString: sqlite3_errmsg (db)!)
            print("error creating table: \(errmsg)")
        }
    }
    
    static func prepare_sql (db: OpaquePointer?) {
        var statement: OpaquePointer?
        if sqlite3_prepare_v2(db, "insert into test (name) values (?)", -1, &statement, nil) != SQLITE_OK {
            let errmsg = String(cString: sqlite3_errmsg(db)!)
            print("error preparing insert: \(errmsg)")
        }
        
        if sqlite3_bind_text (statement, 1, "foo", -1, SQLITE_TRANSIENT) != SQLITE_OK {
            let errmsg = String (cString: sqlite3_errmsg(db)!)
            print("failure binding foo: \(errmsg)")
        }
        
        if sqlite3_step (statement) != SQLITE_DONE {
            let errmsg = String (cString: sqlite3_errmsg(db)!)
            print ("failure inserting foo: \(errmsg)")
        }
    }
    
    func insert (db: OpaquePointer?) {
        let insertStatementSQL = "INSERT INTO Contact (Id, Name) VALUES (?, ?);"
        
        var insertStatement: OpaquePointer?
        // Compile the SQL statement into byte code and returns a status code
        if sqlite3_prepare_v2 (db, insertStatementSQL, -1, &insertStatement, nil) == SQLITE_OK {
            // Bind an Int value that represents ID
            // https://www.sqlite.org/c3ref/bind_blob.html
            let id: Int32 = 1
            sqlite3_bind_int (insertStatement, 1, id)
            
            // Bind a String value that represents Name
            let name: NSString = "Ray"
            sqlite3_bind_text (insertStatement, 2, name.utf8String, -1, nil)
            
            // Execute the insertStatement
            if sqlite3_step (insertStatement) == SQLITE_DONE {
                print ("\nSuccessfully inserted row.")
            } else {
                print ("\nCould not insert row.")
            }
        } else {
            print ("\nINSERT statement is not prepared.")
        }
        // Finalize deletes the "insertStatement" to free associated resources
        sqlite3_finalize(insertStatement)
    }
    
    func query (db: OpaquePointer?) {
        let queryStatementSQL = "SELECT * FROM Contact;"

        var queryStatement: OpaquePointer?
        if sqlite3_prepare_v2 (db, queryStatementSQL, -1, &queryStatement, nil) == SQLITE_OK {
            if sqlite3_step (queryStatement) == SQLITE_ROW {
                
                // Get the "id" at column index 0
                let id = sqlite3_column_int (queryStatement, 0)
                
                // Get the "name" at column index 1
                guard let queryResultCol1 = sqlite3_column_text (queryStatement, 1) else {
                    print("Query result is nil")
                    return
                }
                
                let name = String (cString: queryResultCol1)
                
                print("\nQuery Result:")
                print("\(id) | \(name)")
            } else {
                print("\nQuery returned no results.")
            }
        } else {
            let errorMessage = String (cString: sqlite3_errmsg(db))
            print("\nQuery is not prepared \(errorMessage)")
        }
        
        sqlite3_finalize (queryStatement)
    }
     
     func delete() {
        let deleteStatementString = "DELETE FROM Contact WHERE Id = 1;"

       var deleteStatement: OpaquePointer?
       if sqlite3_prepare_v2(db, deleteStatementString, -1, &deleteStatement, nil) ==
           SQLITE_OK {
         if sqlite3_step(deleteStatement) == SQLITE_DONE {
           print("\nSuccessfully deleted row.")
         } else {
           print("\nCould not delete row.")
         }
       } else {
         print("\nDELETE statement could not be prepared")
       }
       
       sqlite3_finalize(deleteStatement)
     }

     
     func query() {
        let queryStatementString = "SELECT * FROM Contact;"

       var queryStatement: OpaquePointer?
       // 1
       if sqlite3_prepare_v2(db, queryStatementString, -1, &queryStatement, nil) ==
           SQLITE_OK {
         // 2
         if sqlite3_step(queryStatement) == SQLITE_ROW {
           // 3
           let id = sqlite3_column_int(queryStatement, 0)
           // 4
           guard let queryResultCol1 = sqlite3_column_text(queryStatement, 1) else {
             print("Query result is nil")
             return
           }
           let name = String(cString: queryResultCol1)
           // 5
           print("\nQuery Result:")
           print("\(id) | \(name)")
       } else {
           print("\nQuery returned no results.")
       }
       } else {
           // 6
         let errorMessage = String(cString: sqlite3_errmsg(db))
         print("\nQuery is not prepared \(errorMessage)")
       }
       // 7
       sqlite3_finalize(queryStatement)
     }

     func update() {
       let updateStatementString = "UPDATE Contact SET Name = 'Adam' WHERE Id = 1;"
       var updateStatement: OpaquePointer?
       if sqlite3_prepare_v2(db, updateStatementString, -1, &updateStatement, nil) ==
           SQLITE_OK {
         if sqlite3_step(updateStatement) == SQLITE_DONE {
           print("\nSuccessfully updated row.")
         } else {
           print("\nCould not update row.")
         }
       } else {
         print("\nUPDATE statement is not prepared")
       }
       sqlite3_finalize(updateStatement)
     }

     */
}
