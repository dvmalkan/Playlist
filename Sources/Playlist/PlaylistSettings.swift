//
//  PlaylistSettings.swift
//  Playlist
//
//  Created by Deepak Malkan on 11/14/24.
//

import Foundation

@available(macOS 10.15, *)
@available(iOS 13.0, *)

// Singleton class to manage Application Settings
@available(macOS 10.15, *)
@available(iOS 13.0, *)
public class PlaylistSettings {
    // Mark it as an unsafe shared instance, to avoid compilation error & provides the simplest solution.
    // It works since we restrict "set" access to a single R/W SettingsView, with rest of the views having only R/O access.
    // As a result, concurrent R/O access should be safe. The concurrency is not necessarily through different threads, but through
    // multiple GUI scenes - one from the primary device (such as a phone), and the other from the Car (CarPlay).
    nonisolated(unsafe) private static var sharedInstance: PlaylistSettings?
    
    private var playlistDb: PlaylistDb?
    
    public private(set) var groupByModel: GroupByModel
    
    public private(set) var hasAppleMusicSubscription: Bool = false // If true, the app has an Apple Music subscription.
    public private(set) var loadAppleMusic: Bool = true
    
    public private(set) var playPreviousThreshold: TimeInterval = 3.0 // in seconds, to play the previous song in the playlist. Beyond this time limit, it will restart the current song.
    
    public private(set) var sortStringMatchWeight: Double = 10  // Weight for string match in sorting
    public private(set) var sortPlayCountWeight: Double = 10    // Weight for "Play Count" property in sorting
    public private(set) var sortLikeDislikeWeight: Double = 25  // Weight for "Like"/"Dislike" property in sorting
    public private(set) var sortShuffleLowerLimit: Double = 0.0 // Lower limit for "Shuffle" property in sorting
    public private(set) var sortShuffleUpperLimit: Double = 1.2 // Upper limit for "Shuffle" property in sorting
    public private(set) var sortShuffleFactor: Double = 1.0     // Factor that defines how much "Shuffle" property is considered in sorting. This value affects the lower limit only for now.
    public private(set) var prioritizeLikeDislike: Bool = false // If true, "Like"/"Dislike" property is prioritized property in sorting. The "Like" songs will tend to move up in the list, and "Dislike" songs will tend to move down in the list.

    // The following two variables control the songs & up-next list size in car play
    public private(set) var maxCPSongsListSize = 500
    public private(set) var maxCPUpNextListSize = 50

    private init (playlistDb: PlaylistDb? = nil) {
        self.playlistDb = playlistDb
        
        self.groupByModel = GroupByModel.load ()
    }
    
    public func set (sortShuffleFactor: Double) {
        guard sortShuffleFactor >= 0.0 && sortShuffleFactor <= 1.0 else {
            debugPrint ("Invalid sortShuffleFactor: \(sortShuffleFactor). It should be between 0.0 and 1.0")
            return
        }
        
        self.sortShuffleFactor = sortShuffleFactor
        self.sortShuffleLowerLimit = 1.0 - sortShuffleFactor
    }
    
    public func set (hasAppleMusicSubscription: Bool) {
        self.hasAppleMusicSubscription = hasAppleMusicSubscription
    }
    
    public func set (loadAppleMusic: Bool) {
        self.loadAppleMusic = loadAppleMusic
    }
    
    public func set (prioritizeLikeDislike: Bool) {
        self.prioritizeLikeDislike = prioritizeLikeDislike
    }
    
    public static func sharedInit () -> PlaylistSettings {
        if sharedInstance == nil {
            sharedInstance = PlaylistSettings ()
        }
        
        return sharedInstance!
    }
    
    public static func shared () -> PlaylistSettings {
        return sharedInstance!
    }
}
