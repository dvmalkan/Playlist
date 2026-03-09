//
//  PlaylistSettings.swift
//  Playlist
//
//  Created by Deepak Malkan on 11/14/24.
//

import Foundation
import MyUtilLib

let LOAD_APPLE_MUSIC_KEY = "loadAppleMusic"
let PRIORITIZE_LIKE_DISLIKE_KEY = "prioritizeLikeDislike"
let PRIORITIZE_PLAY_HISTORY_KEY = "prioritizePlayHistory"
let SORT_SHUFFLE_FACTOR_KEY = "sortShuffleFactor"
let CURRENT_GROUP_BY_KEY = "currentGroupBy"
let CURRENT_AUDIO_LOCATION_KEY = "currentAudioLocation"
let CURRENT_SPEAKER_TYPE_KEY = "currentSpeakerType"
let EQ_BASS_BOOST_SCALE_KEY = "eqBassBoostScale"
let EQ_VOCAL_BOOST_SCALE_KEY = "eqVocalBoostScale"
let EQ_TREBLE_BOOST_SCALE_KEY = "eqTrebleBoostScale"
let LOG_DIAGNOSTICS_KEY = "logDiagnostics"
let LOAD_DUPLICATE_PLAYABLES_KEY = "loadDuplicatePlayables"

let PERSISTENT_LOG_FILE_NAME = "appLog.txt"

// Singleton class to manage Application Settings
@available(macOS 10.15, *)
@available(iOS 15.0, *)
public class PlaylistSettings {
    // Mark it as an unsafe shared instance, to avoid compilation error & provides the simplest solution.
    // It works since we restrict "set" access to a single R/W SettingsView, with rest of the views having only R/O access.
    // As a result, concurrent R/O access should be safe. The concurrency is not necessarily through different threads, but through
    // multiple GUI scenes - one from the primary device (such as a phone), and the other from the Car (CarPlay).
    nonisolated(unsafe) private static var sharedInstance: PlaylistSettings?
    
    private var playlistDb: PlaylistDb?
    
    public private(set) var groupByModel: GroupByModel
    private var currentGroupByString: String
    
    public private(set) var audioLocationModel: AudioLocationModel
    private var currentAudioLocationString: String
    
    public private(set) var speakerTypeModel: SpeakerTypeModel
    private var currentSpeakerTypeString: String
    
    public private(set) var eqBoosts: EQBoosts
    
    public private(set) var hasAppleMusicSubscription: Bool = false // If true, the app has an Apple Music subscription.
    
    // If true, load Apple Music songs into the playlist database. If changed the App needs to be reloaded to reflect the change.
    public private(set) var loadAppleMusic: Bool
    
    // Current value of loadAppleMusic while loading songs. Set during initialization.
    // This is needed to message user if they change the settings to reload the App to reflect the change.
    public let currentLoadAppleMusic: Bool
    
    public private(set) var loadDuplicatePlayables = false
    // If true, the log debugging related diagnostics.
    public private(set) var logDiagnostics: Bool
    public private(set) var persistentLog: PersistentLog
    
    public private(set) var playPreviousThreshold: TimeInterval = 3.0 // in seconds, to play the previous song in the playlist. Beyond this time limit, it will restart the current song.
    
    public private(set) var sortStringMatchWeight: Double = 10  // Weight for string match in sorting
    public private(set) var sortPlayCountWeight: Double = 10    // Weight for "Play Count" property in sorting
    public private(set) var sortLikeDislikeWeight: Double = 25  // Weight for "Like"/"Dislike" property in sorting
    public private(set) var sortShuffleLowerLimit: Double = 0.0 // Lower limit for "Shuffle" property in sorting
    public private(set) var sortShuffleUpperLimit: Double = 1.0 // Upper limit for "Shuffle" property in sorting
    // Factor (0 -> 1) that defines how much "Shuffle" property is considered in sorting. This value affects the lower limit only for now.
    public private(set) var sortShuffleFactor: Double
    public private(set) var prioritizeLikeDislike: Bool         // If true, "Like"/"Dislike" property is prioritized in sorting. The "Like" songs will tend to move up in the list, and "Dislike" songs will tend to move down in the list.
    public private(set) var prioritizePlayHistory: Bool         // If true, then play history (such as playcount) is considered in sorting.

    // The following two variables control the songs & up-next list size in car play
    public private(set) var maxCPSongsListSize = 500
    public private(set) var maxCPUpNextListSize = 50

    private init (playlistDb: PlaylistDb? = nil) {
        self.playlistDb = playlistDb
        
        self.groupByModel = GroupByModel.load ()
        self.currentGroupByString = UserDefaults.standard.string (forKey: CURRENT_GROUP_BY_KEY) ?? self.groupByModel.currentGroupBy.rawValue
        do {
            try self.groupByModel.setCurrentFrom (rawValue: currentGroupByString, propagateChange: false)
        } catch {
            // Cannot call self.errorLog here.
            AppLog.error ("Error setting current GroupBy from UserDefaults: \(error). Using default.")
        }
        
        self.audioLocationModel = AudioLocationModel.load ()
        self.currentAudioLocationString = UserDefaults.standard.string (forKey: CURRENT_AUDIO_LOCATION_KEY) ?? self.audioLocationModel.currentAudioLocation.rawValue
        do {
            try self.audioLocationModel.setCurrentFrom (rawValue: currentAudioLocationString, propagateChange: false)
        } catch {
            // Cannot call self.errorLog here.
            AppLog.error ("Error setting current AudioLocation from UserDefaults: \(error). Using default.")
        }
        
        self.speakerTypeModel = SpeakerTypeModel.load ()
        self.currentSpeakerTypeString = UserDefaults.standard.string (forKey: CURRENT_SPEAKER_TYPE_KEY) ?? self.speakerTypeModel.currentSpeakerType.rawValue
        do {
            try self.speakerTypeModel.setCurrentFrom (rawValue: currentSpeakerTypeString, propagateChange: false)
        } catch {
            // Cannot call self.errorLog here.
            AppLog.error ("Error setting current SpeakerType from UserDefaults: \(error). Using default.")
        }
        
        self.eqBoosts = EQBoosts ()
        self.eqBoosts.bass = UserDefaults.standard.float (forKey: EQ_BASS_BOOST_SCALE_KEY) ?? 1.0
        self.eqBoosts.vocal = UserDefaults.standard.float (forKey: EQ_VOCAL_BOOST_SCALE_KEY) ?? 1.0
        self.eqBoosts.treble = UserDefaults.standard.float (forKey: EQ_TREBLE_BOOST_SCALE_KEY) ?? 1.0

        self.loadDuplicatePlayables = UserDefaults.standard.bool (forKey: LOAD_DUPLICATE_PLAYABLES_KEY) ?? false
        self.loadAppleMusic = UserDefaults.standard.bool (forKey: LOAD_APPLE_MUSIC_KEY) ?? false
        self.currentLoadAppleMusic = self.loadAppleMusic
        self.prioritizeLikeDislike = UserDefaults.standard.bool (forKey: PRIORITIZE_LIKE_DISLIKE_KEY) ?? true
        self.prioritizePlayHistory = UserDefaults.standard.bool (forKey: PRIORITIZE_PLAY_HISTORY_KEY) ?? true
        self.sortShuffleFactor = UserDefaults.standard.double (forKey: SORT_SHUFFLE_FACTOR_KEY) ?? 1.0
        self.logDiagnostics = UserDefaults.standard.bool (forKey: LOG_DIAGNOSTICS_KEY)
        self.persistentLog = PersistentLog (logFileName: PERSISTENT_LOG_FILE_NAME, enable: self.logDiagnostics)
        
        self.setSortShuffleLowerLimit (sortShuffleFactor: sortShuffleFactor)
    }
    
    public func set (currentGroupByString: String, propagateChange: Bool = false) {
        self.currentGroupByString = currentGroupByString
        
        do {
            try self.groupByModel.setCurrentFrom (rawValue: currentGroupByString, propagateChange: propagateChange)
            UserDefaults.standard.set (currentGroupByString, forKey: CURRENT_GROUP_BY_KEY)
        } catch {
            logError ("Error setting current GroupBy: \(error)")
        }
    }
    
    public func set (currentAudioLocationString: String, propagateChange: Bool = false) {
        self.currentAudioLocationString = currentAudioLocationString
        
        do {
            try self.audioLocationModel.setCurrentFrom (rawValue: currentAudioLocationString, propagateChange: propagateChange)
            UserDefaults.standard.set (currentAudioLocationString, forKey: CURRENT_AUDIO_LOCATION_KEY)
        } catch {
            logError ("Error setting current AudioLocation: \(error)")
        }
    }
    
    public func set (currentSpeakerTypeString: String, propagateChange: Bool = false) {
        self.currentSpeakerTypeString = currentSpeakerTypeString
        
        do {
            try self.speakerTypeModel.setCurrentFrom (rawValue: currentSpeakerTypeString, propagateChange: propagateChange)
            UserDefaults.standard.set (currentSpeakerTypeString, forKey: CURRENT_SPEAKER_TYPE_KEY)
        } catch {
            logError ("Error setting current SpeakerType: \(error)")
        }
    }
    
    public func set (eqBassBoost: Float, propagateChange:Bool = false) {
        self.eqBoosts.bass = eqBassBoost
        
        do {
            UserDefaults.standard.set (eqBoosts.bass, forKey: EQ_BASS_BOOST_SCALE_KEY)
            if propagateChange {
                NotificationCenter.default.post (name: .eqBoostsChange, object: self.eqBoosts)
            }
        } catch {
            logError ("Error setting eq bass boost scale: \(error)")
        }
    }
    
    public func set (eqVocalBoost: Float, propagateChange:Bool = false) {
        self.eqBoosts.vocal = eqVocalBoost
        
        do {
            UserDefaults.standard.set (eqBoosts.vocal, forKey: EQ_VOCAL_BOOST_SCALE_KEY)
            if propagateChange {
                NotificationCenter.default.post (name: .eqBoostsChange, object: self.eqBoosts)
            }
        } catch {
            logError ("Error setting eq vocal boost scale: \(error)")
        }
    }
    
    public func set (eqTrebleBoost: Float, propagateChange:Bool = false) {
        self.eqBoosts.treble = eqTrebleBoost
        
        do {
            UserDefaults.standard.set (eqBoosts.treble, forKey: EQ_TREBLE_BOOST_SCALE_KEY)
            if propagateChange {
                NotificationCenter.default.post (name: .eqBoostsChange, object: self.eqBoosts)
            }
        } catch {
            logError ("Error setting eq treble boost scale: \(error)")
        }
    }
    
    private func setSortShuffleLowerLimit (sortShuffleFactor: Double) {
        self.sortShuffleLowerLimit = 1.0 - sortShuffleFactor
    }
    
    public func set (sortShuffleFactor: Double, propagateChange: Bool = false) {
        guard sortShuffleFactor >= 0.0 && sortShuffleFactor <= 1.0 else {
            logError ("Invalid sortShuffleFactor: \(sortShuffleFactor). It should be between 0.0 and 1.0")
            return
        }
        
        self.sortShuffleFactor = sortShuffleFactor
        UserDefaults.standard.set (sortShuffleFactor, forKey: SORT_SHUFFLE_FACTOR_KEY)
        
        self.setSortShuffleLowerLimit (sortShuffleFactor: sortShuffleFactor)
        
        if propagateChange {
            NotificationCenter.default.post (name: .sortShuffleFactorChange, object: sortShuffleFactor)
        }
    }
    
    public func set (loadDuplicatePlayables: Bool) {
        self.loadDuplicatePlayables = loadDuplicatePlayables
        UserDefaults.standard.set (loadDuplicatePlayables, forKey: LOAD_DUPLICATE_PLAYABLES_KEY)
    }
    
    public func set (hasAppleMusicSubscription: Bool) {
        self.hasAppleMusicSubscription = hasAppleMusicSubscription
    }
    
    public func set (loadAppleMusic: Bool) {
        self.loadAppleMusic = loadAppleMusic
        UserDefaults.standard.set (loadAppleMusic, forKey: LOAD_APPLE_MUSIC_KEY)
    }
    
    public func set (prioritizeLikeDislike: Bool, propagateChange: Bool = false) {
        self.prioritizeLikeDislike = prioritizeLikeDislike
        UserDefaults.standard.set (prioritizeLikeDislike, forKey: PRIORITIZE_LIKE_DISLIKE_KEY)
        
        if propagateChange {
            NotificationCenter.default.post (name: .prioritizeLikeDislikeChange, object: prioritizeLikeDislike)
        }
    }
    
    public func set (prioritizePlayHistory: Bool, propagateChange: Bool = false) {
        self.prioritizePlayHistory = prioritizePlayHistory
        UserDefaults.standard.set (prioritizePlayHistory, forKey: PRIORITIZE_PLAY_HISTORY_KEY)
        
        if propagateChange {
            NotificationCenter.default.post (name: .prioritizePlayHistoryChange, object: prioritizePlayHistory)
        }
    }
    
    public func set (logDiagnostics: Bool) {
        self.logDiagnostics = logDiagnostics
        UserDefaults.standard.set (logDiagnostics, forKey: LOG_DIAGNOSTICS_KEY)
        if logDiagnostics {
            persistentLog.enable ()
        } else {
            persistentLog.disable ()
        }
    }
    
    public func logInfo (_ message: String) {
        AppLog.info (message, persistentLog: persistentLog)
    }
    
    public func logError (_ message: String) {
        AppLog.error (message, persistentLog: persistentLog)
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

public extension Notification.Name {
    static let sortShuffleFactorChange = Notification.Name ("sortShuffleFactorChange")
    static let prioritizeLikeDislikeChange = Notification.Name ("prioritizeLikeDislikeChange")
    static let prioritizePlayHistoryChange = Notification.Name ("prioritizePlayHistoryChange")
    static let eqBoostsChange = Notification.Name ("eqBoostsChange")
    static let audioGroupListeningChange = Notification.Name ("audioGroupListeningChange")
}
