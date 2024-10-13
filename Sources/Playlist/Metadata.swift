//
//  Metadata.swift
//  my-music-app
//
//  Created by Deepak Malkan on 9/16/24.
//

import Foundation
import AVKit

/// Store of metadata extracted from the PlayableItem's url/file.
class Metadata {
    var metadataDict: [String:String]
#if os(iOS)
    var image: UIImage?
#elseif os(macOS)
    var image: NSImage?
#endif

#if os(iOS)
    init (metadataDict: [String:String], image: UIImage?) {
        self.metadataDict = metadataDict
        self.image = image
    }
#elseif os(macOS)
    init (metadataDict: [String:String], image: NSImage?) {
        self.metadataDict = metadataDict
        self.image = image
    }
#endif

    func getTag (tagId: String) -> String? {
        return metadataDict[tagId]
    }

    func printData () {
        print ("**** Printing data")
        for (identifier, value) in metadataDict {
            print("identifier: \(identifier) && value: \(value)")
        }
    }
}
