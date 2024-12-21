//
//  StaticPlaylist.swift
//  Playlist
//
//  Created by Deepak Malkan on 10/26/24.
//
import Foundation
import SwiftUI

public class StaticPlaylist: Playlist {
    
    public init (name: String, isReadOnly: Bool = false, playables: [Playable]? = nil) {
        super.init (name: name, isReadOnly: isReadOnly)
        
        self.playables = playables
    }
    
    public func getPlayableFor (playableName: String) -> Playable? {
        if self.playables == nil { return nil }
        
        for playable in self.playables! {
            if playable.name == playableName {
                return playable
            }
        }
        
        return nil
    }
    
    public func hasPlayable (playable: Playable) -> Bool {
        return getPlayableFor (playableName: playable.name) != nil
    }

    public func addPlayable (playable: Playable) {
        if hasPlayable(playable: playable) { return }
        
        if self.playables == nil {
            self.playables = [Playable] ()
        }
        
        self.playables!.append (playable)
    }
    
    public func removePlayable (playable: Playable) {
        if self.playables == nil {
            return
        }
        
        for index in 0..<self.playables!.count {
            if playables![index].name == playable.name {
                playables!.remove (at: index)
                return
            }
        }
    }
    
    @available(iOS 15, *)
    @available(macOS 12, *)
    public func loadMetadata () {
        guard let playables = self.getPlayables () else { return }
        for playable in playables {
            playable.playableItem.loadMetadata ()
        }
    }
    
    @available(iOS 13.0, *)
    @available(macOS 11.0, *)
    public static func getImage () -> Image {
        return Image (systemName: "music.note.list")
    }
    
    @available(iOS 13.0, *)
    @available(macOS 11.0, *)
    public static func getUIImage () -> UIImage? {
        return UIImage (systemName: "music.note.list")
    }
    
    @available(iOS 13.0, *)
    @available(macOS 11.0, *)
    public override func getImage () -> Image? {
        return StaticPlaylist.getImage ()
    }

    @available(iOS 13.0, *)
    @available(macOS 11.0, *)
    public override func getUIImage () -> UIImage? {
        return StaticPlaylist.getUIImage ()
    }
}

class PersistentStaticPlaylist: StaticPlaylist {
    private var playlistDb: PlaylistDb
    
    init (playlistDb: PlaylistDb, name: String, playables: [Playable]? = nil, loading: Bool = false) {
        self.playlistDb = playlistDb
        super.init (name: name, isReadOnly: false, playables: playables)
        
        if !loading {
            try! playlistDb.saveStaticPlaylist (playlistName: name)
            
            if playables != nil {
                for playable in playables! {
                    try! playlistDb.addStaticPlaylistPlayable (playlistName: name, playableName: playable.name)
                }
            }
        }
    }
    
    override public func setName (newName: String) {
        let oldName = self.name
        super.setName (newName: newName)
        
        try! playlistDb.renamePlaylist (playlistName: oldName, newName: newName)
    }
    
    override public func addPlayable (playable: Playable) {
        super.addPlayable(playable: playable)
        
        try! playlistDb.addStaticPlaylistPlayable (playlistName: name, playableName: playable.name)
    }
    
    func addPlayableOnLoad (playable: Playable) {
        super.addPlayable (playable: playable)
    }

    override public func removePlayable (playable: Playable) {
        super.removePlayable(playable: playable)
        
        try! playlistDb.removeStaticPlaylistPlayable (playlistName: name, playableName: playable.name)
    }
}
