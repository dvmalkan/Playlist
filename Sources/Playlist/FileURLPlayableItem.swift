//
//  MusicFile.swift
//  my-music-app
//
//  Created by Deepak Malkan on 9/3/24.
//

import Foundation
import AVKit

/// A PlayableItem that represents music files with a URL (such as a file embedded in the application target's resource bundle).
/// It is currently used to test the Music Player in the simulator.
public class FileURLPlayableItem: PlayableItem {
    var fileURL: URL
    
    private var audioPlayer: AVAudioPlayer?
    private var audioPlayerHandler: AudioPlayerHandler?
    private var duration: TimeInterval?

    public init (name: String, fileURL: URL) {
        self.fileURL = fileURL
        super.init (name: name)
    }
    
    override var url: URL? {
        return fileURL
    }
    
    private func getAudioPlayer () -> AVAudioPlayer? {
        do {
            let player = try AVAudioPlayer (contentsOf: fileURL)
            return player
        } catch {
            print ("Cannot create Audio player")
            return nil
        }
    }
    
    func registerHandler (audioPlayerHandler: AudioPlayerHandler) {
        if self.audioPlayer == nil {
            return
        }
        
        self.audioPlayer!.delegate = audioPlayerHandler
    }
    
    override public func play () {
        if self.audioPlayer == nil {
            guard let audioPlayer = getAudioPlayer () else {
                debugPrint("Cannot get Audio Player")
                return
            }
            self.audioPlayer = audioPlayer
            self.audioPlayerHandler = AudioPlayerHandler (audioPlayable: self)
            
            audioPlayer.prepareToPlay ()
        }
        self.audioPlayer!.play ()
    }
    
    override public func playAt (atTime: Double) {
        if self.audioPlayer != nil {
            self.audioPlayer!.currentTime = atTime
        }
    }
    
    override public func isPlaying() -> Bool {
        return self.audioPlayer != nil && self.audioPlayer!.isPlaying
    }
    
    override public func pause () {
        if self.audioPlayer != nil {
            self.audioPlayer!.pause ()
        }
    }
    
    override public func stop () {
        if self.audioPlayer != nil {
            self.audioPlayer!.stop ()
            
            // On stopping,discard the audioPlayer. This ensures that audioplayer objects do not proliferate.
            // If the Playable is played again, then a new audioplayer object is created.
            self.audioPlayer!.delegate = nil
            self.audioPlayer = nil
        }
    }
    
    override public func getDuration () -> TimeInterval {
        if self.duration == nil {
            // For duration, we do not use self.audioPlayer. Instead we create a temp audio player, get & cache the duration.
            // After getting the duration, we release the tmpAudioPlayer object. We need to do this, since only a limited
            // number of audioPlayer objects may be simultaneously in existence.
            guard let tmpAudioPlayer = getAudioPlayer () else {
                return 0
            }
            self.duration = tmpAudioPlayer.duration
        }
        
        return self.duration!
    }
    
    override public func getCurrentTime () -> TimeInterval {
        if self.audioPlayer != nil {
            return self.audioPlayer!.currentTime
        }
        return 0
    }
    
}

@available(macOS 10.15, *)
private func extractMusicItemsFromPath (path: String) -> StaticPlaylist {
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
                                let rawName = ((fileString as NSString).lastPathComponent as NSString).deletingPathExtension
                                let name = rawName.replacingOccurrences (of: "%20", with: " ")
                                                                           
                                let playableItem = FileURLPlayableItem (name:name, fileURL: fileURL)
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
    
    return StaticPlaylist (name: ALL_PLAYLIST_NAME, isReadOnly: true, playables: playableList)
}

@available(iOS 15, *)
public func loadAllFileURLPlaylistFromPath (path: String) -> StaticPlaylist {
    let allPlaylist = extractMusicItemsFromPath (path: path)
    allPlaylist.loadMetadata ()
    
    return allPlaylist
}


 
