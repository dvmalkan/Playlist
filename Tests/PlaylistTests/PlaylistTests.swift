//
//  PlaylistTests.swift
//
//  Created by Deepak Malkan on 10/11/24.
//

import Testing
@testable import Playlist

@Suite("Playlist")
struct PlaylistTests {
    
    private static func getAllPlaylist () -> StaticPlaylist {
        return extractMusicItemsFromPath (path:"/Users/deepakmalkan/Music/Music/Media.localized")
    }
    
    static func getPlaylistManager () -> PlaylistManager {
        let allPlaylist = PlaylistTests.getAllPlaylist ()
        let playlistManager = PlaylistManager.sharedInit(allPlaylist: allPlaylist, loadMetadataTask: nil)
        
        return playlistManager
    }
    
    @Test func testAllPlaylist () async throws {
        let allPlaylist = PlaylistTests.getAllPlaylist ()
        #expect (allPlaylist.getPlayables() != nil)
    }
    
    @Test func testPlaylistManager () async throws {
        let playlistManager = PlaylistTests.getPlaylistManager ()
        #expect (playlistManager != nil)
    }
    
    @Test func testDynamicPlaylist () async throws {
        let playlistManager = PlaylistTests.getPlaylistManager ()
        #expect (playlistManager != nil)
        
        let allPlaylist = playlistManager.allPlaylist
        #expect (allPlaylist != nil)
        
        if #available(iOS 15, *) {
            await allPlaylist.loadMetadata ()
        } else {
            // No fallback on earlier versions
            #expect (Bool(false))
        }
        
        let dynamicPlaylist = DynamicPlaylist (name: "Lata", basePlaylist: allPlaylist, filterExpression: "Lata")
        let dynamicPlayables = dynamicPlaylist.getPlayables ()
        #expect(dynamicPlayables != nil)
        #expect(dynamicPlayables!.count > 0)
        
        let playable = dynamicPlayables![0]
        #expect(playable != nil)
        playable.play ()
    }
}
    
