//
//  PlayableProperty.swift
//  my-music-app
//
//  Created by Deepak Malkan on 9/25/24.
//

/// List of commonly properties
public enum PlayableProperty: String {
    case Album = "album"
    case Artist = "artist"
    case AlbumArtist = "albumartist"
    case Composer = "composer"
    case Genre = "genre"
    case ItemType = "itemtype"
    case Language = "language"
    case Name = "name"
    case Title = "title"
    case Track = "track"
    case Year = "year"

    static func getAll () -> [PlayableProperty] {
        return [.Album, .Artist, .AlbumArtist, .Composer, .Genre, .ItemType, .Language, .Name, .Title, .Track, .Year]
    }
    
    static func getAllForSetExpression () -> [PlayableProperty] {
        return [.Album, .Composer, .Artist, .AlbumArtist, .Genre, .Year, .Name, .ItemType, .Language, .Title, .Track]
    }
}

