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

@available(macOS 13.0, *)
@available(iOS 16.0, *)
// PlayableDbSource represents the source from which the Playable is loaded.
// It is called Db, as this value is persisted in the SQLite Db.
public enum PlayableDbSource: String, CaseIterable {
    case MP_MEDIA = "M"
    case LOCAL_FOLDER = "L"
    
    // Get prefix to attach to primary id in Playable's Sqlite table
    public func getPrefix () -> String {
        return "**\(self.rawValue)**-"    // Same format as that used for APPLE_MUSIC_PLAYLIST_KEY_PREFIX
    }
}

@available(macOS 13.0, *)
@available(iOS 16.0, *)
// PlayableLibrarySource is similar to PlayableDbSource as it represents the source library of the Playable.
// It is a user-facing categorization and is presented in the GUI, but not expected to be stored or persisted anywhere.
public enum PlayableLibrarySource: String {
    case APPLE_MUSIC_LIBRARY = "Apple Music"
    case APPLE_USER_LIBRARY = "User Library"
    case LOCAL_FOLDER_LIBRARY = "Local Library"
    case UNKNOWN_LIBRARY = "Unknown Library"
}

@available(macOS 13.0, *)
@available(iOS 16.0, *)
public class PlayableKey {
    // The source of the Playable from a persistence/db standpoint.
    // Currently there are two sources which provide Playables -
    // (a) The Apple Library. These consist of two user-level sub-sources - (both represented by MPMediaItem)
    //      (i) one a DRM item controlled by Apple Music and
    //      (ii) the other which represents a user-library item.
    // (b) A Local Folder. Currently, the local folder is under the control of the App.
    // dbSource is optional. If nil, then the source can be either (a) or (b) above
    public let dbSource: PlayableDbSource?
    
    // The primary ID of a PlayableItem is:
    // (1) For an Apple Library media item - the media-item's persistentID
    // (2) For a Local Folder item - the relative file-path of the item (relative to the base-folder path-name)
    // The combination of 'dbSource' + 'primaryID' needs to be unique.
    public let primaryID: String
    
    // The secondary ID is optional.
    // The secondary of a PlayableItem is:
    // (1) For an Apple Library media item - its title (aka name).
    //     We can revert to search by the title, if the persistentID changes.
    //     Currently there isn't a good way to test if/when the persistentID changes.
    //     It is possible that the persistentID can change, but under what conditions is unknown.
    //     So for now we simply have a provision of a secondary ID as a backup id. But it is not used.
    // (2) For a Local Folder item - there is no secondary key stored.
    public let secondaryID: String?
    
    // When initializing do not allow a nil dbSource.
    public init (dbSource: PlayableDbSource, primaryID: String, secondaryID: String? = nil) {
        self.dbSource = dbSource
        self.primaryID = primaryID
        self.secondaryID = secondaryID
    }
    
#if os(iOS)
    public init (mediaItem: MPMediaItem) {
        self.dbSource = .MP_MEDIA
        
        let mediaItemID = mediaItem.persistentID
        self.primaryID = "\(mediaItemID)"
        
        self.secondaryID = mediaItem.title
    }
#endif
    
    public init (playableKey: PlayableKey) {
        self.dbSource = playableKey.dbSource
        self.primaryID = playableKey.primaryID
        self.secondaryID = playableKey.secondaryID
    }
    
    // Parses 'dbPrimaryKey' into dbSource & primaryID. The dbPrimaryKey syntax is **X**-primaryID, when X = dbSource enum.
    private static func parse (dbPrimaryKey: String) -> (dbSource: PlayableDbSource?, primaryID: String) {
        for dbSource in PlayableDbSource.allCases {
            let dbSourcePrefix = dbSource.getPrefix ()
            if dbPrimaryKey.hasPrefix (dbSourcePrefix) {
                let startIndex = dbPrimaryKey.index (dbPrimaryKey.startIndex, offsetBy: dbSourcePrefix.count)
                let primaryID = String (dbPrimaryKey[startIndex...])
                return (dbSource: dbSource, primaryID: primaryID)
            }
        }
        
        // If dbPrimaryKey does not have a dbSource enum value wrapped around **X**- (where X = dbSource enum),
        // then return a nil dbSource and dbPrimaryKey as the primaryID
        return (dbSource: nil, primaryID: dbPrimaryKey)
    }
    
    public func getDbPrimaryKey () -> String {
        let dbSourcePrefix = self.dbSource?.getPrefix ()
        return "\(dbSourcePrefix ?? "")\(self.primaryID)"
        
    }
    
    // 'dbPrimaryKey' represents the primary key string as stored in Playable's Sqlite table.
    // It a composition of dbSource & primaryID
    public init (dbPrimaryKey: String, secondaryID: String? = nil) {
        (self.dbSource, self.primaryID) = PlayableKey.parse (dbPrimaryKey: dbPrimaryKey)
        self.secondaryID = secondaryID
    }
    
} // PlayableKey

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
    // Return false = prepareToPlay failed, true = success
    @discardableResult
    public func prepareToPlay (playContext: PlayContext) -> Bool { return false }
    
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
            return self.userSource.rawValue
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
