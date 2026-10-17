//
//  MusicFile.swift
//  my-music-app
//
//  Created by Deepak Malkan on 9/3/24.
//

import SwiftUI
import AVKit
import MyUtilLib

/// FileURLPlayableItem represents music/audio file with a URL in a folder. Currently such a PlayableItem is sourced from two locations:
/// (1) A file in a local folder associated with the application
/// (2) A file embedded in the application target's resource bundle.
/// A FileURLPlayableItem knows is containing Folder.
/// It is used to load music items shared with the application or to test the Music Player in the simulator.
/// FileURLPlayableItem extracts its properties from the audio file's metadata.
/// The Item is played using AVAudioFile + AVAudioEngine. Should the AudioEngine fail to start, then there is no fallback.
@available(macOS 13.0, *)
@available(iOS 16.0, *)
public class FileURLPlayableItem: PlayableItem {
    public let folderPlaylist: FolderPlaylist
    public let fileURL: URL
    
    private var metadataFormat: MetadataFormat?
    private var metadata: Metadata?

    public override var userSource: PlayableLibrarySource { return .LOCAL_FOLDER_LIBRARY(folderPlaylist.name) }
    public override var url: URL? { return fileURL }
    
    // The time when the playable was added. Stored as a ISO 8601 string.
    private var dateAdded: String?

    // Cache duration, since it needs to load the AudioPlayer to get duration, which is an expensive operation.
    private var duration: TimeInterval?
    
    private var fileURLAudioManager: AVFileURLAudio

    public init (playableKey: PlayableKey, folderPlaylist: FolderPlaylist, fileURL: URL, playlistDb: PlaylistDb?) {
        self.folderPlaylist = folderPlaylist
        self.fileURL = fileURL
#if os(iOS)
        self.fileURLAudioManager = AVAudioFileManager (fileURL: fileURL)
#elseif os(macOS)
        self.fileURLAudioManager = AVAudioPlayerManager (fileURL: fileURL)
#endif
        
        super.init (playableKey: playableKey, playlistDb: playlistDb)
        
        loadMetadata ()
    }
    
#if os(iOS)
    private func getRawUIImage () -> UIImage? {
        guard let metadata = metadata else { return nil }
        return metadata.image
    }
    
    override public func getUIImage () -> UIImage? {
        return getRawUIImage () ?? PlayableItem.getDefaultUIImage ()
    }
#endif
    
    override public func getImage () -> Image {
#if os(iOS)
        guard let uiImage = self.getRawUIImage () else { return PlayableItem.getDefaultImage () }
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

    
    public override func getDateAdded () -> String? {
        if self.dateAdded == nil {
            if let playlistDb {
                do {
                    self.dateAdded = try playlistDb.getLocalPlayableDateAdded (playableKey: self.playableKey)
                } catch {
                    AppLog.error ("Could not get FileURLPlayableItem date added: \(error)")
                }
            }
        }
        
        return self.dateAdded
    }
    
    
    // Input time format is ISO 8601 string format, such as "2024-10-03T12:34:56Z"
    public override func set (dateAdded: String?) {
        self.dateAdded = dateAdded
    }

    override public func getProperty (property: PlayableProperty, getOriginal: Bool = false, forDisplay: Bool = false) -> String? {
        if property == .DateAdded {
            if let createTime = self.getDateAdded () {
                if forDisplay {
                    return createTime.condensedDateString ()
                } else {
                    return createTime
                }
            }
        }
        
        if !getOriginal { // Means that getting the override property value is allowed
            if let value = getOverrideProperty (property: property) {
                return value
            }
        }
        
        if let value = getMetadataProperty (property: property) {
            return value
        } else {
            return super.getProperty (property: property, getOriginal: getOriginal, forDisplay: forDisplay)
        }
    }
    
    override func supportsOverride (property: PlayableProperty) -> Bool {
        property.category == .Tag
    }
    
    public func loadMetadata () {
        if self.metadata != nil { return }
        
        guard let url = self.url else {
            AppLog.info ("URL for Metadata fail")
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
            AppLog.info ("No metadataformat for \(self.playableKey.primaryID)")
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
                AppLog.error ("Unsupported metadataformat \(format) for \(self.playableKey.primaryID)")
            }
            if formatFound { break }
        }
        
        if !formatFound {
            AppLog.error ("Did not find a recognized metadataformat \(self.playableKey.primaryID)")
            return
        }
        
#if os(iOS) || os(macOS)
        // let assetMetadata = try await asset.load (.metadata)
        let assetMetadata = asset.metadata
#endif
        
        for item in assetMetadata {
            guard let identifier = item.identifier else {
                AppLog.error ("Cannot get identifier")
                continue
            }
            
#if os(iOS) || os(macOS)
            // let value = try await item.load (.value)
            let value = item.value
#endif
            // Load image data, if identifier is of type image
            if metadataFormat == MetadataFormat.mp3 && identifier.rawValue == "id3/APIC" {
                guard let imageData = value as? Data else {
                    AppLog.error ("Cannot extract image from metadata")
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

    private func printMetadata () {
        guard let metadata = self.metadata else {
            AppLog.info ("MetadataDict not loaded for item \(self.playableKey.primaryID)")
            return
        }
            
        metadata.printData ()
    }
    
    override public func prepareToPlay (playContext: PlayContext) -> Bool {
        do {
            try fileURLAudioManager.prepareToPlay (playContext: playContext)
            return true
        } catch {
            return false
        }
    }
    
    override public func play (playContext: PlayContext, userInitiated: Bool, audioSettings: AudioSettings? = nil) {
        fileURLAudioManager.play (playContext: playContext, audioSettings: audioSettings)
    }
    
    override public func playAt (playContext: PlayContext, atTime: Double, audioSettings: AudioSettings? = nil) {
        fileURLAudioManager.playAt (playContext: playContext, atTime: atTime, audioSettings: audioSettings)
    }
    
    override public func isPlaying (playContext: PlayContext) -> Bool {
        return fileURLAudioManager.isPlaying (playContext: playContext)
    }
    
    override public func pause (playContext: PlayContext, userInitiated: Bool) {
        fileURLAudioManager.pause (playContext: playContext, userInitiated: userInitiated)
    }
    
    override public func stop (playContext: PlayContext) {
        fileURLAudioManager.stop (playContext: playContext)
    }
    
    override public func getDuration () -> TimeInterval {
        if let duration = self.duration {
            return duration.isFinite ? duration : 0
        }

        // For duration, we do not use self.audioPlayerManager. Instead we create a temp audio player, get & cache the duration.
        // After getting the duration, we release the tmpAudioPlayer object. We need to do this, since only a limited
        // number of audioPlayer objects may be simultaneously in existence.
        guard let url = self.url,
              let tmpAudioPlayer = AVAudioPlayerManager.createAVAudioPlayer(fileURL: url) else {
            return 0
        }

        let duration = tmpAudioPlayer.duration
        guard duration.isFinite else {
            print("⚠️ Invalid audio duration:", duration, "URL:", url)
            return 0
        }

        self.duration = duration
        return duration
    }
    
    override public func getCurrentTime (playContext: PlayContext) -> TimeInterval {
        return fileURLAudioManager.getCurrentTime (playContext: playContext)
    }
}
