//
//  PlayableItem.swift
//  my-music-app
//
//  Created by Deepak Malkan on 9/16/24.
//

import SwiftUI

/// A base class that represents a music/audio item
public class PlayableItem {
    let name: String
    let itemType: String

    // URL is a readonly computed property, that sub-types are expected to implement
    var url: URL? {
       return nil
    }

    public init (name: String, itemType: String) {
        self.name = name
        self.itemType = itemType
    }
    
    public func filter (searchText: String) -> Bool {
        return name.localizedCaseInsensitiveContains (searchText)
    }
    
    // Depend on sub-type to overrride
    public func play (playerContext: PlayerContext? = nil) { }
    
    // Depend on sub-type to overrride
    public func playAt (atTime: Double, playerContext: PlayerContext? = nil) { }
    
    // Depend on sub-type to overrride
    public func isPlaying () -> Bool { return false }
    
    // Depend on sub-type to overrride
    public func pause () { }
    
    // Depend on sub-type to overrride
    public func stop (playerContext: PlayerContext? = nil) { }
    
    // Depend on sub-type to overrride
    public func getDuration (playerContext: PlayerContext? = nil) -> TimeInterval { return 0 }
    
    // Depend on sub-type to overrride
    public func getCurrentTime (playerContext: PlayerContext? = nil) -> TimeInterval { return 0 }
    
    @available(iOS 13.0, *)
    @available(macOS 11.0, *)
    public static func getDefaultImage () -> Image {
        return Image (systemName: "waveform")
    }
    
#if os(iOS)
    @available(iOS 13.0, *)
    @available(macOS 11.0, *)
    public static func getDefaultUIImage () -> UIImage? {
        return UIImage (systemName: "waveform")
    }
    
    @available(iOS 13.0, *)
    @available(macOS 11.0, *)
    public func getUIImage () -> UIImage? {
        return PlayableItem.getDefaultUIImage ()
    }
#endif
    
    @available(iOS 13.0, *)
    @available(macOS 11.0, *)
    public func getImage () -> Image {
        return PlayableItem.getDefaultImage ()
    }
    
    // Depend on sub-type to override
    public func getProperty (property: PlayableProperty) -> String? { return nil }
}
