//
//  PlaylistData.swift
//  my-music-app
//
//  Created by Deepak Malkan on 10/3/24.
//

import Foundation
import SetExpression

public let ALL_USER_PLAYLIST_NAME = "All"
public let ALL_USER_PLAYLIST_DESCRIPTION = "All Songs in User Library"
public let ALL_EMBEDDED_PLAYLIST_NAME = "All"
public let ALL_EMBEDDED_PLAYLIST_DESCRIPTION = "All Songs Embedded in App"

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
        
        // Load the playlists from the database
        try! playlistDict = self.playlistDb?.loadPlaylists (allPlaylist: allPlaylist)
        
        // Add the allPlaylist to the playlistDict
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
    
    public func set (selectedId: UUID, propagateChange: Bool = false) {
        if self.selectedId == selectedId { return }
        
        self.selectedId = selectedId
        
        if propagateChange {
            NotificationCenter.default.post (name: .playlistSelectedChange, object: self)
        }
    }
    
    private func loadMetadataEnd () {
        objectWillChange.send ()
    }
    
    private func addPlaylist (playlist: Playlist, propagateChange: Bool = false) throws {
        if playlistDict == nil {
            playlistDict = [String: Playlist] ()
        }
        
        playlistDict![playlist.name] = playlist
        
        if propagateChange {
            objectWillChange.send ()
            NotificationCenter.default.post (name: .playlistAdd, object: nil)
        }
    }
    
    public func checkIfPlaylistExists (playlistName: String) -> Bool {
        guard let playlistDict else { return false }
        return playlistDict[caseInsensitive: playlistName] != nil
    }
    
    private func isBasePlaylist (_ playlist: Playlist) -> Bool {
        guard let playlistDict else { return false }
        
        for (_, currPlaylist) in playlistDict {
            if let dynamicPlaylist = currPlaylist as? DynamicPlaylist {
                if dynamicPlaylist.basePlaylist == playlist {
                    return true
                }
            }
        }
        return false
    }
    
    public func canBeDeleted (playlist: Playlist) -> Bool {
        if !playlist.canBeDeleted { return false }
        
        // If playlist is a base playlist, it cannot be deleted.
        return !isBasePlaylist (playlist)
    }
    
    public func deletePlaylist (playlist: Playlist, propagateChange: Bool = false) throws {
        if playlistDict == nil { return }       // Do not use guard here, otherwise playlistDict will be copied, it being a value type.
        
        playlistDict!.removeValue (forKey: playlist.name)
        try playlistDb?.deletePlaylist (playlistName: playlist.name)
        
        if propagateChange {
            self.objectWillChange.send ()
            NotificationCenter.default.post (name: .playlistDelete, object: nil)
        }
    }
    
    // Low-level function to rename a playlist.
    private func renamePlaylistRaw (playlist: Playlist, oldName: String, newName: String, propagateChange: Bool = false) throws {
        if playlistDict == nil { return }
        
        playlistDict!.removeValue (forKey: oldName)
        try playlist.setName (newName: newName, propagateChange: propagateChange)
        playlistDict![newName] = playlist
    }
    
    private func renameHistoryPlaylists (newBaseName: String, propagateChange: Bool = false) throws {
        do {
            guard let playlistDict else { return }
            
            // Make a copy of the playlistDict, since we may be modifying the Dict.
            let playlistArray = playlistDict.values
            for playlist in playlistArray {
                if let historyPlaylist = playlist as? HistoryPlaylist {
                    let name = historyPlaylist.name
                    let historyBaseName = historyPlaylist.basePlaylist?.name
                    if historyBaseName == newBaseName {
                        // Rename the history playlist
                        try renamePlaylistRaw (playlist: historyPlaylist, oldName: name, newName: "\(newBaseName) - \(historyPlaylist.filterExpression!)", propagateChange: propagateChange)
                    }
                }
            }
        }
        catch let error {
            throw ErrorPlaylistRename.CannotRenameHistoryPlaylist ("Error in renaming history playlists: \(error)")
        }
    }

    public func renamePlaylist (playlist: Playlist, newName: String, propagateChange: Bool = false) throws {
        if playlistDict == nil {            // Do not use guard here, otherwise playlistDict will be copied, it being a value type.
            throw ErrorPlaylistRename.DoesNotExist ("Playlist \(playlist.name) does not exist")
        }
        // A history playlist cannot be renamed, by the user.
            // This is because it is derived from a base playlist and the history playlist name is derived from the base playlist name.
        if let historyPlaylist = playlist as? HistoryPlaylist {
            throw ErrorPlaylistRename.CannotRenameHistoryPlaylist ("Cannot rename a history playlist")
        }

        if checkIfPlaylistExists (playlistName: newName) {
            throw ErrorPlaylistRename.AlreadyExists ("Playlist \(newName) already exists")
        }

        let oldName = playlist.name
        
        try renamePlaylistRaw (playlist: playlist, oldName: oldName, newName: newName, propagateChange: propagateChange)
        
        try renameHistoryPlaylists (newBaseName: newName, propagateChange: propagateChange)

        if propagateChange {
            self.objectWillChange.send ()
            NotificationCenter.default.post (name: .playlistRename, object: nil)
        }
    }
    
    @discardableResult
    public func createStaticPlaylist (name: String, description: String, propagateChange: Bool) throws -> StaticPlaylist {
        if checkIfPlaylistExists (playlistName: name) {
            throw ErrorPlaylistCreate.AlreadyExists ("Playlist \(name) already exists")
        }

        let playlist = playlistDb != nil ?
            try PersistentStaticPlaylist (playlistDb: playlistDb!, name: name, description: description) :
            try StaticPlaylist (name: name, description: description)
        
        try addPlaylist (playlist: playlist, propagateChange: propagateChange)
        
        return playlist
    }

    @discardableResult
    public func createDynamicPlaylist (name: String, description: String, basePlaylist: Playlist, filterExpression: String, propagateChange: Bool) throws -> DynamicPlaylist {
        if checkIfPlaylistExists (playlistName: name) {
            throw ErrorPlaylistCreate.AlreadyExists ("Playlist \(name) already exists")
        }

        let playlist = playlistDb != nil ?
            try PersistentDynamicPlaylist (playlistDb: playlistDb!, name: name, description: description, basePlaylist: basePlaylist, filterExpression: filterExpression) :
            try DynamicPlaylist (name: name, description: description, basePlaylist: basePlaylist, filterExpression: filterExpression)
        
        try addPlaylist (playlist: playlist, propagateChange: propagateChange)
        
        return playlist
    }

    @discardableResult
    public func createHistoryPlaylist (name: String, description: String, basePlaylist: Playlist, filterExpression: String, propagateChange: Bool) throws -> DynamicPlaylist {
        if checkIfPlaylistExists (playlistName: name) {
            throw ErrorPlaylistCreate.AlreadyExists ("Playlist \(name) already exists")
        }

        let playlist = playlistDb != nil ?
            try PersistentHistoryPlaylist (playlistDb: playlistDb!, name: name, description: description, basePlaylist: basePlaylist, filterExpression: filterExpression) :
            try HistoryPlaylist (name: name, description: description, basePlaylist: basePlaylist, filterExpression: filterExpression)
        
        try addPlaylist (playlist: playlist, propagateChange: propagateChange)
        
        return playlist
    }
    
    @discardableResult
    public func createAppleMusicPlaylist (name: String, description: String, foreignID: String) throws -> AppleMusicPlaylist {
        if checkIfPlaylistExists (playlistName: name) {
            throw ErrorPlaylistCreate.AlreadyExists ("Playlist \(name) already exists")
        }

        let playlist = try AppleMusicPlaylist (name: name, description: description, foreignID: foreignID)
        try addPlaylist (playlist: playlist, propagateChange: false)
        
        return playlist
    }
    
    public func playlistCount () -> Int {
        return playlistDict?.count ?? 0
    }
    
    private func compareLastPlayTime (playlist0: Playlist, playlist1: Playlist) -> ComparisonResult {
        if let lastPlayTime0 = playlist0.lastPlayTime, let lastPlayTime1 = playlist1.lastPlayTime {
            return lastPlayTime1.compare (lastPlayTime0)
        } else if playlist0.lastPlayTime != nil {
            return .orderedAscending
        } else if playlist1.lastPlayTime != nil {
            return .orderedDescending
        } else {
            return .orderedSame
        }
    }
        
    private func comparePlaylists (playlist0: Playlist, playlist1: Playlist) -> ComparisonResult {
        // Check if playlist0 or palylist1 is the allPlaylist. This is always the first playlist in the list.
        if playlist0.name == ALL_USER_PLAYLIST_NAME {
            return .orderedAscending
        } else if playlist1.name == ALL_USER_PLAYLIST_NAME {
            return .orderedDescending
        }
        
        // First compare by lastplaytime, if available
        let lastPlayTimeCompare = compareLastPlayTime (playlist0: playlist0, playlist1: playlist1)
        if lastPlayTimeCompare != .orderedSame {
            return lastPlayTimeCompare
        }
        
        // Compare by name, case insensitive
        return playlist0.name.localizedCaseInsensitiveCompare (playlist1.name)
    }

    // TBD: Should cache the sortedplaylist, to improve speed
    public func getPlaylists (filterText: String) -> [Playlist] {
        var playlists = [Playlist] ()
        
        guard let playlistDict else { return playlists }
        for playlist in playlistDict.values {
            playlist.selectionId = nil
            playlists.append (playlist)
        }
        
        // Filter the playlists
        let processor = SetExpressionProcessor (inputExpression: filterText)
        let filterPlaylists = playlists.filter {
            let (result, _) = try! processor.evaluate (setElement: $0)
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
        guard let playlistDict else { return nil }
        for playlist in playlistDict.values {
            if playlist.id == id {
                return playlist
            }
        }
        return nil
    }
    
    public func getPlaylist (selectionId: Int) -> Playlist? {
        guard let playlistDict else { return nil }
        for playlist in playlistDict.values {
            if playlist.selectionId != nil {
                if playlist.selectionId == selectionId {
                    return playlist
                }
            }
        }
        return nil
    }
    
    public func getPlaylist (playlistName: String) -> Playlist? {
        guard let playlistDict else { return nil }
        return playlistDict[caseInsensitive: playlistName]
    }
    
    // Implementation of PlayableProvider
    func getPlayableFor (playableName: String) -> Playable? {
        return self.allPlaylist.getPlayableFor (playableName: playableName)
    }
}


public extension Notification.Name {
    static let playlistAdd = Notification.Name ("playlistAdd")
    static let playlistDelete = Notification.Name ("playlistDelete")
    static let playlistRename = Notification.Name ("playlistRename")
    static let playlistSelectedChange = Notification.Name ("playlistSelectedChange")
}


