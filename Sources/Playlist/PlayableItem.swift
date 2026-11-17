//
//  PlayableItem.swift
//  my-music-app
//
//  Created by Deepak Malkan on 9/16/24.
//

import SwiftUI
import MyUtilLib
import MediaPlayer

fileprivate let DEFAULT_IMAGE_NAME = "waveform"

/// A base class that represents a music/audio item.
/// A PlayableItem (together with its sub-types) has or provides the property data that in turn is extracted from the audio item file (such as an mp3), or specifically stored in the app's database.
@available(macOS 13.0, *)
@available(iOS 16.0, *)
public class PlayableItem {
    public let playableKey: PlayableKey
    public let playlistDb: PlaylistDb?
    
    // The following are computed properties that sub-types are expected to implement.
    public var userSource: PlayableLibrarySource { return .UNKNOWN_LIBRARY }
    public var url: URL? { return nil }
    
    // The following settable properties are mapped to PlayableProperties. So direct access is not available.
    // Get access is through "getProperty (property: PlayableProperty).
    // Set access are through individual "set ()" functions.
    private var playCount: Int32?
    private var likeOrDislike: PlayableLikeOrDislike?
    
    // The last time the playable was played. Stored as a ISO 8601 string.
    private var lastPlayTime: String?
    
    // The override property holder - mainly for tag category properties.
    private var overrideMetadata: OverrideMetadata
    
    public var isDRMProtected: Bool {
        get { return false }
    }
    
    public init (playableKey: PlayableKey, playlistDb: PlaylistDb?) {
        self.playableKey = playableKey
        self.playlistDb = playlistDb
        
        // Load the override metadata attributes if available.
        do {
            if let overrideAttributes = try playlistDb?.getLocalPlayableOverrideAttributes (playableKey: playableKey) {
                self.overrideMetadata = OverrideMetadata (jsonString: overrideAttributes)
            }
            else {
                self.overrideMetadata = OverrideMetadata ()
            }
        } catch {
            AppLog.error ("Could not load override attributes for playable: \(playableKey.primaryID), error: \(error)")
            self.overrideMetadata = OverrideMetadata ()
        }
    }
    
    // if matchPrimary is false, then match with secondary.
    public func matchesKey (playableKey: PlayableKey, matchPrimary: Bool = true) -> Bool {
        if let dbSource = playableKey.dbSource, self.playableKey.dbSource != dbSource { return false }
        
        if matchPrimary {
            return self.playableKey.primaryID == playableKey.primaryID
        } else {
            return self.playableKey.secondaryID == playableKey.secondaryID
        }
    }
    
    public func filter (searchText: String) -> Bool {
        return self.playableKey.primaryID.localizedCaseInsensitiveContains (searchText)
    }
    
    // Depend on sub-type to override
    public func prepareToPlay (playContext: PlayContext) throws {
        throw CodeError.NotImplemented ("PlayableItem.prepareToPlay is not implemented for \(type(of: self))")
    }
    
    // Depend on sub-type to overrride
    public func play (playContext: PlayContext, userInitiated: Bool, audioSettings: AudioSettings? = nil) { }
    
    // Depend on sub-type to overrride
    public func playAt (playContext: PlayContext, atTime: Double, audioSettings: AudioSettings? = nil) { }
    
    // Depend on sub-type to overrride
    public func isPlaying (playContext: PlayContext) -> Bool { return false }
    
    // Depend on sub-type to overrride
    public func pause (playContext: PlayContext, userInitiated: Bool) { }
    
    // Depend on sub-type to overrride
    public func stop (playContext: PlayContext) { }
    
    // Depend on sub-type to overrride
    public func getDuration () -> TimeInterval { return 0 }
    
    // Depend on sub-type to overrride
    public func getCurrentTime (playContext: PlayContext) -> TimeInterval { return 0 }
    
    public static func getDefaultImage () -> Image {
        return Image (systemName: DEFAULT_IMAGE_NAME)
    }
    
#if os(iOS)
    public static func getDefaultUIImage () -> UIImage? {
        return UIImage (systemName: DEFAULT_IMAGE_NAME)
    }
    
    public func getUIImage () -> UIImage? {
        return PlayableItem.getDefaultUIImage ()
    }
#endif
    
    public func getImage () -> Image {
        return PlayableItem.getDefaultImage ()
    }
    
    // Need to be careful to change the logic of this function, as the title is used
    // as secondary-id (for songs that have a media-item) stored in the Sqlite db associated with a Playable.
    // Currently the secondary-id is not really used. In the event that it's leveraged, then we need either call
    // mediaitem.title () directly wherever secondary-id is used, or change getTitle () to have a parameter to getOriginal = true.
    public func getTitle () -> String {
        if let value = getProperty (property: .Title) {
            return value
        }
        // TBD: The following statement is not expected to be executed.
        return "Unknown Title"
    }
    
    /// Returns the value of the specified property.
    ///
    /// Most properties are provided by the playable subtype. In this case, the subtype nees to
    /// override the function.
    /// Properties that are managed directly by the app, including settable properties, are handled here.
    ///
    /// - Parameters:
    ///   - property: The property whose value should be returned.
    ///   - getOriginal: If `true`, returns the original value of the property,
    ///     ignoring any override set using `setProperty`. Defaults to `false`.
    ///   - forDisplay: If 'true', returns a value amenable for display purposes. Currently only date type properties support this.
    ///
    /// - Returns: The property value, or `nil` if the property has no value.
    public func getProperty (property: PlayableProperty, getOriginal: Bool = false, forDisplay: Bool = false) -> String? {
        switch property {
        case .Title:
            // If the sub-type does not find it's title, then build up a title from URL
            if let url = self.url {
                let urlFileName = url.deletingPathExtension ().lastPathComponent
                return urlFileName
            }
            return nil
        case .PlayCount:
            if self.playCount == nil {
                guard let playlistDb else { return "0" }
                
                do {
                    self.playCount = try playlistDb.getPlayableCount (playableKey: self.playableKey)
                } catch {
                    AppLog.error ("Could not get playcount for \(self.playableKey.primaryID): \(error)")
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
        case .LikeDislike:
            let likeOrDislike = getLikeOrDislike ()
            return likeOrDislike.getStringValue ()
        case .UserSource:
            return self.userSource.description
        case .DateAdded:
            // For a PlayableItem that has a URL, return the URL's creationDate as its Date Added.
            // This is not generally the right value to return. Simply a fallback value.
            if let url = self.url {
                do {
                    let values = try url.resourceValues (forKeys: [.creationDateKey])
                    if let creationDate = values.creationDate {
                        if forDisplay {
                            return creationDate.condensedString ()
                        } else {
                            return creationDate.ISO8601Format ()
                        }
                    }
                } catch {
                    // do nothing. Fall thru'
                }
            }
            return nil
        default:
            return nil
        }
    }
    
    func getOverrideProperty (property: PlayableProperty) -> String? {
        return overrideMetadata.getValue (forKey: property.rawValue)
    }
    
    /// Check if the properfy's value can be overridden. By default return false. Individual sub-types can decide
    /// to allow the override.
    func supportsOverride (property: PlayableProperty) -> Bool {
        return false
    }
    
    public func isPropertyOverridden (property: PlayableProperty) -> Bool {
        return overrideMetadata.hasValue (forKey: property.rawValue)
    }
    
    // if value is nil, then remove the override property.
    private func setOverrideProperty (property: PlayableProperty, value: String?) throws {
        if property.category != .Tag || !supportsOverride (property: property) {
            throw ErrorSetProperty.InvalidProperty ("Cannot set property: \(property), value: \(value ?? "")")
        }
        
        overrideMetadata.set (forKey: property.rawValue, value: value)
        try playlistDb?.updateLocalPlayableOverrideAttributes (playableKey: playableKey, overrideAttributes: overrideMetadata.jsonString)
    }
    
    

    /// Two categories of properties can be set:
    /// (1) For properties of category AppUserManaged, the the value is updated in-place (not as an override).
    /// (2) For Properties of category Tag - If it can be set, then it is implemented as a property override
    ///     A property override doesn't touch the original property value (typically stored in the file, such as metadata in the a .mp3 file) of the item.
    ///     Depend on the sub-types to decide if the property can be overridden.
    ///     If a particular property cannot be set or overridden on the item, then an appropriate error is thrown.
    ///     It is upto the individual items to first check for the override value, before extracting the original value.
    public func setProperty (property: PlayableProperty, value: String?) throws {
        switch property {
        case .Like:
            if let value {
                setLike (value: value)
            }
        case .Dislike:
            if let value {
                setDislike (value: value)
            }
        case .LikeDislike:
            if let value {
                setLikeDislike (value: value)
            }
        default:
            try setOverrideProperty (property: property, value: value)
        }
    }
        
    // playCount can only be incremented.
    public func incrementPlayCount () {
        do {
            if self.playCount == nil {
                if let playlistDb {
                    self.playCount = try playlistDb.getPlayableCount (playableKey: self.playableKey)
                }
            }
            
            if self.playCount == nil {
                self.playCount = 0
            }
            
            self.playCount! += 1
            
            try playlistDb?.updatePlayableCount (playableKey: self.playableKey, count: self.playCount!)
        } catch {
            AppLog.error ("Could not update PlayableItem playCount: \(error)")
        }
    }
    
    private func getLikeOrDislike () -> PlayableLikeOrDislike {
        if self.likeOrDislike == nil {
            if let playlistDb {
                do {
                    self.likeOrDislike = try playlistDb.getPlayableLikeOrDislike (playableKey: self.playableKey)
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
    
    private func setLikeOrDislike (likeOrDislike: PlayableLikeOrDislike) {
        self.likeOrDislike = likeOrDislike
        
        do {
            try playlistDb?.updatePlayableLikeOrDislike (playableKey: self.playableKey, likeOrDislike: likeOrDislike)
        } catch {
            AppLog.error ("Could not set PlayableItem likeOrDislike: \(error)")
        }
    }
    
    
    private func setLikeOrDislike (setLike: Bool, value: Bool) {
        var likeOrDislike = getLikeOrDislike ()
        
        if setLike {
            if value == true {
                likeOrDislike = .Like
            }
        } else {
            if value == false {
                likeOrDislike = .Dislike
            }
        }
        
        setLikeOrDislike (likeOrDislike: likeOrDislike)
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
        
        setLikeOrDislike (likeOrDislike: likeOrDislike)
    }
    
    public func setLike (value: String) {
        guard let boolValue = value.bool else {
            // TBD: Should raise an error actually.
            return
        }
        setLikeOrDislike (setLike: true, value: boolValue)
    }
    
    public func setDislike (value: String) {
        guard let boolValue = value.bool else {
            // TBD: Should raise an error actually.
            return
        }
        setLikeOrDislike (setLike: false, value: boolValue)
    }
    
    public func setLikeDislike (value: String) {
        let likeOrDislike = PlayableLikeOrDislike.fromString(value: value)
        setLikeOrDislike (likeOrDislike: likeOrDislike)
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
                    self.lastPlayTime = try playlistDb.getPlayableLastPlayTime (playableKey: self.playableKey)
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
    
    public func getDateAdded () -> String? {
        // By default, return nil. The types that support date added need to override this func.
        return nil
    }
    
    // Input time format is ISO 8601 string format, such as "2024-10-03T12:34:56Z"
    public func set (dateAdded: String?) {
        // By default do nothing. The types that support date added need to override this func
    }
} // PlayableItem
