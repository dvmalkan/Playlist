//
//  PlaylistTests.swift
//
//  Created by Deepak Malkan on 10/11/24.
//

import Testing
@testable import Playlist

@Suite("Playlist")
struct PlaylistTests {
    
    @available(iOS 15, *)
    static func getAllPlaylist () -> StaticPlaylist {
        return loadAllFileURLPlaylistFromPath (path:"/Users/deepakmalkan/Music/Music/Media.localized")
    }
    
    @available(iOS 15, *)
    static func getPlaylistManager () -> PlaylistManager {
        let allPlaylist = PlaylistTests.getAllPlaylist ()
        let playlistManager = PlaylistManager.sharedInit(allPlaylist: allPlaylist)
        
        return playlistManager
    }
    
    @available(iOS 15, *)
    @Test func testAllPlaylist () async throws {
        let allPlaylist = PlaylistTests.getAllPlaylist ()
        #expect (allPlaylist.getPlayables() != nil)
    }
    
    @available(iOS 15, *)
    @Test func testPlaylistManager () async throws {
        let playlistManager = PlaylistTests.getPlaylistManager ()
        #expect (playlistManager != nil)
    }
    
    @available(iOS 15, *)
    @Test func testDynamicPlaylist () async throws {
        let playlistManager = PlaylistTests.getPlaylistManager ()
        #expect (playlistManager != nil)
        
        let allPlaylist = playlistManager.allPlaylist
        #expect (allPlaylist != nil)
        
        let dynamicPlaylist = try! DynamicPlaylist (name: "Lata", description: "", basePlaylist: allPlaylist, filterExpression: "Lata")
        let dynamicPlayables = dynamicPlaylist.getPlayables ()
        #expect(dynamicPlayables != nil)
        #expect(dynamicPlayables!.count > 0)
        
        let playable = dynamicPlayables![0]
        #expect(playable != nil)
        playable.play ()
    }
}
    
