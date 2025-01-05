//
//  MediaPlayable.swift
//  my-music-app
//
//  Created by Deepak Malkan on 9/11/24.
//

#if os(iOS)
import Foundation
import MediaPlayer
import SwiftUI

// A PlayableItem that represents an audio item in the user's media library.
// The audio item may represent a manually uploaded audio data, or
// a DRM Protected audio data that may have been downloaded by Apple Music.
// The Item is based on MPMediaItem which is available only on iOS.
@available(iOS 15, *)
public class MediaPlayableItem: PlayableItem {
    var mediaItem: MPMediaItem

    override var url: URL? {
        let url = mediaItem.value (forProperty: MPMediaItemPropertyAssetURL) as? URL
        let isProtected = mediaItem.value (forKey: MPMediaItemPropertyHasProtectedAsset) as! NSNumber?
        if url == nil {
            if isProtected! == 1 {
                print ("url is nil & is Protected")
            } else {
                print ("url is nil, is not protected")
            }
        }
        return url
    }
    
    public init (name: String, itemType: String, mediaItem: MPMediaItem) {
        self.mediaItem = mediaItem
        super.init (name: name, itemType: itemType)
    }
    
    public override func getUIImage () -> UIImage? {
        guard let artwork = mediaItem.artwork else { return nil }
        return artwork.image (at: artwork.bounds.size)
    }
    
    public override func getImage () -> Image {
        guard let uiImage = self.getUIImage () else { return PlayableItem.getDefaultImage ()}
        return Image (uiImage: uiImage)
    }
    
    public override func getProperty (property: PlayableProperty) -> String? {
        switch property {
        case .Album:
            return mediaItem.albumTitle
        case .Artist:
            return mediaItem.artist
        case .AlbumArtist:
            return mediaItem.albumArtist
        case .Composer:
            return mediaItem.composer
        case .Genre:
            return mediaItem.genre
        case .ItemType:
            return self.itemType
        case .Language:
            return nil // not supported by MPMediaItem
        case .Name:
            return name
        case .Title:
            return mediaItem.title
        case .Track:
            return String (mediaItem.albumTrackNumber)
        case .Year:
            guard let itemYearNumber = mediaItem.value (forProperty: "year") as? NSNumber else { return nil }
            return "\(itemYearNumber)"
        }
    }
    
    override public func getDuration (playerContext: PlayerContext? = nil) -> TimeInterval {
        playerContext?.set (playerType: .MediaPlayer)
        
        guard let duration = mediaItem.value (forProperty: MPMediaItemPropertyPlaybackDuration) as? NSNumber else { return 0 }
        return TimeInterval (truncating: duration)
    }

}
#endif

