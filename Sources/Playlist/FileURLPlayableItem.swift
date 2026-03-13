//
//  MusicFile.swift
//  my-music-app
//
//  Created by Deepak Malkan on 9/3/24.
//

import SwiftUI
import AVKit

/// A PlayableItem that represents music/audio file with a URL (such as a file embedded in the application target's resource bundle).
/// It is currently used to test the Music Player in the simulator.
/// It extracts its properties from the audio file's metadata.
@available(macOS 10.15, *)
@available(iOS 15.0, *)
public class FileURLPlayableItem: PlayableItem {
    var fileURL: URL
    var metadataFormat: MetadataFormat?
    var metadata: Metadata?

    // Cache duration, since it needs to load the AudioPlayer to get duration, which is an expensive operation.
    private var duration: TimeInterval?
    
    // private var playerManager: AVAudioPlayerManager
    private var playerManager: AVAudioEnginePlayerManager

    @available(macOS 12, *)
    public init (name: String, fileURL: URL, playlistDb: PlaylistDb?) {
        self.fileURL = fileURL
        // self.playerManager = AVAudioPlayerManager (fileURL: fileURL)
        self.playerManager = AVAudioEnginePlayerManager (fileURL: fileURL)
        super.init (name: name, itemType: "file", playlistDb: playlistDb)
        
        loadMetadata ()
    }
    
    override public var url: URL? {
        return fileURL
    }
    
#if os(iOS)
    @available(macOS 11.0, *)
    override public func getUIImage () -> UIImage? {
        guard let metadata = metadata else { return PlayableItem.getDefaultUIImage () }
        return metadata.image ?? PlayableItem.getDefaultUIImage ()
    }
#endif
    
    @available(macOS 11.0, *)
    override public func getImage () -> Image {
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
        
        let value = metadata.getTag (tagId: tagIdData.tagId)
        return value
    }

    override public func getProperty (property: PlayableProperty) -> String? {
        if property == .Name {
            return self.name
        } else {
            if let value = getMetadataProperty (property: property) {
                return value
            } else {
                return super.getProperty (property: property)
            }
        }
    }
    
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
    
    override public func play (userInitiated: Bool, audioSettings: AudioSettings? = nil) {
        self.playerManager.play (userInitiated: userInitiated)
    }
    
    override public func playAt (atTime: Double, audioSettings: AudioSettings? = nil) {
        self.playerManager.playAt (atTime: atTime, audioSettings: audioSettings)
    }
    
    override public func isPlaying () -> Bool {
        return self.playerManager.isPlaying ()
    }
    
    override public func pause (userInitiated: Bool) {
        self.playerManager.pause (userInitiated: userInitiated)
    }
    
    override public func stop () {
        self.playerManager.stop ()
    }
    
    override public func getDuration () -> TimeInterval {
        if self.duration == nil {
            // For duration, we do not use self.audioPlayerManager. Instead we create a temp audio player, get & cache the duration.
            // After getting the duration, we release the tmpAudioPlayer object. We need to do this, since only a limited
            // number of audioPlayer objects may be simultaneously in existence.
            guard let tmpAudioPlayer = AVAudioPlayerManager.createAVAudioPlayer (fileURL: self.url!) else {
                return 0
            }
            self.duration = tmpAudioPlayer.duration
            //let cmTime = tmpAudioPlayer.currentItem?.duration ?? CMTime.zero
            //let seconds = CMTimeGetSeconds (cmTime)  // Convert CMTime to second
            // self.duration = seconds
        }
        
        return self.duration!
    }
    
    override public func getCurrentTime () -> TimeInterval {
        return self.playerManager.getCurrentTime ()
    }
    
}

@available(iOS 15.0, *)
@available(macOS 12, *)
private func extractMusicItemsFromPath (path: String, playlistDb: PlaylistDb?) -> StaticPlaylist {
    var playableList = [Playable] ()
    let suffixList = ["m4a", "mp3"]
    
    
    do {
        let pathURL = URL (fileURLWithPath: path)
        let fileManager = FileManager.default
        if let enumerator = fileManager.enumerator (at: pathURL,
            includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles, .skipsPackageDescendants]) {
            for case let fileURL as URL in enumerator {
                let fileString = fileURL.absoluteString
                do {
                    let fileAttributes = try fileURL.resourceValues (forKeys:[.isRegularFileKey])
                    if fileAttributes.isRegularFile! {
                        for suffix in suffixList {
                            if (fileString.hasSuffix (suffix)) {
                                let name = fileURL.deletingPathExtension ().lastPathComponent // This preserves Unicode
                                                                           
                                let playableItem = FileURLPlayableItem (name:name, fileURL: fileURL, playlistDb: playlistDb)
                                // let playableItem = MediaControllerPlayableItem (name:name, playlistDb: playlistDb)
                                let playable = Playable (playableItem: playableItem)
                                playableList.append (playable)
                                break   // item with one of the suffix in suffixList found. Break out of the suffix loop. Go to next item
                            }
                        }
                    }
                } catch {
                    print (error, fileURL)
                }
            }
        }
    }
    
    return try! StaticPlaylist (name: ALL_EMBEDDED_PLAYLIST_NAME, description: ALL_EMBEDDED_PLAYLIST_DESCRIPTION, isReadOnly: true, canBeRenamed: false, canBeDeleted: false, playables: playableList)
}

@available(iOS 15.0, *)
@available(macOS 12, *)
public func loadAllFileURLPlaylistFromPath (path: String, playlistDb: PlaylistDb? = nil) -> StaticPlaylist {
    let allPlaylist = extractMusicItemsFromPath (path: path, playlistDb: playlistDb)
    return allPlaylist
}


 
