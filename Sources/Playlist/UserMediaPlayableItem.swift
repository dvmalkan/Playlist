//
//  UserMediaPlayableItem.swift
//  Playlist
//
//  Created by Deepak Malkan on 12/26/24.
//
import MediaPlayer

#if os(iOS)

// A UserPlayableItem that represents an audio item in the user's media library.
// The audio item may represent a manually uploaded audio data that does not have any protection
// The Item is based on MPMediaItem which is available only on iOS, and is played using an AVAudioPlayer (of AudioPlayerManager).
@available(iOS 15, *)
public class UserMediaPlayableItem: MediaPlayableItem {
    private var audioPlayerManager: AudioPlayerManager

    public init (name: String, mediaItem: MPMediaItem) {
        let url = mediaItem.value (forProperty: MPMediaItemPropertyAssetURL) as? URL
        self.audioPlayerManager = AudioPlayerManager (fileURL: url!)
        super.init (name: name, itemType: "User", mediaItem: mediaItem)
    }
    
    override var url: URL? {
        let url = mediaItem.value (forProperty: MPMediaItemPropertyAssetURL) as? URL
        return url
    }

    override public func play (playerContext: PlayerContext? = nil) {
        self.audioPlayerManager.play (playerContext: playerContext)
    }
    
    override public func playAt (atTime: Double, playerContext: PlayerContext? = nil) {
        self.audioPlayerManager.playAt (atTime: atTime, playerContext: playerContext)
    }
    
    override public func isPlaying () -> Bool {
        return self.audioPlayerManager.isPlaying ()
    }
    
    override public func pause () {
        self.audioPlayerManager.pause ()
    }
    
    override public func stop (playerContext: PlayerContext? = nil) {
        self.audioPlayerManager.stop (playerContext: playerContext)
    }
    
    override public func getCurrentTime (playerContext: PlayerContext? = nil) -> TimeInterval {
        return self.audioPlayerManager.getCurrentTime (playerContext: playerContext)
    }
}

// Get all music items that are stored on the device's user library.
@available(iOS 15, *)
public func loadAllMediaPlaylistFromUserLibrary () -> StaticPlaylist {
    var playableList = [Playable] ()
    
    MPMediaLibrary.requestAuthorization (authorizationHandler)

    let songs = MPMediaQuery.songs ()
    // A collection of MPMediaItem instances (https://developer.apple.com/documentation/mediaplayer/mpmediaitem)
    let items = songs.items
    
    if items == nil {
        print ("No songs founds on device")
        return try! StaticPlaylist (name: ALL_USER_PLAYLIST_NAME, description: ALL_USER_PLAYLIST_DESCRIPTION, isReadOnly: true, playables: playableList)
        
    }
    
    for item in items! {
        let mediaType = item.mediaType
        if (mediaType != MPMediaType.music) { // Can use anyAudio too .. for later when we support podcasts, etc.
            continue
        }
        
        let name = item.title
        if setupAsDRM (mediaItem: item) {
            print ("item setup as DRM \(name!)")
            let playableItem = DRMMediaPlayableItem (name:name!, mediaItem: item)
            let playable = Playable (playableItem: playableItem)
            
            playableList.append (playable)
        } else {
            let playableItem = UserMediaPlayableItem (name:name!, mediaItem: item)
            let playable = Playable (playableItem: playableItem)
            
            playableList.append (playable)
        }
    }
    return try! StaticPlaylist (name: ALL_USER_PLAYLIST_NAME, description: ALL_USER_PLAYLIST_DESCRIPTION, isReadOnly: true, playables: playableList)
}
private func setupAsDRM (mediaItem: MPMediaItem) -> Bool {
    let isCloudItem = mediaItem.isCloudItem
    if isCloudItem { return true }
    let isProtected = mediaItem.hasProtectedAsset
    if isProtected { return true }
    let url = mediaItem.value (forProperty: MPMediaItemPropertyAssetURL) as? URL
    if url == nil { return true }
    if AudioPlayerManager.createAVAudioPlayer (fileURL: url!) == nil { return true }
    
    return false
}

private func authorizationHandler (status: MPMediaLibraryAuthorizationStatus) {
    if status != .authorized {
        print ("Media library authorization failed")
    }
}

#endif
