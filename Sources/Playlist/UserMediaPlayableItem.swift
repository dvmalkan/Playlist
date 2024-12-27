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

    override public init (name: String, mediaItem: MPMediaItem) {
        let url = mediaItem.value (forProperty: MPMediaItemPropertyAssetURL) as? URL
        self.audioPlayerManager = AudioPlayerManager (fileURL: url!)
        super.init (name: name, mediaItem: mediaItem)
    }
    
    override var url: URL? {
        let url = mediaItem.value (forProperty: MPMediaItemPropertyAssetURL) as? URL
        return url
    }

    override public func play () {
        self.audioPlayerManager.play ()
    }
    
    override public func playAt (atTime: Double) {
        self.audioPlayerManager.playAt (atTime: atTime)
    }
    
    override public func isPlaying() -> Bool {
        return self.audioPlayerManager.isPlaying ()
    }
    
    override public func pause () {
        self.audioPlayerManager.pause ()
    }
    
    override public func stop () {
        self.audioPlayerManager.stop ()
    }
    
    override public func getCurrentTime () -> TimeInterval {
        return self.audioPlayerManager.getCurrentTime ()
    }
}

// Get all music items that are stored on the device's user library.
#if os(iOS)
@available(iOS 15, *)
public func loadAllMediaPlaylistFromUserLibrary () -> StaticPlaylist {
    var playableList = [Playable] ()
    
    // let songs = MPMediaQuery.songs ()
    let songs = MPMediaQuery ()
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
        
        let isProtected = item.value (forKey: MPMediaItemPropertyHasProtectedAsset) as! NSNumber? ?? 0
        if isProtected == 0 {
            let name = item.title
            let playableItem = UserMediaPlayableItem (name:name!, mediaItem: item)
            let playable = Playable (playableItem: playableItem)
            playableList.append (playable)
        }
    }
    return try! StaticPlaylist (name: ALL_USER_PLAYLIST_NAME, description: ALL_USER_PLAYLIST_DESCRIPTION, isReadOnly: true, playables: playableList)
}

#endif


#endif
