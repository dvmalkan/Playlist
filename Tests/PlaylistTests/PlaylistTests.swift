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
    
    @available(iOS 16, *)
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
    
    @available(iOS 16, *)
    static func getPlaylistManager () -> PlaylistManager? {
        guard let allPlaylist = PlaylistTests.getAllPlaylist () else { return nil }
        
        let settings = PlaylistSettings ()
        let playlistManager = PlaylistManager (allPlaylist: allPlaylist, settings:settings)
        
        return playlistManager
    }
    
    @available(iOS 16, *)
    @Test func testAllPlaylist () async throws {
        let allPlaylist = PlaylistTests.getAllPlaylist ()
        #expect (allPlaylist?.getPlayables () != nil)
    }
    
    @available(iOS 16, *)
    @Test func testPlaylistManager () async throws {
        let playlistManager = PlaylistTests.getPlaylistManager ()
        #expect (playlistManager != nil)
    }
    
    @available(iOS 16, *)
    @Test func testSmartPlaylist () async throws {
        let playlistManager = PlaylistTests.getPlaylistManager ()
        #expect (playlistManager != nil)
        
        let allPlaylist = playlistManager?.allPlaylist
        #expect (allPlaylist != nil)
        
        do {
            let smartPlaylist = try SmartPlaylist (name: "Lata", description: "", basePlaylist: allPlaylist, filterExpression: "Lata")
            let smartPlayables = smartPlaylist.getPlayables ()
            #expect (smartPlayables != nil)
            #expect (smartPlayables!.count > 0)
            
            let playable = smartPlayables![0]
            playable.play (playContext: PlayContext ())
        }
        catch {
            #expect (Bool(false))
        }
    }
}
    
