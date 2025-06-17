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
    
    private func createDb (baseName: String) throws -> PlaylistDb {
        let dbURL = getDbURL (baseName: baseName)
        try deleteDb (dbName: dbURL.path)
        return try openOrCreateDb (dbURL: dbURL)
    }
    
    private func openOrCreateDb (dbURL: URL) throws -> PlaylistDb {
        let playlistDb = PlaylistDb (dbURL: dbURL)
        try playlistDb.openOrCreate ()
        
        return playlistDb
    }
    
    private func getDbURL (baseName: String) -> URL {
        // let fileURL = try! FileManager.default.url(for: .applicationDirectory, in: .userDomainMask, appropriateFor: nil, create: false)
        
        // The baseName is actually a function name, so we strip out "()" from the end of the baseName string
        let fileName = baseName.removeCharacters (from: " ()")
        let fileURL = URL (string: "\(sqliteDbFolder)\(fileName).db")
        return fileURL!
    }
    @Test func testCreateDb () async throws {
        do {
            let dbURL = getDbURL (baseName: "\(#function)")
            let playlistDb = try openOrCreateDb (dbURL: dbURL)
            playlistDb.close ()
        } catch {
            #expect (Bool(false))
        }
        
    }
    
    @Test func testCreateEmptyStaticPlaylistDb () async throws {
        do {
            let playlistDb = try createDb (baseName: "\(#function)")
            try playlistDb.saveStaticPlaylist (playlistName: "sss")
            playlistDb.close ()
        } catch {
            #expect (Bool(false))
        }
    }
    
    @Test func testCreateEmptyDynamicPlaylistDb () async throws {
        do {
            let playlistDb = try createDb (baseName: "\(#function)")
            try playlistDb.saveDynamicPlaylist (playlistName: "ddd", basePlaylistName: ALL_USER_PLAYLIST_NAME)
            playlistDb.close ()
        } catch {
            #expect (Bool(false))
        }
    }
    
    @Test func testCreateStaticPlaylistDb1 () async throws {
        do {
            let playlistDb = try createDb (baseName: "\(#function)")
            try playlistDb.saveStaticPlaylist (playlistName: "s1")
            try playlistDb.addStaticPlaylistPlayable (playlistName: "s1", playableName: "track01")
            try playlistDb.addStaticPlaylistPlayable (playlistName: "s1", playableName: "track02")
            
            playlistDb.close ()
        } catch {
        #expect (Bool(false))
        }
    }
    @Test func testCreateStaticPlaylistDb2 () async throws {
        do {
            let playlistDb = try createDb (baseName: "\(#function)")
            try playlistDb.saveStaticPlaylist (playlistName: "s1")
            try playlistDb.addStaticPlaylistPlayable (playlistName: "s1", playableName: "track01")
            try playlistDb.addStaticPlaylistPlayable (playlistName: "s1", playableName: "track02")
            
            try playlistDb.saveStaticPlaylist (playlistName: "s2")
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
            let playlistDb = try createDb (baseName: "\(#function)")
            try playlistDb.saveDynamicPlaylist (playlistName: "d1", basePlaylistName: ALL_USER_PLAYLIST_NAME)
            try playlistDb.updateDynamicPlaylistFilterExpression (playlistName: "d1", filterExpression: "dd1")
            
            try playlistDb.saveStaticPlaylist (playlistName: "d2")
            try playlistDb.updateDynamicPlaylistFilterExpression (playlistName: "d2", filterExpression: "dd2")
            playlistDb.close ()
        } catch {
        #expect (Bool(false))
        }
    }
    
    @Test func testCreateDynamicPlaylistDb2 () async throws {
        do {
            let playlistDb = try createDb (baseName: "\(#function)")
            try playlistDb.saveDynamicPlaylist (playlistName: "d1", basePlaylistName: ALL_USER_PLAYLIST_NAME, filterExpression: "dd1")
            
            try playlistDb.saveDynamicPlaylist (playlistName: "d2", basePlaylistName: ALL_USER_PLAYLIST_NAME)
            try playlistDb.updateDynamicPlaylistFilterExpression (playlistName: "d2", filterExpression: "dd2")
            playlistDb.close ()
        } catch {
        #expect (Bool(false))
        }
    }

    @Test func testRenamePlaylistDb () async throws {
        do {
            let playlistDb = try createDb (baseName: "\(#function)")
            try playlistDb.saveDynamicPlaylist (playlistName: "r1", basePlaylistName: ALL_USER_PLAYLIST_NAME)
            try playlistDb.renamePlaylist(playlistName: "r1", newName: "new_r1")
            playlistDb.close ()
        } catch {
            #expect (Bool(false))
        }
    }
    
    @Test func testUpdateFilterExpression () async throws {
        do {
            let playlistDb = try createDb (baseName: "\(#function)")
            try playlistDb.saveDynamicPlaylist (playlistName: "f1", basePlaylistName: ALL_USER_PLAYLIST_NAME)
            try playlistDb.updateDynamicPlaylistFilterExpression (playlistName: "f1", filterExpression: "fff")
            try playlistDb.updateDynamicPlaylistFilterExpression (playlistName: "f1", filterExpression: "u_fff")
        } catch {
            #expect (Bool(false))
        }
    }
    
    @Test func testDeleteDynamicPlaylist () async throws {
        do {
            let playlistDb = try createDb (baseName: "\(#function)")
            try playlistDb.saveDynamicPlaylist (playlistName: "f1", basePlaylistName: ALL_USER_PLAYLIST_NAME, filterExpression: "ff1")
            try playlistDb.saveDynamicPlaylist (playlistName: "f2", basePlaylistName: ALL_USER_PLAYLIST_NAME, filterExpression: "ff2")
            
            try playlistDb.deletePlaylist(playlistName: "f1")
        } catch {
            #expect (Bool(false))
        }
    }
    
    @available(iOS 15, *)
    @Test func testStaticPlaylistLoad () async throws {
        do {
            let playlistDb = try createDb (baseName: "\(#function)")
            try playlistDb.saveStaticPlaylist (playlistName: "s1")
            try playlistDb.addStaticPlaylistPlayable (playlistName: "s1", playableName: "sample-1")
            try playlistDb.addStaticPlaylistPlayable (playlistName: "s1", playableName: "sample-3")
            
            let allPlaylist = PlaylistTests.getAllPlaylist ()
            let playlistDict = try playlistDb.load (allPlaylist: allPlaylist)
            #expect (playlistDict != nil)
            #expect (playlistDict.count == 1)
            
            let playlist = playlistDict["s1"]
            #expect (playlist !== nil)
            
            let playables = playlist!.getPlayables ()
            #expect(playables != nil)
            #expect(playables!.count == 2)

            playlistDb.close ()
        } catch {
        #expect (Bool(false))
        }
    }
    
    @available(iOS 15, *)
    @Test func testDynamicPlaylistLoad () async throws {
        do {
            let playlistDb = try createDb (baseName: "\(#function)")
            try playlistDb.saveDynamicPlaylist (playlistName: "d1", basePlaylistName: ALL_USER_PLAYLIST_NAME)
            try playlistDb.updateDynamicPlaylistFilterExpression (playlistName: "d1", filterExpression: "dd1")
            
            let allPlaylist = PlaylistTests.getAllPlaylist()
            let playlistDict = try playlistDb.load (allPlaylist: allPlaylist)
            #expect (playlistDict != nil)
            #expect (playlistDict.count == 1)

            let playlist = playlistDict["d1"]
            #expect (playlist !== nil)
            
            playlistDb.close ()
        } catch {
        #expect (Bool(false))
        }
    }
    
    @Test func testPlaylistLastPlayDb () async throws {
        do {
            let playlistDb = try createDb (baseName: "\(#function)")
            try playlistDb.saveDynamicPlaylist (playlistName: "r1", basePlaylistName: ALL_USER_PLAYLIST_NAME, filterExpression: "rr1")

            let now = Date()
            let formatter = ISO8601DateFormatter ()
            let lastPlayTime = formatter.string (from: now)
            try playlistDb.updatePlaylistLastPlayTime (playlistName: "r1", lastPlayTime: lastPlayTime)
            
            let allPlaylist = PlaylistTests.getAllPlaylist ()
            let playlistDict = try playlistDb.load (allPlaylist: allPlaylist)
            #expect (playlistDict != nil)
            #expect (playlistDict.count == 1)
            
            let playlist = playlistDict["r1"]
            #expect (playlist !== nil)
            
            let loadedLastPlayTime = playlist!.lastPlayTime
            #expect (loadedLastPlayTime == lastPlayTime)
            
            playlistDb.close ()
        } catch {
            #expect (Bool(false))
        }
    }
}
