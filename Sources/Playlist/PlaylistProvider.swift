//
//  PlaylistData.swift
//  my-music-app
//
//  Created by Deepak Malkan on 10/3/24.
//

import Foundation
import MediaPlayer
import SetExpression
import MyUtilLib

@available(macOS 10.15, *)
@available(iOS 13.0, *)
@available(iOS 15.0, *)
class PlaylistProvider: ObservableObject {
    // static let singleton = PlaylistProvider ()
    
    var allPlaylist: StaticPlaylist?
    private var playlistDict = [String: Playlist] ()
    
    init (allPlaylist: StaticPlaylist) {
        self.allPlaylist = allPlaylist
    }
    
    /*
    static func get () -> PlaylistProvider {
        return singleton
    }
     */
    
/*
    static func setupAllPlaylist () {
    #if targetEnvironment(simulator)
            print ("Simulator Resource Bundle")
            allPlaylist = extractMusicItemsFromSimulatorResourceBundle ()
    #else
            print ("User Library")
            allPlaylist = extractMusicItemsFromUserLibrary ()
    #endif
        singleton.playlistDict[allPlaylist!.name] = allPlaylist!
        }
 */
    
    func addPlaylist (playlist: Playlist) throws {
        if playlistDict[caseInsensitive: playlist.name] != nil {
            throw ErrorPlaylistCreate.AlreadyExists ("Playlist \(playlist.name) already exists")
        }
        
        playlistDict[playlist.name] = playlist
        
        objectWillChange.send ()
    }
    
    func removePlaylist (playlist: Playlist?) {
        guard let playlist = playlist else { return }
        playlistDict.removeValue (forKey: playlist.name)
    }
    
    func getPlaylists (filterText: String) -> [Playlist] {
        var allPlaylists = [Playlist] ()
        
        for playlist in playlistDict.values {
            playlist.selectionId = nil
            allPlaylists.append (playlist)
        }
        
        let processor = SetExpressionProcessor (inputExpression: filterText)
        let filterPlaylists = allPlaylists.filter {
            let (result, _) = try! processor.evaluate(setElement: $0)
            return result
        }
        
        var selectionId = 0
        for playlist in filterPlaylists {
            playlist.selectionId = selectionId
            selectionId += 1
        }
        
        return filterPlaylists
    }
    
    func getPlaylist (selectionId: Int) -> Playlist? {
        for playlist in playlistDict.values {
            if playlist.selectionId != nil {
                if playlist.selectionId == selectionId {
                    return playlist
                }
            }
        }
        return nil
    }
}

@available(macOS 10.15, *)
@available(iOS 15.0, *)
public func extractMusicItemsFromSimulatorResourceBundle () -> StaticPlaylist? {
    let path = Bundle.main.resourcePath
    return extractMusicItemsFromPath (path: path)
}
    
@available(macOS 10.15, *)
@available(iOS 15.0, *)
public func extractMusicItemsFromPath (path: String?) -> StaticPlaylist? {
    guard let path = path else { return nil }
    
    let suffixList = ["m4a", "mp3"]
    var playableList = [Playable] ()
    
    do {
        let pathURL = URL (fileURLWithPath: path)
        let fileManager = FileManager.default
        if let enumerator = fileManager.enumerator (at: pathURL,
            includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles, .skipsPackageDescendants]) {
            var id = 0
            for case let fileURL as URL in enumerator {
                let fileString = fileURL.absoluteString
                do {
                    let fileAttributes = try fileURL.resourceValues (forKeys:[.isRegularFileKey])
                    if fileAttributes.isRegularFile! {
                        for suffix in suffixList {
                            if (fileString.hasSuffix (suffix)) {
                                let name = (fileString as NSString).deletingPathExtension
                                let playableItem = FileURLPlayableItem (id:id, name:name, fileURL: fileURL)
                                let playable = Playable (playableItem: playableItem)
                                playableList.append (playable)
                                id += 1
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
    
    return StaticPlaylist (name: "All", isReadOnly: true, playables: playableList)
}

/*
@available(iOS 15, *)
public func extractMusicItemsFromUserLibrary () -> StaticPlaylist? {
        var playableList = [Playable] ()
        
        // let songs = MPMediaQuery.songs ()
        let songs = MPMediaQuery ()
        // A collection of MPMediaItem instances (https://developer.apple.com/documentation/mediaplayer/mpmediaitem)
        let items = songs.items
        
        if items == nil {
            print ("No songs founds on device")
            return StaticPlaylist (name: "All", isReadOnly: true, playables: playableList)

        }

        var id = 0
        for item in items! {
            let mediaType = item.mediaType
            if (mediaType != MPMediaType.music) { // Can use anyAudio too .. for later when we support podcasts, etc.
                continue
            }
            
            let name = item.title
            let userLibraryPlayableItem = UserLibraryPlayableItem (id:id, name:name!, mediaItem: item)
            let playable = Playable (playableItem: userLibraryPlayableItem)
            playableList.append (playable)
            id += 1
        }
        return StaticPlaylist (name: "All", isReadOnly: true, playables: playableList)
    }
 */

