//
//  PlayableItem.swift
//  my-music-app
//
//  Created by Deepak Malkan on 9/16/24.
//

import SwiftUI

/// A base class that represents a music/audio item
/// A PlayableItem (together with its sub-types) has property data that is extracted from the audio item file (such as an mp3), or specifically stored in the app's database.
///  The itemType is a convenience property that represents the PlayableItem's sub-type. There might be a better way to handle this, but for now it is adequate.
@available(iOS 13.0, *)
public class PlayableItem {
    let name: String
    let itemType: String
    let playlistDb: PlaylistDb?

    // The following settable properties are mapped to PlayableProperties. So direct access is not available.
    // Get access is through "getProperty (property: PlayableProperty).
    // Set access are through individual "set ()" functions.
    private var playCount: Int32?
    // We store like & dislike separately.
    // Not liking a playable doesn't mean disliking it & vice-versa.
    // But liking a playable means one cannot dislike it & vice-versa.
    // Essentially the combination of like & dislike is a 3-state flag. The following combinations are valid:
    // (1) like = false, dislike = false, (2) like = true, dislike = false, (3) like = false, dislike = true.
    // The following combination is invalid - (4) like = true and dislike = true
    private var like: Bool?
    private var dislike: Bool?

    // URL is a readonly computed property, that sub-types are expected to implement
    var url: URL? {
       return nil
    }

    public init (name: String, itemType: String, playlistDb: PlaylistDb?) {
        self.name = name
        self.itemType = itemType
        self.playlistDb = playlistDb
    }
    
    public func filter (searchText: String) -> Bool {
        return name.localizedCaseInsensitiveContains (searchText)
    }
    
    // Depend on sub-type to overrride
    public func play () { }
    
    // Depend on sub-type to overrride
    public func playAt (atTime: Double) { }
    
    // Depend on sub-type to overrride
    public func isPlaying () -> Bool { return false }
    
    // Depend on sub-type to overrride
    public func pause () { }
    
    // Depend on sub-type to overrride
    public func stop () { }
    
    // Depend on sub-type to overrride
    public func getDuration () -> TimeInterval { return 0 }
    
    // Depend on sub-type to overrride
    public func getCurrentTime () -> TimeInterval { return 0 }
    
    @available(macOS 11.0, *)
    public static func getDefaultImage () -> Image {
        return Image (systemName: "waveform")
    }
    
#if os(iOS)
    @available(macOS 11.0, *)
    public static func getDefaultUIImage () -> UIImage? {
        return UIImage (systemName: "waveform")
    }
    
    @available(macOS 11.0, *)
    public func getUIImage () -> UIImage? {
        return PlayableItem.getDefaultUIImage ()
    }
#endif
    
    @available(macOS 11.0, *)
    public func getImage () -> Image {
        return PlayableItem.getDefaultImage ()
    }
    
    // Depend on the sub-type to override to all but the settable properties managed by the App.
    // Depend on the sub-type to call its super.getProperty to access the settable properties managed by the App.
    public func getProperty (property: PlayableProperty) -> String? {
        switch property {
        case .PlayCount:
            if self.playCount == nil {
                guard let playlistDb else { return "0" }
                
                self.playCount = try! playlistDb.getPlayableCount (playableName: self.name)
                }
            return self.playCount != nil ? String (self.playCount!) : "0"
        case .Like:
            return "false"
        case .Dislike:
            return "false"
        default:
            return nil
        }
    }
    
    // playCount can only be incremented.
    public func incrementPlayCount () {
        if self.playCount == nil {
            if let playlistDb {
                self.playCount = try! playlistDb.getPlayableCount (playableName: self.name)
            } else {
                self.playCount = 0
            }
        }
        
        self.playCount! += 1
        
        try! playlistDb?.setPlayableCount (playableName: self.name, count: self.playCount!)
    }
    
    public func toggleLike () {
        if var like {
            like = !like
            self.like = like
            
            // Cannot both like and dislike
            if var dislike {
                if dislike && like {
                    toggleDislike ()
                }
            }
            
            // TBD: Save like in DB
        }
    }
    
    public func toggleDislike () {
        if var dislike {
            dislike = !dislike
            self.dislike = dislike
            
            // Cannot both like and dislike
            if var like {
                if dislike && like {
                    toggleLike ()
                }
            }
            
            // TBD: Save like in DB
        }
    }
}
