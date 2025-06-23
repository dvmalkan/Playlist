//
//  DynamicPlaylist.swift
//  Playlist
//
//  Created by Deepak Malkan on 10/26/24.
//

import SwiftUI
import SetExpression

@available(macOS 10.15, *)
@available(iOS 13.0, *)
public class DynamicPlaylist: Playlist {
    public private(set) var basePlaylist: Playlist?
    public private(set) var filterExpression: String?
    
    public init (name: String, description: String, basePlaylist: Playlist? = nil, filterExpression: String? = nil, isReadOnly: Bool = false, canBeRenamed: Bool = true, canBeDeleted: Bool = true) throws {
        self.basePlaylist = basePlaylist
        self.filterExpression = filterExpression
        
        try super.init (name: name, description: description, isReadOnly: isReadOnly, canBeRenamed: canBeRenamed, canBeDeleted: canBeDeleted)
    }
    
    // TBD: Check for circular dependency
    public func setBasePlaylist (basePlaylist: Playlist?) {
        self.basePlaylist = basePlaylist
        self.playables = nil
    }
    
    public func setFilterExpression (filterExpression: String?) {
        self.filterExpression = filterExpression
        self.playables = nil
    }
    
    public override func getPlayables () -> [Playable]? {
        let basePlaylist = self.basePlaylist
        let baseTimeStamp = basePlaylist?.playablesTimeStamp
        if self.playables == nil || self.playablesTimeStamp == nil || (baseTimeStamp != nil && self.playablesTimeStamp! < baseTimeStamp!) {
            updateCurrentPlayables ()
            updatePlayablesTimeStamp ()
        }
        
        return self.playables
    }
    
    private func updateCurrentPlayables () {
        guard let basePlaylist = self.basePlaylist else { return }
        guard let basePlayables = basePlaylist.getPlayables () else { return }
        
        // Shallow copy basePlayables into playables.
        self.playables = basePlayables.map { return Playable (playable: $0) }
        guard let playables = self.playables else { return }
        
        guard let filterExpression = filterExpression else { return }
        let processor = SetExpressionProcessor (inputExpression: filterExpression)

        self.playables = playables.filter {
            let (result, matchDetails) = try! processor.evaluate (setElement: $0)
            $0.matchDetails = MatchDetails.Combine ($0.matchDetails, matchDetails, preferSecond: true)
            return result
        }
    }
    
    public func filter (playables: [Playable]?) -> [Playable]? {
        return nil
    }
    
    @available(iOS 13.0, *)
    @available(macOS 11.0, *)
    public static func getDynamicImage () -> Image {
        return Image (systemName: "music.quarternote.3")
    }
    
#if os(iOS)
    @available(iOS 13.0, *)
    @available(macOS 11.0, *)
    public static func getDynamicUIImage () -> UIImage? {
        return UIImage (systemName: "music.quarternote.3")
    }
#endif

    @available(iOS 13.0, *)
    @available(macOS 11.0, *)
    public override func getImage () -> Image? {
        return DynamicPlaylist.getDynamicImage ()
    }

#if os(iOS)
    @available(iOS 13.0, *)
    @available(macOS 11.0, *)
    public override func getUIImage () -> UIImage? {
        return DynamicPlaylist.getDynamicUIImage ()
    }
#endif
}

@available(macOS 10.15, *)
@available(iOS 13.0, *)
class PersistentDynamicPlaylist: DynamicPlaylist {
    private var playlistDb: PlaylistDb
    
    init (playlistDb: PlaylistDb, name: String, description: String, basePlaylist: Playlist? = nil, filterExpression: String? = nil, loading: Bool = false) throws {
        self.playlistDb = playlistDb
        
        try super.init (name: name, description: description, basePlaylist: basePlaylist, filterExpression: filterExpression)
        
        if !loading {
            let baseName = basePlaylist != nil ? basePlaylist!.name : nil
            try playlistDb.saveDynamicPlaylist (playlistName: name, basePlaylistName: baseName, filterExpression: filterExpression)
        }
    }
    
    override public func setName (newName: String, propagateChange: Bool = false) throws {
        let oldName = self.name
        try super.setName (newName: newName, propagateChange: propagateChange)
        
        try playlistDb.renamePlaylist(playlistName: oldName, newName: newName)
    }
    
    override public func setFilterExpression (filterExpression: String?) {
        super.setFilterExpression (filterExpression: filterExpression)
        
        try! playlistDb.updateDynamicPlaylistFilterExpression (playlistName: name, filterExpression: filterExpression)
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
