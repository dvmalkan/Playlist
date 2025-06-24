//
//  HistoryPlaylist.swift
//  Playlist
//
//  Created by Deepak Malkan on 6/17/25.
//

import SwiftUI

@available(macOS 10.15, *)
@available(iOS 13.0, *)
/// A HistoryPlaylist is a dynamic playlist that is created on-the-fly by the program. It is saved on disk . The user may delete a HistoryPlaylist, but cannot edit it. It is used to provide a history of playables that were played in the past, based on a base playlist and a filter expression.
public class HistoryPlaylist: DynamicPlaylist {
    
    public init (name: String, description: String, basePlaylist: Playlist? = nil, filterExpression: String? = nil) throws {
        
        try super.init (name: name, description: description, basePlaylist: basePlaylist, filterExpression: filterExpression, isReadOnly: true, canBeRenamed: false, canBeDeleted: true)
    }
    
    @available(iOS 13.0, *)
    @available(macOS 11.0, *)
    public static func getHistoryImage () -> Image {
#if os(iOS)
        let uimage = getHistoryUIImage ()
        return Image (uiImage: uimage!)
#endif
#if os(macOS)
        return Image (systemName: "music.quarternote.3")
#endif
    }
    
#if os(iOS)
    @available(iOS 13.0, *)
    @available(macOS 11.0, *)
    public static func getHistoryUIImage () -> UIImage? {
        if let backgroundImage = UIImage (systemName: "music.quarternote.3"), let overlayImage = UIImage (systemName: "h.circle") {
            let image = backgroundImage.overlayImage (image: overlayImage, overlayScale: 0.5)
            return image
        }
        else {
            return nil
        }
    }
#endif

    @available(iOS 13.0, *)
    @available(macOS 11.0, *)
    public override func getImage () -> Image? {
        return HistoryPlaylist.getHistoryImage ()
    }
}

@available(macOS 10.15, *)
@available(iOS 13.0, *)
class PersistentHistoryPlaylist: HistoryPlaylist {
    private var playlistDb: PlaylistDb
    
    init (playlistDb: PlaylistDb, name: String, description: String, basePlaylist: Playlist? = nil, filterExpression: String? = nil, loading: Bool = false) throws {
        self.playlistDb = playlistDb
        
        try super.init (name: name, description: description, basePlaylist: basePlaylist, filterExpression: filterExpression)
        
        if !loading {
            let baseName = basePlaylist != nil ? basePlaylist!.name : nil
            try playlistDb.saveHistoryPlaylist (playlistName: name, basePlaylistName: baseName, filterExpression: filterExpression)
        }
    }
    
    override public func setName (newName: String, propagateChange: Bool = false) throws {
        let oldName = self.name
        try super.setName (newName: newName, propagateChange: propagateChange)
        
        try playlistDb.renamePlaylist(playlistName: oldName, newName: newName)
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
