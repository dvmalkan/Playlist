//
//  PlaylistData.swift
//  my-music-app
//
//  Created by Deepak Malkan on 10/3/24.
//

import Foundation
import SetExpression

let ALL_USER_PLAYLIST_NAME = "User Songs"
let ALL_USER_PLAYLIST_DESCRIPTION = "Songs uploaded by User"
let ALL_EMBEDDED_PLAYLIST_NAME = "Embedded Songs"
let ALL_EMBEDDED_PLAYLIST_DESCRIPTION = "Songs Embedded in App"

// A PlaylistManager manages & provides the list of Playlists that a PlaylistView lists.
@available(iOS 13.0, *)
@available(macOS 10.15, *)
public class PlaylistManager: ObservableObject, PlayableProvider {
    // Mark it as an unsafe shared instance, to avoid compilation error & provides the simplest solution.
    // It works since we restrict "set" access to a single R/W PlaylistView, with rest of the views having only R/O access.
    // As a result, concurrent R/O access should be safe. The concurrent access is through
    // multiple GUI scenes - one from the primary device (such as a phone), and the other from the Car (CarPlay).
    nonisolated(unsafe) private static var sharedInstance: PlaylistManager?
    
    public var allPlaylist: StaticPlaylist
    public var playlistDict: [String: Playlist]?
    @Published public var selectedId: UUID?
    @Published public var filterText: String = ""

    private var playlistDb: PlaylistDb?
    
    private init (allPlaylist: StaticPlaylist, playlistDb: PlaylistDb? = nil) {
        self.allPlaylist = allPlaylist
        self.playlistDb = playlistDb
        try! self.playlistDb?.openOrCreate ()
        try! playlistDict = self.playlistDb?.load (allPlaylist: allPlaylist)
        
        try! addPlaylist (playlist: allPlaylist)
    }
    
    @discardableResult
    public static func sharedInit (allPlaylist: StaticPlaylist, playlistDb: PlaylistDb? = nil) -> PlaylistManager {
        if nil == sharedInstance {
            sharedInstance = PlaylistManager (allPlaylist: allPlaylist, playlistDb: playlistDb)
        }
        
        return sharedInstance!
    }
    
    public static func shared () -> PlaylistManager {
        return sharedInstance!
    }
    
    private func loadMetadataEnd () {
        objectWillChange.send ()
    }
    
    public func addPlaylist (playlist: Playlist) throws {
        if playlistDict != nil && playlistDict![caseInsensitive: playlist.name] != nil {
            throw ErrorPlaylistCreate.AlreadyExists ("Playlist \(playlist.name) already exists")
        }
        
        if playlistDict == nil {
            playlistDict = [String: Playlist] ()
        }
        
        playlistDict![playlist.name] = playlist
        
        objectWillChange.send ()
    }
    
    public func removePlaylist (playlist: Playlist) {
        if playlistDict == nil { return }
        
        playlistDict!.removeValue (forKey: playlist.name)
        
        if playlistDb != nil {
            try! playlistDb?.deletePlaylist (playlistName: playlist.name)
        }
    }
    
    @discardableResult
    public func createStaticPlaylist (name: String, description: String) throws -> StaticPlaylist {
        let playlist = playlistDb != nil ? PersistentStaticPlaylist (playlistDb: playlistDb!, name: name, description: description) : StaticPlaylist (name: name, description: description)
        
        try addPlaylist (playlist: playlist)
        
        return playlist
    }

    @discardableResult
    public func createDynamicPlaylist (name: String, description: String, basePlaylist: Playlist, filterExpression: String) throws -> DynamicPlaylist {
        let playlist = playlistDb != nil ? PersistentDynamicPlaylist (playlistDb: playlistDb!, name: name, description: description, basePlaylist: basePlaylist, filterExpression: filterExpression) : DynamicPlaylist (name: name, description: description, basePlaylist: basePlaylist, filterExpression: filterExpression)
        
        try addPlaylist (playlist: playlist)
        
        return playlist
    }

    public func playlistCount () -> Int {
        return playlistDict != nil ? playlistDict!.count : 0
    }
    
    private func comparePlaylists (playlist0: Playlist, playlist1: Playlist) -> ComparisonResult {
        return playlist0.name.localizedCaseInsensitiveCompare (playlist1.name)
    }

    // TBD: Should cache the sortedplaylist, to improve speed
    public func getPlaylists (filterText: String) -> [Playlist] {
        var playlists = [Playlist] ()
        
        if playlistDict == nil {
            return playlists
        }
        
        for playlist in playlistDict!.values {
            playlist.selectionId = nil
            playlists.append (playlist)
        }
        
        // Filter the playlists
        let processor = SetExpressionProcessor (inputExpression: filterText)
        let filterPlaylists = playlists.filter {
            let (result, _) = try! processor.evaluate(setElement: $0)
            return result
        }
        
        // Sort the playlists
        let sortedPlaylists = filterPlaylists.sorted {
            comparePlaylists (playlist0: $0, playlist1: $1) == ComparisonResult.orderedAscending
        }

        // Setup selectionID
        var selectionId = 0
        for playlist in sortedPlaylists {
            playlist.selectionId = selectionId
            selectionId += 1
        }
        
        return sortedPlaylists
    }
    
    public func getPlaylist (id: UUID) -> Playlist? {
        if playlistDict == nil {
            return nil
        }
        
        for playlist in playlistDict!.values {
            if playlist.id == id {
                return playlist
            }
        }
        return nil
    }
    
    public func getPlaylist (selectionId: Int) -> Playlist? {
        if playlistDict == nil {
            return nil
        }
        
        for playlist in playlistDict!.values {
            if playlist.selectionId != nil {
                if playlist.selectionId == selectionId {
                    return playlist
                }
            }
        }
        return nil
    }
    
    // Implementation of PlayableProvider
    func getPlayableFor (playableName: String) -> Playable? {
        return self.allPlaylist.getPlayableFor (playableName: playableName)
    }
}


