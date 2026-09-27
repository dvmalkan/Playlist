//
//  OverrideMetadata.swift
//  Playlist
//
//  Created by Deepak Malkan on 9/22/26.
//

import Foundation
import MyUtilLib

@available(iOS 16.0, *)
final class OverrideMetadata {
    private var metadataDict: [String: String] = [:]

    init () { }

    init (jsonString: String) {
        guard let data = jsonString.data (using: .utf8),
              let json = try? JSONSerialization.jsonObject (with: data),
              let dictionary = json as? [String: String]
        else {
            return
        }

        metadataDict = dictionary
    }

    func set (forKey key: String, value: String?) {
        if let value {
            metadataDict[key] = value
        } else {
            metadataDict.removeValue (forKey: key)
        }
    }

    func getValue (forKey key: String) -> String? {
        metadataDict[key]
    }
    
    func hasValue (forKey key: String) -> Bool {
        return metadataDict[key] != nil
    }

    var jsonString: String {
        guard let data = try? JSONSerialization.data (withJSONObject: metadataDict),
              let string = String (data: data, encoding: .utf8)
        else {
            return "{}"
        }

        return string
    }
}
