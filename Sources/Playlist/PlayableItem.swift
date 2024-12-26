//
//  PlayableItem.swift
//  my-music-app
//
//  Created by Deepak Malkan on 9/16/24.
//

import Foundation
import SwiftUI
import AVKit

/// A base class that represents a music/audio item
///  The 'id' is just a run-time id, different from the persistent-id that is associated with the Playable's persistent storage.
public class PlayableItem {
    let name: String
    var metadataFormat: MetadataFormat?
    var metadata: Metadata?

    // URL is a readonly computed property, that sub-types are expected to implement
    var url: URL? {
       return nil
    }

    public init (name: String) {
        self.name = name
    }
    
    public func filter (searchText: String) -> Bool {
        return name.localizedCaseInsensitiveContains (searchText)
    }
    
    // Depend on sub-type to overrride
    public func play () { }
    
    // Depend on sub-type to overrride
    public func playAt (atTime: Double) { }
    
    // Depend on sub-type to overrride
    public func isPlaying() -> Bool { return false }
    
    // Depend on sub-type to overrride
    public func pause () { }
    
    // Depend on sub-type to overrride
    public func stop () { }
    
    // Depend on sub-type to overrride
    public func getDuration () -> TimeInterval { return 0 }
    
    // Depend on sub-type to overrride
    public func getCurrentTime () -> TimeInterval { return 0 }
    
    @available(iOS 13.0, *)
    @available(macOS 11.0, *)
    public static func getDefaultImage () -> Image {
        return Image (systemName: "waveform")
    }
    
    @available(iOS 13.0, *)
    @available(macOS 11.0, *)
    public static func getDefaultUIImage () -> UIImage? {
        return UIImage (systemName: "waveform")
    }
    

#if os(iOS)
    @available(iOS 13.0, *)
    @available(macOS 11.0, *)
    public func getUIImage () -> UIImage? {
        guard let metadata = metadata else { return PlayableItem.getDefaultUIImage () }
        return metadata.image ?? PlayableItem.getDefaultUIImage ()
    }
#endif
    
    @available(iOS 13.0, *)
    @available(macOS 11.0, *)
    public func getImage () -> Image {
#if os(iOS)
        guard let uiImage = self.getUIImage () else { return PlayableItem.getDefaultImage () }
        return Image (uiImage: uiImage)
#elseif os(macOS)
        guard let metadata = metadata else { return PlayableItem.getDefaultImage () }
        guard let image = metadata.image else { return PlayableItem.getDefaultImage () }
        return Image (nsImage: image)
#endif
    }
    
    private func getMetadataProperty (property: PlayableProperty) -> String? {
        guard let metadataFormat = metadataFormat else { return nil }
        guard let metadata = metadata else { return nil }
        
        guard let propertyDataDict = MetadataFormat.getPlayablePropertyTagIdDict (format: metadataFormat) else { return nil }
        guard let tagIdData = propertyDataDict[property] else { return nil }
        
        let data = metadata.getTag (tagId: tagIdData.tagId)
        return data
    }
    

    public func getProperty (property: PlayableProperty?) -> String? {
        guard let property = property else { return nil }
        
        if property == .Name {
            return self.name
        } else {
            return getMetadataProperty (property: property)
        }
    }
    
    @available(iOS 15, *)
    @available(macOS 12, *)
    public func loadMetadata () {
        if self.metadata != nil {
            debugPrint ("Metadata already loaded for item: \(self.name)")
            return
        }
        
        guard let url = self.url else {
            debugPrint ("URL for Metadata fail")
            return
        }
        
        var metadataDict = [String: String] ()
#if os(iOS)
        var image: UIImage? = nil
#elseif os(macOS)
        var image: NSImage? = nil
#endif
        let asset = AVAsset (url: url)
        
#if os(iOS) || os(macOS)
        // let formats = try await asset.load (.availableMetadataFormats)
        let formats = asset.availableMetadataFormats
#endif
        
        if formats.count <= 0 {
            debugPrint ("No metadataformat for \(self.name)")
            return
        }
        // Even though the formats array implies that there can be multiple data formats, we pick the first one found
        // Generally formats.count is = 1. But sometimes, it is = 2. This case needs more work. For now, we pick the first
        // format that we recognize & support.
        var formatFound = false
        for format in formats {
            switch format {
            case AVMetadataFormat.id3Metadata:
                self.metadataFormat = MetadataFormat.mp3
                formatFound = true
            case AVMetadataFormat.iTunesMetadata:
                self.metadataFormat = MetadataFormat.mp4
                formatFound = true
            default:
                debugPrint ("Unsupported metadataformat \(format) for \(self.name)")
            }
            if formatFound { break }
        }
        
        if !formatFound {
            debugPrint ("Did not find a recognized metadataformat \(self.name)")
            return
        }
        
#if os(iOS) || os(macOS)
        // let assetMetadata = try await asset.load (.metadata)
        let assetMetadata = asset.metadata
#endif
        
        for item in assetMetadata {
            guard let identifier = item.identifier else {
                debugPrint ("Cannot get identifier")
                continue
            }
            
#if os(iOS) || os(macOS)
            // let value = try await item.load (.value)
            let value = item.value
#endif
            // Load image data, if identifier is of type image
            if metadataFormat == MetadataFormat.mp3 && identifier.rawValue == "id3/APIC" {
                guard let imageData = value as? Data else {
                    debugPrint ("Cannot extract image from metadata")
                    continue
                }
#if os(iOS)
                image = UIImage (data: imageData)
#elseif os(macOS)
                image = NSImage (data: imageData)
#endif
                continue
            }
            
            metadataDict [identifier.rawValue] = (value as? NSString) as String?
        }
        self.metadata = Metadata (metadataDict: metadataDict, image: image)
    }

    public func printMetadata () {
        guard let metadata = self.metadata else {
            print ("MetadataDict not loaded for item \(self.name)")
            return
        }
            
        metadata.printData ()
    }
}
