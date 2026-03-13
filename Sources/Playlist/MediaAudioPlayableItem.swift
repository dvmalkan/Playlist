//
//  UserMediaPlayableItem.swift
//  Playlist
//
//  Created by Deepak Malkan on 12/26/24.
//
import MediaPlayer
import MyUtilLib

#if os(iOS)

// A UserPlayableItem that represents an audio item in the user's media library.
// The Item is played using an AVAudioPlayer (of AVAudioPlayerManager), and thus needs to have an URL.
@available(iOS 15, *)
public class MediaAudioPlayableItem: MediaPlayableItem {
    // private var audioPlayerManager: AVAudioPlayerManager
    private var audioPlayerManager: AVAudioEnginePlayerManager

    public init (name: String, mediaItem: MPMediaItem, playlistDb: PlaylistDb?) {
        let url = mediaItem.value (forProperty: MPMediaItemPropertyAssetURL) as? URL
        self.audioPlayerManager = AVAudioEnginePlayerManager (fileURL: url!)
        super.init (name: name, itemType: "User", playlistDb: playlistDb, mediaItem: mediaItem)
    }
    
    override public func play (userInitiated: Bool, audioSettings: AudioSettings? = nil) {
        self.audioPlayerManager.play (userInitiated: userInitiated, audioSettings: audioSettings)
    }
    
    override public func playAt (atTime: Double, audioSettings: AudioSettings? = nil) {
        self.audioPlayerManager.playAt (atTime: atTime, audioSettings: audioSettings)
    }
    
    override public func isPlaying () -> Bool {
        return self.audioPlayerManager.isPlaying ()
    }
    
    override public func pause (userInitiated: Bool) {
        self.audioPlayerManager.pause (userInitiated: userInitiated)
    }
    
    override public func stop () {
        self.audioPlayerManager.stop ()
    }
    
    override public func getCurrentTime () -> TimeInterval {
        return self.audioPlayerManager.getCurrentTime ()
    }
}

// Get all music items that are stored on the device's user library.
@available(iOS 15, *)
public func loadAllMediaPlaylistFromUserLibrary (playlistDb: PlaylistDb? = nil, settings: PlaylistSettings? = nil) -> StaticPlaylist {
    let loadAppleMusic = settings?.loadAppleMusic ?? false
    let loadDuplicatePlayables = settings?.loadDuplicatePlayables ?? false
    
    var playableList = [Playable] ()
    
    MPMediaLibrary.requestAuthorization (authorizationHandler)

    let songs = MPMediaQuery.songs ()
    // A collection of MPMediaItem instances (https://developer.apple.com/documentation/mediaplayer/mpmediaitem)
    let items = songs.items
    var uniqueNames = Set<String> ()
    
    guard let items else {
        AppLog.info ("No songs founds on device")
        return try! StaticPlaylist (name: ALL_USER_PLAYLIST_NAME, description: ALL_USER_PLAYLIST_DESCRIPTION, isReadOnly: true, canBeRenamed: false, canBeDeleted: false, playables: playableList)
    }
    
    AppLog.info ("Got \(items.count) songs")
    
    var numDuplicates = 0
    for item in items {
        let mediaType = item.mediaType
        if (mediaType != MPMediaType.music) { // Can use anyAudio too .. for later when we support podcasts, etc.
            continue
        }
        
        if var name = item.title {
            if !loadDuplicatePlayables && uniqueNames.contains (name) {
                numDuplicates += 1
                continue
            }
            var playableItem: PlayableItem?
            
            // Remove single and double quotes from title. They can potentially create confusion when storing in sqlite db
            name = name.removeCharacters (from: "'\"")
#if os(macOS)
            playableItem = MediaAudioPlayableItem (name:name, mediaItem: item, playlistDb: playlistDb)
#else
            let isDRM = MediaControllerPlayableItem.isDRM (mediaItem: item)
            if isDRM {
                if loadAppleMusic {
                    playableItem = MediaControllerPlayableItem (name:name, playlistDb: playlistDb, mediaItem: item)
                } else {
                    AppLog.info ("Did not load item with DRM: \(name)")
                }
            } else {
                playableItem = MediaAudioPlayableItem (name:name, mediaItem: item, playlistDb: playlistDb)
            }
#endif
            if let playableItem {
                let playable = Playable (playableItem: playableItem)
                playableList.append (playable)
                uniqueNames.insert (name)
            }
        }
    }
    
    if !loadDuplicatePlayables {
        AppLog.info ("Got \(numDuplicates) duplicate songs")
    }

    return try! StaticPlaylist (name: ALL_USER_PLAYLIST_NAME, description: ALL_USER_PLAYLIST_DESCRIPTION, isReadOnly: true, canBeRenamed: false, canBeDeleted: false, playables: playableList)
}

@available(iOS 15.0, *)
private func authorizationHandler (status: MPMediaLibraryAuthorizationStatus) {
    if status != .authorized {
        AppLog.info ("Media library authorization failed")
    }
}

#endif
