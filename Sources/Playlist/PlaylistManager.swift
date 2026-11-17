//
//  PlaylistManager.swift
//  my-music-app
//
//  Created by Deepak Malkan on 10/3/24.
//

import Foundation
import SetExpression

// A PlaylistManager manages & provides the list of Playlists that a PlaylistView lists.
// It is also an ObservableObject. This notion is useful at the GUI level, to have the ability to silently react when some parameter
// of PlayableManager changes, without having to specifically catch a notification.
@available(macOS 13.0, *)
@available(iOS 16.0, *)
public class PlaylistManager: ObservableObject {
    public private(set) var allPlaylist: Playlist
    
    //  Playlist that holds all local (imported) music items. This Playlist is extracted from allPlaylist
    public private(set) var localFolderPlaylist: FolderPlaylist?
    
    private let settings: PlaylistSettings
    private var playlistDb: PlaylistDb?

    // playlistDict stores all of the Playlists, including 'allPlaylist'.
    // Normally, the key is the playlist's name, for a local Playlist (i.e. a playlist created by the user in the App).
    // Note: We could have used a playlist's ID as key instead of its name, but that does not work for non-persisted playlists.
    // Note: By using the name as the key, two playlists cannont have the same name.
    // For a foreign Playlist, the key is a compound string in two parts:
    //  (a) A prefix that identifies the foreign Playlist, such as APPLE_MUSIC_PLAYLIST_KEY_PREFIX for AppleMusicPlaylist.
    //  (b) The playlist's foreign ID (passed in a key string). For an AppleMusic Playlist, the foreign ID is its mediaID.
    // Note: Given that a foreign playlist is stored by its ID, we allow two foreign playlists to have the same name.
    // Note: This is indeed allowed by Apple Music for its playlists.
    private var playlistDict: [String: Playlist]?
    
    public private(set) var selectedId: UUID?
    public private(set) var filterTextField: String = ""

    public init (allPlaylist: Playlist, settings: PlaylistSettings, playlistDb: PlaylistDb? = nil) {
        self.allPlaylist = allPlaylist
        self.localFolderPlaylist = nil
        self.settings = settings
        self.playlistDb = playlistDb
        
        // Load the playlists from the database
        try! playlistDict = self.playlistDb?.loadPlaylists (allPlaylist: allPlaylist, loadAppleMusicPlaylists: settings.loadAppleMusicPlaylists)
        
        // Add the allPlaylist to the playlistDict
        try! addPlaylist (playlist: allPlaylist)
        
        self.localFolderPlaylist = extractLocalFolderPlaylist (allPlaylist: allPlaylist)
    }
    
    private func extractLocalFolderPlaylist (allPlaylist: Playlist) -> FolderPlaylist? {
        let compoundPlaylist = allPlaylist as? CompoundPlaylist
        guard let compoundPlaylist else { return nil }
        for childPlaylist in compoundPlaylist.childPlaylists {
            if let folderPlaylist = childPlaylist as? FolderPlaylist, folderPlaylist.name == LOCAL_PLAYLIST_NAME  {
                return folderPlaylist
            }
        }
        return nil
    }
    
    // Return true if the selectedId was changed, false otherwise.
    @discardableResult
    public func set (selectedId: UUID, propagateChange: Bool = false) -> Bool {
        if self.selectedId == selectedId { return false }
        
        self.selectedId = selectedId
        
        if propagateChange {
            NotificationCenter.default.post (name: .playlistSelectedChange, object: nil)
        }
        
        return true
    }
    
    public func set (filterTextField: String, propagateChange: Bool = false) {
        if self.filterTextField == filterTextField { return }
        
        self.filterTextField = filterTextField
        
        if propagateChange {
            NotificationCenter.default.post (name: .playlistFilterTextChange, object: nil)
        }
    }

    
    private func loadMetadataEnd () {
        objectWillChange.send ()
    }
    
    private func getDictKey (playlist: Playlist) -> String {
        let dbKey = playlist.getDbKey ()
        return dbKey
    }
    
    private func addPlaylist (playlist: Playlist, propagateChange: Bool = false) throws {
        if playlistDict == nil {
            playlistDict = [String: Playlist] ()
        }
        
        let dictKey = getDictKey (playlist: playlist)
        playlistDict![dictKey] = playlist
        
        if propagateChange {
            objectWillChange.send ()
            NotificationCenter.default.post (name: .playlistAdd, object: nil)
        }
    }
    
    private func checkIfPlaylistExists (dictKey: String) -> Bool {
        guard let playlistDict else { return false }
        return playlistDict[caseInsensitive: dictKey] != nil
    }
    
    private func isBasePlaylist (_ playlist: Playlist) -> Bool {
        guard let playlistDict else { return false }
        
        for (_, playlist) in playlistDict {
            if let smartPlaylist = playlist as? SmartPlaylist {
                if smartPlaylist.basePlaylist == playlist {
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
        return try deletePlaylist (playlist: playlist, forceDelete: false, propagateChange: propagateChange)
    }
    
    public func deletePlaylist (playlist: Playlist, forceDelete: Bool, propagateChange: Bool = false) throws {
        if playlistDict == nil { // Do not use guard here, otherwise playlistDict will be copied, it being a value type.
            throw ErrorPlaylist.DeleteError ("Playlist \(playlist.name) does not exist")
        }
        
        if !forceDelete && !canBeDeleted (playlist: playlist) {
            throw ErrorPlaylist.DeleteError ("Cannot delete playlist \(playlist.name)")
        }
        
        let dictKey = getDictKey (playlist: playlist)
        playlistDict!.removeValue (forKey: dictKey)
        
        let dbKey = playlist.getDbKey ()
        try playlistDb?.deletePlaylist (dbKey: dbKey)
        
        if propagateChange {
            self.objectWillChange.send ()
            NotificationCenter.default.post (name: .playlistDelete, object: nil)
        }
    }
    
    // Clear all Apple Music Playlists that the user has deleted in the Apple Music App
    public func clearDeletedAppleMusicPlaylists () throws {
        guard let playlistDict else { return }
        
        var toDeletePlaylists = [AppleMusicPlaylist]()
        for (_, playlist) in playlistDict {
            if let appleMusicPlaylist = playlist as? AppleMusicPlaylist {
                if appleMusicPlaylist.name == "" {
                    toDeletePlaylists.append (appleMusicPlaylist)
                }
            }
        }

        for toDeletePlaylist in toDeletePlaylists {
            try deletePlaylist (playlist: toDeletePlaylist, forceDelete: true)
        }
    }
    

    // Low-level function to rename a playlist.
    private func renamePlaylistRaw (playlist: Playlist, oldName: String, newName: String, propagateChange: Bool = false) throws {
        if playlistDict == nil { return }
        
        let oldDictKey = getDictKey (playlist: playlist)
        playlistDict!.removeValue (forKey: oldDictKey)
        
        try playlist.setName (newName: newName, propagateChange: propagateChange)
        
        let newDictKey = getDictKey (playlist: playlist)
        playlistDict![newDictKey] = playlist
    }
    
    private func renameAutoGeneratedPlaylists (newBaseName: String, propagateChange: Bool = false) throws {
        do {
            guard let playlistDict else { return }
            
            // Make a copy of the playlistDict, since we may be modifying the Dict.
            let playlistArray = playlistDict.values
            for playlist in playlistArray {
                if let autoGeneratedPlaylist = playlist as? AutoGeneratedPlaylist {
                    let name = autoGeneratedPlaylist.name
                    let autoGeneratedBaseName = autoGeneratedPlaylist.basePlaylist?.name
                    if autoGeneratedBaseName == newBaseName {
                        // Rename the AutoGenerated playlist
                        try renamePlaylistRaw (playlist: autoGeneratedPlaylist, oldName: name, newName: "\(newBaseName) - \(autoGeneratedPlaylist.filterExpression!)", propagateChange: propagateChange)
                    }
                }
            }
        }
        catch let error {
            throw ErrorPlaylist.RenameError ("Error in renaming AutoGenerated playlists: \(error)")
        }
    }

    public func renamePlaylist (playlist: Playlist, newName: String, propagateChange: Bool = false) throws {
        if playlistDict == nil {            // Do not use guard here, otherwise playlistDict will be copied, it being a value type.
            throw ErrorPlaylist.RenameError ("Playlist \(playlist.name) does not exist")
        }
        // An AutoGenerated playlist cannot be renamed, by the user.
        // This is because it is derived from a base playlist and the autogenerated playlist name is derived from the base playlist name.
        if playlist is AutoGeneratedPlaylist {
            throw ErrorPlaylist.RenameError ("Cannot rename an AutoGenerated playlist")
        }
        if playlist is AppleMusicPlaylist {
            throw ErrorPlaylist.RenameError ("Cannot rename an Apple Music playlist")
        }

        if checkIfPlaylistExists (dictKey: newName) {
            throw ErrorPlaylist.RenameError ("Playlist \(newName) already exists")
        }

        let oldName = playlist.name
        
        try renamePlaylistRaw (playlist: playlist, oldName: oldName, newName: newName, propagateChange: propagateChange)
        
        // Rename the AutoGenerated playlists derived from this playlist
        try renameAutoGeneratedPlaylists (newBaseName: newName, propagateChange: propagateChange)

        if propagateChange {
            self.objectWillChange.send ()
            NotificationCenter.default.post (name: .playlistRename, object: nil)
        }
    }
    
    @discardableResult
    public func createStaticPlaylist (name: String, propagateChange: Bool) throws -> StaticPlaylist {
        if checkIfPlaylistExists (dictKey: name) {
            throw ErrorPlaylist.CreateError ("Playlist \(name) already exists")
        }

        let playlist = playlistDb != nil ?
            try PersistentStaticPlaylist (playlistDb: playlistDb!, name: name, description: STATIC_PLAYLIST_DESCRIPTION) :
            try StaticPlaylist (name: name, description: STATIC_PLAYLIST_DESCRIPTION)
        
        try addPlaylist (playlist: playlist, propagateChange: propagateChange)
        
        return playlist
    }

    @discardableResult
    public func createSmartPlaylist (name: String, basePlaylist: Playlist, filterExpression: String, propagateChange: Bool) throws -> SmartPlaylist {
        if checkIfPlaylistExists (dictKey: name) {
            throw ErrorPlaylist.CreateError ("Playlist \(name) already exists")
        }

        let playlist = playlistDb != nil ?
            try PersistentSmartPlaylist (playlistDb: playlistDb!, name: name, description: SMART_PLAYLIST_DESCRIPTION, basePlaylist: basePlaylist, filterExpression: filterExpression) :
            try SmartPlaylist (name: name, description: SMART_PLAYLIST_DESCRIPTION, basePlaylist: basePlaylist, filterExpression: filterExpression)
        
        try addPlaylist (playlist: playlist, propagateChange: propagateChange)
        
        return playlist
    }

    @discardableResult
    public func createAutoGeneratedPlaylist (name: String, basePlaylist: Playlist, filterExpression: String, propagateChange: Bool) throws -> SmartPlaylist {
        if checkIfPlaylistExists (dictKey: name) {
            throw ErrorPlaylist.CreateError ("Playlist \(name) already exists")
        }

        let playlist = playlistDb != nil ?
            try PersistentAutoGeneratedPlaylist (playlistDb: playlistDb!, name: name, description: AUTO_GENERATED_PLAYLIST_DESCRIPTION, basePlaylist: basePlaylist, filterExpression: filterExpression) :
            try AutoGeneratedPlaylist (name: name, description: AUTO_GENERATED_PLAYLIST_DESCRIPTION, basePlaylist: basePlaylist, filterExpression: filterExpression)
        
        try addPlaylist (playlist: playlist, propagateChange: propagateChange)
        
        return playlist
    }
    
    @discardableResult
    public func createAppleMusicPlaylist (key: String, name: String) throws -> AppleMusicPlaylist {
        let dictKey = getAppleMusicPlaylistKeyWithPrefix (keyWithoutPrefix: key)
        if checkIfPlaylistExists (dictKey: dictKey) {
            throw ErrorPlaylist.CreateError ("Playlist \(name) already exists")
        }

        let playlist = playlistDb != nil ?
            try PersistentAppleMusicPlaylist (playlistDb: playlistDb!, key: key, name: name, description: APPLE_MUSIC_PLAYLIST_DESCRIPTION) :
            try AppleMusicPlaylist (key: key, name: name, description: APPLE_MUSIC_PLAYLIST_DESCRIPTION)
        try addPlaylist (playlist: playlist, propagateChange: false)

        return playlist
    }
    
    public func playlistCount () -> Int {
        return playlistDict?.count ?? 0
    }
    
    private func compareTimes (time0: String?, time1: String?) -> ComparisonResult {
        if let time0 = time0, let time1 = time1 {
            return time1.compare (time0)
        } else if time0 != nil {
            return .orderedAscending
        } else if time1 != nil {
            return .orderedDescending
        } else {
            return .orderedSame
        }
    }
        
    private func comparePlaylists (playlist0: Playlist, playlist1: Playlist, prioritizeAll: Bool = true) -> ComparisonResult {
        if prioritizeAll {
            // Check if playlist0 or palylist1 is the allPlaylist. This is always the first playlist in the list.
            if playlist0.name == ALL_PLAYLIST_NAME {
                return .orderedAscending
            } else if playlist1.name == ALL_PLAYLIST_NAME {
                return .orderedDescending
            }
        }
        
        let time0 = playlist0.lastPlayTime ?? playlist0.createTime
        let time1 = playlist1.lastPlayTime ?? playlist1.createTime
        let timeCompare = compareTimes (time0: time0, time1: time1)
        if timeCompare != .orderedSame {
            return timeCompare
        }
        
        // Compare by name, case insensitive
        return playlist0.name.localizedCaseInsensitiveCompare (playlist1.name)
    }

    // TBD: Should cache the sortedplaylist, to improve speed
    public func getPlaylists (filterExpression: String) -> [Playlist] {
        var playlists = [Playlist] ()
        
        if playlistDict == nil { return playlists }       // Do not use guard here, otherwise playlistDict will be copied, it being a value type.
        for playlist in playlistDict!.values {
            playlist.selectionId = nil
            playlists.append (playlist)
        }
        
        // Filter the playlists
        let processor = SetExpressionProcessor (inputExpression: filterExpression)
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
        if playlistDict == nil { return nil }       // Do not use guard here, otherwise playlistDict will be copied, it being a value type.
        for playlist in playlistDict!.values {
            if playlist.id == id {
                return playlist
            }
        }
        return nil
    }
    
    public func getPlaylist (selectionId: Int) -> Playlist? {
        if playlistDict == nil { return nil }       // Do not use guard here, otherwise playlistDict will be copied, it being a value type.
        for playlist in playlistDict!.values {
            if playlist.selectionId != nil {
                if playlist.selectionId == selectionId {
                    return playlist
                }
            }
        }
        return nil
    }
    
    public func getLastPlayedPlaylist () -> Playlist? {
        if playlistDict == nil { return nil }       // Do not use guard here, otherwise playlistDict will be copied, it being a value type.
        var lastPlayedPlaylist: Playlist? = nil
        for playlist in playlistDict!.values {
            if lastPlayedPlaylist == nil {
                lastPlayedPlaylist = playlist
            } else {
                let compareResult = comparePlaylists (playlist0: playlist, playlist1: lastPlayedPlaylist!, prioritizeAll: false)
                if compareResult == ComparisonResult.orderedAscending {
                    lastPlayedPlaylist = playlist
                }
            }
        }
        return lastPlayedPlaylist
    }
    
    // A native playlist is one created by the user in the App, i.e. native to the App.
    // It is not sourced from a foreign playlist (such as an Apple Music Playlist).
    public func getNativePlaylist (playlistName: String) -> Playlist? {
        if playlistDict == nil { return nil }       // Do not use guard here, otherwise playlistDict will be copied, it being a value type.
        return playlistDict![caseInsensitive: playlistName]
    }
    
    public func getAppleMusicPlaylist (key: String) -> AppleMusicPlaylist? {
        if playlistDict == nil { return nil }       // Do not use guard here, otherwise playlistDict will be copied, it being a value type.
        let dictKey = getAppleMusicPlaylistKeyWithPrefix (keyWithoutPrefix: key)
        return playlistDict![caseInsensitive: dictKey] as? AppleMusicPlaylist
    }
    
    // React to one or more property value change. This is required for property values maintained by the App - such as Like/Dislike, PlayCount.
    // The reaction applies to SmartPlaylists whose list of Playables depend on such a property. The reaction implies that the Playlist
    // needs to reupdate its Playables list
    public func reactToPropertyValueChange (playableProperties: [PlayableProperty]) {
        guard let playlistDict else { return }
        for (_, playlist) in playlistDict {
            if let smartPlaylist = playlist as? SmartPlaylist {
                smartPlaylist.reactToPropertyValueChange (playableProperties: playableProperties)
            }
        }
        
    }
}

public extension Notification.Name {
    static let playlistAdd = Notification.Name ("playlistAdd")
    static let playlistDelete = Notification.Name ("playlistDelete")
    static let playlistRename = Notification.Name ("playlistRename")
    static let playlistSelectedChange = Notification.Name ("playlistSelectedChange")
    static let playlistFilterTextChange = Notification.Name ("playlistFilterTextChange")
}
