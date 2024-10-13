//
//  MusicFile.swift
//  my-music-app
//
//  Created by Deepak Malkan on 9/3/24.
//

import Foundation
import AVKit

/// A PlayableItem that represents music files embedded in the application target's resource bundle.
/// It is mainly used to test the Music Player in the simulator.
@available(macOS 10.15, *)
@available(iOS 15, *)
class FileURLPlayableItem: PlayableItem {
    var fileURL: URL
    
    override var url: URL? {
        return fileURL
    }
    
    init (id: Int, name: String, fileURL: URL) {
        self.fileURL = fileURL
        super.init (id: id, name: name)
    }
}
 
