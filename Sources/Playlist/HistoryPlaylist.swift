//
//  HistoryPlaylist.swift
//  Playlist
//
//  Created by Deepak Malkan on 6/17/25.
//

import SwiftUI

@available(macOS 10.15, *)
@available(iOS 13.0, *)
/// A HistoryPlaylist is a dynamic playlist created on-the-fly by the program. It is saved in the Db . The user may delete a HistoryPlaylist, but cannot edit it. It is used to provide a history of playables that were played in the past, based on a base playlist and a filter expression.
public class HistoryPlaylist: DynamicPlaylist {
    
    // basePlaylist and filterExpression are optional only because when loading from a database, a HistoryPlaylist is first created without
    // these properties, and then they are set later.
    public init (name: String, description: String, basePlaylist: Playlist? = nil, filterExpression: String? = nil) throws {
        
        try super.init (name: name, description: description, basePlaylist: basePlaylist, filterExpression: filterExpression, isReadOnly: true, canBeRenamed: false, canBeDeleted: true)
    }
    
    @available(iOS 13.0, *)
    @available(macOS 11.0, *)
    public static func getHistoryImage () -> Image {
        return Image (systemName: "line.3.horizontal.decrease.circle")
        /*
#if os(iOS)
        let uimage = getHistoryUIImage ()
        return Image (uiImage: uimage!)
#endif
#if os(macOS)
        return Image (systemName: "line.3.horizontal.decrease.circle")
#endif
         */
    }
    
#if os(iOS)
    @available(iOS 13.0, *)
    @available(macOS 11.0, *)
    public static func getHistoryUIImage () -> UIImage? {
        return UIImage (systemName: "line.3.horizontal.decrease.circle")
        /*
        if let backgroundImage = UIImage (systemName: "line.3.horizontal.decrease.circle"), let overlayImage = UIImage (systemName: "h.circle") {
            let image = backgroundImage.overlayImage (image: overlayImage, overlayScale: 0.5)
            return image
        }
        else {
            return nil
        }
     */
    }
#endif

    @available(iOS 13.0, *)
    @available(macOS 11.0, *)
    public override func getDefaultImage () -> Image? {
        return HistoryPlaylist.getHistoryImage ()
    }
}

@available(macOS 10.15, *)
@available(iOS 13.0, *)
class PersistentHistoryPlaylist: HistoryPlaylist {
    private var playlistDb: PlaylistDb
    
    // Initializer when loading from a database.
    init (playlistDb: PlaylistDb, name: String, description: String) throws {
        self.playlistDb = playlistDb
        
        try super.init (name: name, description: description)
    }
    
    // Initializer when creating a new history playlist, which is then required to be saved to the database.
    init (playlistDb: PlaylistDb, name: String, description: String, basePlaylist: Playlist, filterExpression: String) throws {
        self.playlistDb = playlistDb
        
        try super.init (name: name, description: description, basePlaylist: basePlaylist, filterExpression: filterExpression)
        
        guard let basePlaylistId = basePlaylist.persistentID else {
            throw ErrorPlaylistCreate.InvalidBasePlaylist ("Base playlist must have a persistent ID.")
        }
        
        let persistentID = try playlistDb.saveHistoryPlaylist (dbKey: name, basePlaylistId: basePlaylistId, filterExpression: filterExpression)
        self.set (persistentID: persistentID)
        
        let createTime = try playlistDb.updatePlaylistCreateTime (playlistName: name)
        self.set (createTime: createTime)
    }
    
    override public func setName (newName: String, propagateChange: Bool = false) throws {
        let oldName = self.name
        try super.setName (newName: newName, propagateChange: propagateChange)
        
        try playlistDb.renameLocalPlaylist (key: oldName, newName: newName)
    }
    
    // Call super's setFilterExpression rather than this one, to avoid saving the filter expression back into the database.
    func setFilterExpressionOnLoad (filterExpression: String?) {
        super.setFilterExpression (filterExpression: filterExpression)
    }
        
    // Call super's setBasePlaylist rather than this one, to avoid saving the playlist back into the database.
    func setBasePlaylistOnLoad (basePlaylist: Playlist?) {
        super.setBasePlaylist( basePlaylist: basePlaylist)
    }
}
