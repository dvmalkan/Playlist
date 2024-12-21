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
import AVKit

/// A PlayableItem that represents an audio item in the user's media library (manually downloaded audio data).
/// The Item is based on MPMediaItem which is available only on iOS.
@available(iOS 15, *)
public class UserLibraryPlayableItem: PlayableItem {
    var mediaItem: MPMediaItem
    
    override var url: URL? {
        mediaItem.value (forProperty: MPMediaItemPropertyAssetURL) as? URL
    }
    
    public init (name: String, mediaItem: MPMediaItem) {
        self.mediaItem = mediaItem
        super.init (name: name)
    }
    
    public override func getUIImage () -> UIImage? {
        guard let artwork = mediaItem.artwork else { return nil }
        return artwork.image (at: CGSize (width: 40, height: 40))
    }
    
    public override func getImage () -> Image {
        guard let uiImage = self.getUIImage () else { return PlayableItem.getDefaultImage ()}
        return Image (uiImage: uiImage)
    }
    
    public override func getProperty (property: PlayableProperty?) -> String? {
        guard let property = property else { return nil }
        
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
    
    // Override to do nothing. All common properties are gotten out of MPMediaItem .. set method "getProperty"
    public override func loadMetadata () { }
}
#endif
