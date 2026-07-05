//
//  PlaylistTests.swift
//
//  Created by Deepak Malkan on 10/11/24.
//

import Foundation
import Testing
@testable import Playlist

@Suite("Playlist")
struct PlaylistTests {
    
    @available(iOS 15, *)
    static func getAllPlaylist () -> FolderPlaylist? {
        let folder = "/Users/deepakmalkan/Music/Music/Media.localized"
        let folderURL = URL (fileURLWithPath: folder)
        do {
            let folderPlaylist = try FolderPlaylist (url: folderURL, playlistDb: nil, name: ALL_EMBEDDED_PLAYLIST_NAME, description: ALL_EMBEDDED_PLAYLIST_DESCRIPTION)
            return folderPlaylist
        }
        catch {
            return nil
        }
    }
    
    @available(iOS 15, *)
    static func getPlaylistManager () -> PlaylistManager? {
        guard let allPlaylist = PlaylistTests.getAllPlaylist () else { return nil }
        
        let settings = PlaylistSettings.sharedInit ()
        let playlistManager = PlaylistManager.sharedInit (allPlaylist: allPlaylist, settings:settings)
        
        return playlistManager
    }
    
    @available(iOS 15, *)
    @Test func testAllPlaylist () async throws {
        let allPlaylist = PlaylistTests.getAllPlaylist ()
        #expect (allPlaylist?.getPlayables () != nil)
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
        
        let allPlaylist = playlistManager?.allPlaylist
        #expect (allPlaylist != nil)
        
        do {
            let dynamicPlaylist = try DynamicPlaylist (name: "Lata", description: "", basePlaylist: allPlaylist, filterExpression: "Lata")
            let dynamicPlayables = dynamicPlaylist.getPlayables ()
            #expect (dynamicPlayables != nil)
            #expect (dynamicPlayables!.count > 0)
            
            let playable = dynamicPlayables![0]
            playable.play ()
        }
        catch {
            #expect (Bool(false))
        }
    }
}
    
