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
import MyUtilLib

// A PlayableItem that represents an music/audio item in the user's media library.
// The item is based on MPMediaItem which is available only on iOS.
// The item extracts its properties using the API supported  by MPMediaItem. It does not attempt to
// look directly at the metadata that might be stored with the item.
// The audio item is expected to represent a user (manually - such as thru' iTunes from a laptop/macbook) loaded audio data, or
// a DRM Protected audio data that may have been downloaded by the Apple Music app.
@available(iOS 16, *)
public class MediaPlayableItem: PlayableItem {
    public let mediaItem: MPMediaItem

    override public var url: URL? {
        return mediaItem.value (forProperty: MPMediaItemPropertyAssetURL) as? URL
    }
    
    public init (playableKey: PlayableKey, mediaItem: MPMediaItem, playlistDb: PlaylistDb?) {
        self.mediaItem = mediaItem
        super.init (playableKey: playableKey, playlistDb: playlistDb)
    }
    
    private func getRawUIImage () -> UIImage? {
        guard let artwork = mediaItem.artwork else { return nil }
        return artwork.image (at: artwork.bounds.size)
    }
    
    public override func getUIImage () -> UIImage? {
        return getRawUIImage () ?? PlayableItem.getDefaultUIImage ()
    }
    
    public override func getImage () -> Image {
        guard let uiImage = self.getRawUIImage () else { return PlayableItem.getDefaultImage () }
        return Image (uiImage: uiImage)
    }
    
    override public func getProperty (property: PlayableProperty, getOriginal: Bool = false, forDisplay: Bool = false) -> String? {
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
        case .Title:
            return mediaItem.title
        case .Track:
            return String (mediaItem.albumTrackNumber)
        case .Year:
            guard let itemYearNumber = mediaItem.value (forProperty: "year") as? NSNumber else { return nil }
            return "\(itemYearNumber)"
        case .DiscCount:
            return "\(mediaItem.discCount)"
        case .DiscNumber:
            return "\(mediaItem.discNumber)"
        default:
            return super.getProperty (property: property)
        }
    }
    
    override public func getDuration () -> TimeInterval {
        guard let duration = mediaItem.value (forProperty: MPMediaItemPropertyPlaybackDuration) as? NSNumber else {
            return 0
        }

        let value = duration.doubleValue

        if !value.isFinite {
            AppLog.error ("⚠️ Invalid media duration: \(value) for Playable: \(self.getTitle ())")
            return 0
        }

        return value
    }
} // MediaPlayableItem
#endif

