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
    
    @available(iOS 15.0, *)
    private func createDb (baseName: String) throws -> PlaylistDb {
        let dbURL = getDbURL (baseName: baseName)
        try deleteDb (dbName: dbURL.path)
        return try openOrCreateDb (dbURL: dbURL)
    }
    
    @available(iOS 15.0, *)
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
    
    @available(iOS 15.0, *)
    @Test func testCreateDb () async throws {
        do {
            let playlistDb = try createDb (baseName: "\(#function)")
            playlistDb.close ()
        } catch {
            #expect (Bool(false))
        }
    }
    
    @available(iOS 15.0, *)
    @Test func testCreateEmptyStaticPlaylistDb () async throws {
        do {
            let playlistDb = try createDb (baseName: "\(#function)")
            let playlistRowId = try playlistDb.saveStaticPlaylist (dbKey: "sss")
            #expect (playlistRowId > 0)
            
            playlistDb.close ()
        } catch {
            #expect (Bool(false))
        }
    }
    
    @available(iOS 15.0, *)
    @Test func testCreateEmptySmartPlaylistDb () async throws {
        do {
            let playlistDb = try createDb (baseName: "\(#function)")
            let playlistRowId = try playlistDb.saveSmartPlaylist (dbKey: "ddd", basePlaylistRowId: ALL_PLAYLIST_ID, filterExpression: "")
            #expect (playlistRowId > 0)
            
            playlistDb.close ()
            
        } catch {
            #expect (Bool(false))
        }
    }
    
    @available(iOS 15.0, *)
    @Test func testCreateStaticPlaylistDb1 () async throws {
        do {
            let playlistDb = try createDb (baseName: "\(#function)")
            let playlistRowId = try playlistDb.saveStaticPlaylist (dbKey: "s1")
            #expect (playlistRowId > 0)
            
            let track01 = PlayableKey (dbSource: .LOCAL_FOLDER, primaryID: "track01")
            let track02 = PlayableKey (dbSource: .LOCAL_FOLDER, primaryID: "track02")
            try playlistDb.addStaticPlaylistPlayable (dbKey: "s1", playableKey: track01)
            try playlistDb.addStaticPlaylistPlayable (dbKey: "s1", playableKey: track02)
            
            playlistDb.close ()
        } catch {
        #expect (Bool(false))
        }
    }
    @available(iOS 15.0, *)
    @Test func testCreateStaticPlaylistDb2 () async throws {
        do {
            let playlistDb = try createDb (baseName: "\(#function)")
            let playlistRowId1 = try playlistDb.saveStaticPlaylist (dbKey: "s1")
            #expect (playlistRowId1 > 0)
            
            let track01 = PlayableKey (dbSource: .LOCAL_FOLDER, primaryID: "track01")
            let track02 = PlayableKey (dbSource: .LOCAL_FOLDER, primaryID: "track02")
            let track03 = PlayableKey (dbSource: .LOCAL_FOLDER, primaryID: "track03")
            
            try playlistDb.addStaticPlaylistPlayable (dbKey: "s1", playableKey: track01)
            try playlistDb.addStaticPlaylistPlayable (dbKey: "s1", playableKey: track02)
            
            let playlistRowId2 = try playlistDb.saveStaticPlaylist (dbKey: "s2")
            #expect (playlistRowId2 > 0)
            
            try playlistDb.addStaticPlaylistPlayable (dbKey: "s2", playableKey: track01)
            try playlistDb.addStaticPlaylistPlayable (dbKey: "s2", playableKey: track03)
            
            try playlistDb.removeStaticPlaylistPlayable (dbKey: "s1", playableKey: track02)
            
            playlistDb.close ()
        } catch {
        #expect (Bool(false))
        }
    }
    
    @available(iOS 15.0, *)
    @Test func testCreateSmartPlaylistDb1 () async throws {
        do {
            let playlistDb = try createDb (baseName: "\(#function)")
            let playlistRowId = try playlistDb.saveSmartPlaylist (dbKey: "d1", basePlaylistRowId: ALL_PLAYLIST_ID, filterExpression: "")
            #expect (playlistRowId > 0)
            
            try playlistDb.updateSmartPlaylistFilterExpression (dbKey: "d1", filterExpression: "dd1")
            
            playlistDb.close ()
        } catch {
        #expect (Bool(false))
        }
    }
    
    @available(iOS 15.0, *)
    @Test func testCreateSmartPlaylistDb2 () async throws {
        do {
            let playlistDb = try createDb (baseName: "\(#function)")
            let playlistRowId1 = try playlistDb.saveSmartPlaylist (dbKey: "d1", basePlaylistRowId: ALL_PLAYLIST_ID, filterExpression: "dd1")
            #expect (playlistRowId1 > 0)

            let playlistRowId2 = try playlistDb.saveSmartPlaylist (dbKey: "d2", basePlaylistRowId: ALL_PLAYLIST_ID, filterExpression: "")
            #expect (playlistRowId2 > 0)
            
            try playlistDb.updateSmartPlaylistFilterExpression (dbKey: "d2", filterExpression: "dd2")
            playlistDb.close ()
        } catch {
        #expect (Bool(false))
        }
    }

    @available(iOS 15.0, *)
    @Test func testRenamePlaylistDb () async throws {
        do {
            let playlistDb = try createDb (baseName: "\(#function)")
            let playlistRowId = try playlistDb.saveSmartPlaylist (dbKey: "r1", basePlaylistRowId: ALL_PLAYLIST_ID, filterExpression: "")
            #expect (playlistRowId > 0)
            
            try playlistDb.renameLocalPlaylist (key: "r1", newName: "new_r1")
            playlistDb.close ()
        } catch {
            #expect (Bool(false))
        }
    }
    
    @available(iOS 15.0, *)
    @Test func testUpdateFilterExpression () async throws {
        do {
            let playlistDb = try createDb (baseName: "\(#function)")
            let playlistRowId = try playlistDb.saveSmartPlaylist (dbKey: "f1", basePlaylistRowId: ALL_PLAYLIST_ID, filterExpression: "")
            #expect (playlistRowId > 0)
            
            try playlistDb.updateSmartPlaylistFilterExpression (dbKey: "f1", filterExpression: "fff")
            try playlistDb.updateSmartPlaylistFilterExpression (dbKey: "f1", filterExpression: "u_fff")
        } catch {
            #expect (Bool(false))
        }
    }
    
    @available(iOS 15.0, *)
    @Test func testDeleteSmartPlaylist () async throws {
        do {
            let playlistDb = try createDb (baseName: "\(#function)")
            let playlistRowId1 = try playlistDb.saveSmartPlaylist (dbKey: "f1", basePlaylistRowId: ALL_PLAYLIST_ID, filterExpression: "ff1")
            #expect (playlistRowId1 > 0)
            
            let playlistRowId2 = try playlistDb.saveSmartPlaylist (dbKey: "f2", basePlaylistRowId: ALL_PLAYLIST_ID, filterExpression: "ff2")
            #expect (playlistRowId2 > 0)
            
            try playlistDb.deletePlaylist (dbKey: "f1")
        } catch {
            #expect (Bool(false))
        }
    }
    
    @available(iOS 15, *)
    @Test func testStaticPlaylistLoad () async throws {
        do {
            let playlistDb = try createDb (baseName: "\(#function)")
            let playlistRowId = try playlistDb.saveStaticPlaylist (dbKey: "s1")
            #expect (playlistRowId > 0)
            
            let sample_1 = PlayableKey (dbSource: .LOCAL_FOLDER, primaryID: "Music/Unknown Artist/Unknown Album/sample-1.m4a")
            let sample_3 = PlayableKey (dbSource: .LOCAL_FOLDER, primaryID: "Music/Unknown Artist/Unknown Album/sample-3.mp3")
            
            try playlistDb.addStaticPlaylistPlayable (dbKey: "s1", playableKey: sample_1)
            try playlistDb.addStaticPlaylistPlayable (dbKey: "s1", playableKey: sample_3)
            
            if let allPlaylist = PlaylistTests.getAllPlaylist () {
                
                let playlistDict = try playlistDb.loadPlaylists (allPlaylist: allPlaylist, loadAppleMusicPlaylists: false)
                #expect (playlistDict.count == 1)
                
                let playlist = playlistDict["s1"]
                #expect (playlist !== nil)
                
                let playables = playlist!.getPlayables ()
                #expect(playables != nil)
                #expect(playables!.count == 2)
                
                playlistDb.close ()
            } else {
                #expect (Bool(false))
            }
        } catch {
        #expect (Bool(false))
        }
    }
    
    @available(iOS 15, *)
    @Test func testSmartPlaylistLoad () async throws {
        do {
            let playlistDb = try createDb (baseName: "\(#function)")
            let playlistRowId = try playlistDb.saveSmartPlaylist (dbKey: "d1", basePlaylistRowId: ALL_PLAYLIST_ID, filterExpression: "dd1")
            #expect (playlistRowId > 0)
            
            if let allPlaylist = PlaylistTests.getAllPlaylist() {
                let playlistDict = try playlistDb.loadPlaylists (allPlaylist: allPlaylist, loadAppleMusicPlaylists: false)
                #expect (playlistDict.count == 1)
                
                let playlist = playlistDict["d1"]
                #expect (playlist !== nil)
                
                playlistDb.close ()
            } else {
                #expect (Bool(false))
            }
        } catch {
        #expect (Bool(false))
        }
    }
    
    @available(iOS 15, *)
    @Test func testPlaylistLastPlayDb () async throws {
        do {
            let playlistDb = try createDb (baseName: "\(#function)")
            let playlistRowId = try playlistDb.saveSmartPlaylist (dbKey: "r1", basePlaylistRowId: ALL_PLAYLIST_ID, filterExpression: "rr1")
            #expect (playlistRowId > 0)

            let lastPlayTime = try playlistDb.updatePlaylistLastPlayTime (dbKey: "r1")
            
            if let allPlaylist = PlaylistTests.getAllPlaylist () {
                let playlistDict = try playlistDb.loadPlaylists (allPlaylist: allPlaylist, loadAppleMusicPlaylists: false)
                #expect (playlistDict.count == 1)
                
                let playlist = playlistDict["r1"]
                #expect (playlist !== nil)
                
                let loadedLastPlayTime = playlist!.lastPlayTime
                #expect (loadedLastPlayTime == lastPlayTime)
                
                playlistDb.close ()
            } else {
                #expect (Bool(false))
            }
        } catch {
            #expect (Bool(false))
        }
    }
}
