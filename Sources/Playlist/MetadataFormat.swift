//
//  MetadataFormat.swift
//  my-music-app
//
//  Created by Deepak Malkan on 9/28/24.
//

public struct TagIdData {
    let property: PlayableProperty
    let tagId: String
    
    public init (property: PlayableProperty, tagId: String) {
        self.property = property
        self.tagId = tagId
    }
}
    
public enum MetadataFormat {
    case mp3
    case mp4
    
    /// Mapping of commonly used properties to mp3 (id3_2) tags
    private static func getPlayablePropertyMp3TagIdDict () -> [PlayableProperty: TagIdData] {
        return [
            PlayableProperty.Album: TagIdData (property: .Album, tagId: "id3/TALB"),
            PlayableProperty.Artist: TagIdData (property: .Artist, tagId: "id3/TPE1"),
            PlayableProperty.Composer: TagIdData (property: .Composer, tagId: "id3/TCOM"),
            PlayableProperty.Genre: TagIdData (property: .Genre, tagId: "id3/TCON"),
            PlayableProperty.Language: TagIdData (property: .Language, tagId: "id3/TLAN"),
            PlayableProperty.Title: TagIdData (property: .Title, tagId: "id3/TIT2"),
            PlayableProperty.Track: TagIdData (property: .Track, tagId: "id3/TRCK"),
            PlayableProperty.Year: TagIdData (property: .Year, tagId: "id3/TYER"),
        ]
    }

    /// Mapping of commonly used properties to mp4 (itsk) tags. Sourced from: https://getmusicbee.com/forum/index.php?topic=39759.0
    private static func getPlayablePropertyMp4TagIdDict () -> [PlayableProperty: TagIdData] {
        return [
            PlayableProperty.Album: TagIdData (property: .Album, tagId: "itsk/%A9alb"),
            PlayableProperty.Artist: TagIdData (property: .Artist, tagId: "itsk/%A9ART"),
            PlayableProperty.Composer: TagIdData (property: .Composer, tagId: "itsk/%A9wrt"),
            PlayableProperty.Genre: TagIdData (property: .Genre, tagId: "itsk/%A9gen"),
            PlayableProperty.Language: TagIdData (property: .Language, tagId: "itsk/aArt"), // ???
            PlayableProperty.Title: TagIdData (property: .Title, tagId: "itsk/%A9nam"),
            PlayableProperty.Track: TagIdData (property: .Track, tagId: "itsk/trkn"),
            PlayableProperty.Year: TagIdData (property: .Year, tagId: "itsk/%A9day")
        ]
    }
    
    /// Mapping of commonly used properties to its respective tagIds depending on type
    public static func getPlayablePropertyTagIdDict (format: MetadataFormat) -> [PlayableProperty: TagIdData]? {
        switch format {
        case .mp3:
            return getPlayablePropertyMp3TagIdDict ()
        case .mp4:
            return getPlayablePropertyMp4TagIdDict ()
        }
    }
    
    // A Dictionary keyed on tagId
    private static func getTagIdDict (tagDict: [PlayableProperty: TagIdData]) -> [String: TagIdData] {
        var tagIdDict = [String: TagIdData] ()
        
        for (_, tagIdData) in tagDict {
            tagIdDict[tagIdData.tagId] = tagIdData
        }
        
        return tagIdDict
    }
    
    public static func getTagIdDict (format: MetadataFormat) -> [String: TagIdData]? {
        switch format {
        case .mp3:
            return getTagIdDict (tagDict: getPlayablePropertyMp3TagIdDict())
        case .mp4:
            return getTagIdDict (tagDict: getPlayablePropertyMp4TagIdDict())
        }
    }
}
