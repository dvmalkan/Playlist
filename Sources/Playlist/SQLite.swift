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

class mySQLite {
    
    internal static let SQLITE_STATIC = unsafeBitCast (0, to: sqlite3_destructor_type.self)
    internal static let SQLITE_TRANSIENT = unsafeBitCast (-1, to: sqlite3_destructor_type.self)
    
    static func openDB (dbName: String) -> OpaquePointer? {
        let fileURL = try! FileManager.default
            .url (for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            .appendingPathComponent (dbName)
        
        // open database
        var db: OpaquePointer?
        guard sqlite3_open (fileURL.path, &db) == SQLITE_OK else {
            print("error opening database")
            sqlite3_close (db)
            return nil
        }
        
        return db
    }
    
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
    
    func createTable (db: OpaquePointer?) {
        let createTableSQL = """
        CREATE TABLE Contact(Id INT PRIMARY KEY NOT NULL, Name CHAR(255));
        """
        
        var createTableStatement: OpaquePointer?
        // Compile the SQL statement into byte code and returns a status code
        if sqlite3_prepare_v2 (db, createTableSQL, -1, &createTableStatement, nil) == SQLITE_OK {
            // Runs the compiled statement. In this case, we only step once because this statement has a single result
            if sqlite3_step (createTableStatement) == SQLITE_DONE {
                print ("\nTable created.")
            } else {
                print ("\nTable is not created.")
            }
        } else {
            print ("\nCREATE TABLE statement is not prepared.")
        }
        
        // Finalize deletes the "createTableStatement" to free associated resources
        sqlite3_finalize (createTableStatement)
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

}
