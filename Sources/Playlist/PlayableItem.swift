//
//  PlayableItem.swift
//  my-music-app
//
//  Created by Deepak Malkan on 9/16/24.
//

import SwiftUI
import MyUtilLib

/// A base class that represents a music/audio item.
/// A PlayableItem (together with its sub-types) has or provides the property data that in turn is extracted from the audio item file (such as an mp3), or specifically stored in the app's database.
/// The itemType is a convenience property that represents the PlayableItem's sub-type. There might be a better way to handle this, but for now it is adequate.
@available(macOS 12.0, *)
@available(iOS 15.0, *)
public class PlayableItem {
    private let name: String
    public let itemType: String
    public let playlistDb: PlaylistDb?

    // The following settable properties are mapped to PlayableProperties. So direct access is not available.
    // Get access is through "getProperty (property: PlayableProperty).
    // Set access are through individual "set ()" functions.
    private var playCount: Int32?
    private var likeOrDislike: PlayableLikeOrDislike?
    
    // The last time the playable was played. Stored as a ISO 8601 string.
    private var lastPlayTime: String?

    // URL is a readonly computed property, that sub-types are expected to implement
    public var url: URL? {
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
    
    public func getName () -> String {
        return self.name
    }
    
    // Depend on sub-type to override
    // Return false = prepareToPlay failed, true = success
    public func prepareToPlay () -> Bool { return false }
    
    // Depend on sub-type to overrride
    public func play (userInitiated: Bool, audioSettings: AudioSettings? = nil) { }
    
    // Depend on sub-type to overrride
    public func playAt (atTime: Double, audioSettings: AudioSettings? = nil) { }
    
    // Depend on sub-type to overrride
    public func isPlaying () -> Bool { return false }
    
    // Depend on sub-type to overrride
    public func pause (userInitiated: Bool) { }
    
    // Depend on sub-type to overrride
    public func stop () { }
    
    // Depend on sub-type to overrride
    public func getDuration () -> TimeInterval { return 0 }
    
    // Depend on sub-type to overrride
    public func getCurrentTime () -> TimeInterval { return 0 }
    
    public static func getDefaultImage () -> Image {
        return Image (systemName: "waveform")
    }
    
#if os(iOS)
    public static func getDefaultUIImage () -> UIImage? {
        return UIImage (systemName: "waveform")
    }
    
    public func getUIImage () -> UIImage? {
        return PlayableItem.getDefaultUIImage ()
    }
#endif
    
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
                
                do {
                    self.playCount = try playlistDb.getPlayableCount (playableName: self.name)
                } catch {
                    AppLog.error ("Could not get playcount for \(self.name): \(error)")
                    self.playCount = 0
                }
                }
            return self.playCount != nil ? String (self.playCount!) : "0"
        case .Like:
            let likeOrDislike = getLikeOrDislike ()
            return likeOrDislike == .Like ? "true" : "false"
        case .Dislike:
            let likeOrDislike = getLikeOrDislike ()
            return likeOrDislike == .Dislike ? "true" : "false"
        default:
            return nil
        }
    }
    
    // playCount can only be incremented.
    public func incrementPlayCount () {
        do {
            if self.playCount == nil {
                if let playlistDb {
                    self.playCount = try playlistDb.getPlayableCount (playableName: self.name)
                }
            }
            
            if self.playCount == nil {
                self.playCount = 0
            }
            
            self.playCount! += 1
            
            try playlistDb?.updatePlayableCount (playableName: self.name, count: self.playCount!)
        } catch {
            AppLog.error ("Could not update PlayableItem playCount: \(error)")
        }
    }
    
    private func getLikeOrDislike () -> PlayableLikeOrDislike {
        if self.likeOrDislike == nil {
            if let playlistDb {
                do {
                    self.likeOrDislike = try playlistDb.getPlayableLikeOrDislike (playableName: self.name)
                } catch {
                    AppLog.error ("Could not get PlayableItem likeOrDislike: \(error)")
                }
            }
        }
        
        if self.likeOrDislike == nil {
            self.likeOrDislike = .None
        }
        
        return self.likeOrDislike!
    }
    
    private func toggleLikeOrDislike (toggleLike: Bool) {
        var likeOrDislike = getLikeOrDislike ()
        
        if toggleLike {
            if likeOrDislike == .None || likeOrDislike == .Dislike {
                likeOrDislike = .Like
            } else {
                likeOrDislike = .None
            }
        } else {
            if likeOrDislike == .None || likeOrDislike == .Like {
                likeOrDislike = .Dislike
            } else {
                likeOrDislike = .None
            }
        }
        
        self.likeOrDislike = likeOrDislike
        
        do {
            try playlistDb?.updatePlayableLikeOrDislike (playableName: self.name, likeOrDislike: likeOrDislike)
        } catch {
            AppLog.error ("Could not set PlayableItem likeOrDislike: \(error)")
        }
    }
    
    public func toggleLike () {
        toggleLikeOrDislike (toggleLike: true)
    }
    
    public func toggleDislike () {
        toggleLikeOrDislike (toggleLike: false)
    }
    
    public  func getLastPlayTime () -> String? {
        if self.lastPlayTime == nil {
            if let playlistDb {
                do {
                    self.lastPlayTime = try playlistDb.getPlayableLastPlayTime (playableName: self.name)
                } catch {
                    AppLog.error ("Could not get PlayableItem LastPlayTime: \(error)")
                }
            }
        }
        
        return self.lastPlayTime
    }
    
    // Input time format is ISO 8601 string format, such as "2024-10-03T12:34:56Z"
    public func set (lastPlayTime: String?) {
        self.lastPlayTime = lastPlayTime
    }
}
