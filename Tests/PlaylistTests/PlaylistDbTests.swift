//
//  PlaylistDbTests.swift
//  Playlist
//
//  Created by Deepak Malkan on 10/20/24.
//

import Testing
import Foundation
@testable import Playlist

@Suite("Playlist")
struct PlaylistDbTests {
    let sqliteDbFolder = "/Users/deepakmalkan/testdata/"

    private func deleteDb (dbName: String) throws {
        let fileManager = FileManager.default
        
        if fileManager.fileExists (atPath: dbName) {
            // Delete file
            try fileManager.removeItem (atPath: dbName)
            } else {
                print ("SqliteDb test file does not exist")
            }
    }
    
    private func openOrCreateDb (dbName: String) throws -> PlaylistDb {
        let playlistDb = PlaylistDb (dbName: dbName)
        try playlistDb.openOrCreate ()
        
        return playlistDb
    }
    
    private func getDbName (baseName: String) -> String {
        // The baseName is actually a function name, so we strip out "()" from the end of the baseName string
        return "\(sqliteDbFolder)\(baseName.removeCharacters(from: " ()")).db"
    }
    @Test func testCreateDb () async throws {
        do {
            let dbName = getDbName (baseName: "\(#function)")
            let playlistDb = try openOrCreateDb (dbName: dbName)
            playlistDb.close ()
        } catch {
            #expect (Bool(false))
        }
        
    }
    
    @Test func testCreateEmptyStaticPlaylistDb () async throws {
        do {
            let dbName = getDbName (baseName: "\(#function)")
            try deleteDb (dbName: dbName)
            let playlistDb = try openOrCreateDb (dbName: dbName)
            try playlistDb.createStaticPlaylist (playlistName: "sss")
            playlistDb.close ()
        } catch {
            #expect (Bool(false))
        }
    }
    
    @Test func testCreateEmptyDynamicPlaylistDb () async throws {
        do {
            let dbName = getDbName (baseName: "\(#function)")
            try deleteDb (dbName: dbName)
            let playlistDb = try openOrCreateDb (dbName: dbName)
            try playlistDb.createDynamicPlaylist (playlistName: "ddd")
            playlistDb.close ()
        } catch {
            #expect (Bool(false))
        }
    }
    
    @Test func testCreateStaticPlaylistDb1 () async throws {
        do {
            let dbName = getDbName (baseName: "\(#function)")
            try deleteDb (dbName: dbName)
            let playlistDb = try openOrCreateDb (dbName: dbName)
            try playlistDb.createStaticPlaylist (playlistName: "s1")
            try playlistDb.addStaticPlaylistPlayable (playlistName: "s1", playableName: "track01")
            try playlistDb.addStaticPlaylistPlayable (playlistName: "s1", playableName: "track02")
            
            playlistDb.close ()
        } catch {
        #expect (Bool(false))
        }
    }
    @Test func testCreateStaticPlaylistDb2 () async throws {
        do {
            let dbName = getDbName (baseName: "\(#function)")
            try deleteDb (dbName: dbName)
            let playlistDb = try openOrCreateDb (dbName: dbName)
            try playlistDb.createStaticPlaylist (playlistName: "s1")
            try playlistDb.addStaticPlaylistPlayable (playlistName: "s1", playableName: "track01")
            try playlistDb.addStaticPlaylistPlayable (playlistName: "s1", playableName: "track02")
            
            try playlistDb.createStaticPlaylist (playlistName: "s2")
            try playlistDb.addStaticPlaylistPlayable (playlistName: "s2", playableName: "track01")
            try playlistDb.addStaticPlaylistPlayable (playlistName: "s2", playableName: "track03")
            
            try playlistDb.removeStaticPlaylistPlayable (playlistName: "s1", playableName: "track02")
            
            playlistDb.close ()
        } catch {
        #expect (Bool(false))
        }
    }
    
    @Test func testCreateDynamicPlaylistDb1 () async throws {
        do {
            let dbName = getDbName (baseName: "\(#function)")
            try deleteDb (dbName: dbName)
            let playlistDb = try openOrCreateDb (dbName: dbName)
            try playlistDb.createDynamicPlaylist (playlistName: "d1")
            try playlistDb.insertDynamicPlaylistFilterExpression (playlistName: "d1", filterExpression: "dd1")
            
            try playlistDb.createStaticPlaylist (playlistName: "d2")
            try playlistDb.insertDynamicPlaylistFilterExpression (playlistName: "d2", filterExpression: "dd2")
            playlistDb.close ()
        } catch {
        #expect (Bool(false))
        }
    }
    
    @Test func testCreateDynamicPlaylistDb2 () async throws {
        do {
            let dbName = getDbName (baseName: "\(#function)")
            try deleteDb (dbName: dbName)
            let playlistDb = try openOrCreateDb (dbName: dbName)
            try playlistDb.createDynamicPlaylist (playlistName: "d1", filterExpression: "dd1")
            
            try playlistDb.createStaticPlaylist (playlistName: "d2")
            try playlistDb.insertDynamicPlaylistFilterExpression (playlistName: "d2", filterExpression: "dd2")
            playlistDb.close ()
        } catch {
        #expect (Bool(false))
        }
    }

    @Test func testRenamePlaylistDb () async throws {
        do {
            let dbName = getDbName (baseName: "\(#function)")
            try deleteDb (dbName: dbName)
            let playlistDb = try openOrCreateDb (dbName: dbName)
            try playlistDb.createDynamicPlaylist (playlistName: "r1")
            try playlistDb.renamePlaylist(playlistName: "r1", newName: "new_r1")
            playlistDb.close ()
        } catch {
            #expect (Bool(false))
        }
    }
    
    @Test func testUpdateFilterExpression () async throws {
        do {
            let dbName = getDbName (baseName: "\(#function)")
            try deleteDb (dbName: dbName)
            let playlistDb = try openOrCreateDb (dbName: dbName)
            try playlistDb.createDynamicPlaylist (playlistName: "f1")
            try playlistDb.insertDynamicPlaylistFilterExpression (playlistName: "f1", filterExpression: "fff")
            try playlistDb.updateDynamicPlaylistFilterExpression (playlistName: "f1", filterExpression: "u_fff")
        } catch {
            #expect (Bool(false))
        }
    }
    
    @Test func testDeleteDynamicPlaylist () async throws {
        do {
            let dbName = getDbName (baseName: "\(#function)")
            try deleteDb (dbName: dbName)
            let playlistDb = try openOrCreateDb (dbName: dbName)
            try playlistDb.createDynamicPlaylist (playlistName: "f1", filterExpression: "ff1")
            try playlistDb.createDynamicPlaylist (playlistName: "f2", filterExpression: "ff2")
            
            try playlistDb.deletePlaylist(playlistName: "f1")
        } catch {
            #expect (Bool(false))
        }
    }
}
