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
public class PlayableItem : Hashable, Identifiable {
    public let id: Int
    let name: String
    var metadataFormat: MetadataFormat?
    var metadata: Metadata?

    // URL is a readonly computed property, that sub-types are expected to implement
    var url: URL? {
       return nil
    }

    public init (id: Int, name: String) {
        self.id = id
        self.name = name
    }
    
    // To conform with Equatable protocol
    public static func == (lhs: PlayableItem, rhs: PlayableItem) -> Bool {
        return lhs.id == rhs.id
    }

    // To conform with Hashable protocol
    public func hash (into hasher: inout Hasher) {
        hasher.combine(id)
    }
    
    public func filter (searchText: String) -> Bool {
        return name.localizedCaseInsensitiveContains (searchText)
    }
    
    @available(iOS 13.0, *)
    @available(macOS 11.0, *)
    public func getDefaultImage () -> Image {
        return Image (systemName: "waveform")
    }
    
    @available(iOS 13.0, *)
    @available(macOS 11.0, *)
    public func getImage () -> Image {
        guard let metadata = metadata else { return getDefaultImage () }
#if os(iOS)
        guard let image = metadata.image else { return getDefaultImage () }
        return Image (uiImage: image)
#elseif os(macOS)
        guard let image = metadata.image else { return getDefaultImage () }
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
        
        do {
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
        }
        catch {
            debugPrint ("Asset.load/item.load threw error")
            return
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
