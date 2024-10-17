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
    private let PLAYLIST_NAME = "playlist_name"
    private let PLAYLIST_TYPE = "playlist_type"
    private let PLAYABLE_NAME = "playable_name"
    private let FILTER_EXPRESSION = "filter_expression"
    
    internal static let SQLITE_STATIC = unsafeBitCast (0, to: sqlite3_destructor_type.self)
    internal static let SQLITE_TRANSIENT = unsafeBitCast (-1, to: sqlite3_destructor_type.self)
    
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
    
    private func runStatementSingleStep (statement: OpaquePointer?) throws {
        if sqlite3_step (statement) != SQLITE_DONE {
            sqlite3_finalize (statement)
            
            let errorMessage = String (cString: sqlite3_errmsg (db)!)
            throw ErrorPlaylistSQLite.CannotCreateTable(errorMessage)
        }
    }
    
    private func bindText (statement: OpaquePointer?, valueIndex: Int, value: String) throws {
        if sqlite3_bind_text (statement, Int32(valueIndex), NSString(string: value).utf8String, -1, nil) != SQLITE_OK {
            sqlite3_finalize (statement)
            
            let errorMessage = String (cString: sqlite3_errmsg (db)!)
            throw ErrorPlaylistSQLite.CannotBindText(errorMessage)

        }
    }

    private func createTable (tableSQL: String) throws {
        let createTableStatement = try prepareStatement (sqlString: tableSQL)
        try runStatementSingleStep(statement: createTableStatement)
        
        // Finalize deletes the "createTableStatement" to free associated resources
        sqlite3_finalize (createTableStatement)
    }
    
    private func createMainPlaylistTable () throws {
        let createTableSQL = "CREATE TABLE IF NOT EXISTS \(MAIN_PLAYLIST_TABLE)(\(PLAYLIST_NAME) TEXT PRIMARY KEY NOT NULL, \(PLAYLIST_TYPE) TEXT);"
        try createTable (tableSQL: createTableSQL)
    }
    
    private func createStaticPlaylistTable () throws {
        let createTableSQL = "CREATE TABLE IF NOT EXISTS \(STATIC_PLAYLIST_TABLE)(\(PLAYLIST_NAME) TEXT NOT NULL, \(PLAYABLE_NAME) TEXT NOT NULL, PRIMARY KEY(\(PLAYLIST_NAME), \(PLAYABLE_NAME)) FOREIGN KEY(\(PLAYLIST_NAME)) REFERENCES \(MAIN_PLAYLIST_TABLE)(\(PLAYLIST_NAME)));"
        try createTable (tableSQL: createTableSQL)
    }
    
    private func createDynamicPlaylistTable () throws {
        let createTableSQL = "CREATE TABLE IF NOT EXISTS \(DYNAMIC_PLAYLIST_TABLE)(\(PLAYLIST_NAME) TEXT PRIMARY KEY NOT NULL, \(FILTER_EXPRESSION) TEXT, FOREIGN KEY(\(PLAYLIST_NAME)) REFERENCES \(MAIN_PLAYLIST_TABLE)(\(PLAYLIST_NAME)));"
        try createTable (tableSQL: createTableSQL)
    }
    
    private func insertMainPlaylistTableRow (playlistName: String, playlistType: PlaylistPersistentType) throws {
        let insertStatementSQL = "INSERT INTO \(MAIN_PLAYLIST_TABLE) (\(PLAYLIST_NAME), \(PLAYLIST_TYPE)) VALUES (?, ?);"

        let insertStatement = try prepareStatement (sqlString: insertStatementSQL)
        try bindText (statement: insertStatement, valueIndex: 1, value: playlistName)
        try bindText (statement: insertStatement, valueIndex: 2, value: playlistType.rawValue)
        try runStatementSingleStep (statement: insertStatement)
        
        sqlite3_finalize (insertStatement)
    }
    
    public func insertStaticPlaylistRowInMainPlaylistTable (playlistName: String) throws {
        try insertMainPlaylistTableRow (playlistName: playlistName, playlistType: PlaylistPersistentType.Static)
    }

    public func insertDynamicPlaylistRowInMainPlaylistTable (playlistName: String) throws {
        try insertMainPlaylistTableRow (playlistName: playlistName, playlistType: PlaylistPersistentType.Dynamic)
    }

    public func insertStaticPlaylistTableRow (playlistName: String, playableName: String) throws {
        let insertStatementSQL = "INSERT INTO \(STATIC_PLAYLIST_TABLE) (\(PLAYLIST_NAME), \(PLAYABLE_NAME)) VALUES (?, ?);"

        let insertStatement = try prepareStatement (sqlString: insertStatementSQL)
        try bindText (statement: insertStatement, valueIndex: 1, value: playlistName)
        try bindText (statement: insertStatement, valueIndex: 2, value: playableName)
        try runStatementSingleStep (statement: insertStatement)
        
        sqlite3_finalize (insertStatement)
    }
    
    public func insertDynamicPlaylistTableRow (playlistName: String, filterExpression: String) throws {
        let insertStatementSQL = "INSERT INTO \(DYNAMIC_PLAYLIST_TABLE) (\(PLAYLIST_NAME), \(FILTER_EXPRESSION)) VALUES (?, ?);"

        let insertStatement = try prepareStatement (sqlString: insertStatementSQL)
        try bindText (statement: insertStatement, valueIndex: 1, value: playlistName)
        try bindText (statement: insertStatement, valueIndex: 2, value: filterExpression)
        try runStatementSingleStep (statement: insertStatement)
        
        sqlite3_finalize (insertStatement)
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
     */
}
