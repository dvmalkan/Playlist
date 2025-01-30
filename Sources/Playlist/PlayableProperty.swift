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
    case Dislike = "dislike"
    case Genre = "genre"
    case ItemType = "itemtype"
    case Language = "language"
    case Like = "like"
    case Name = "name"
    case PlayCount = "playCount"
    case Title = "title"
    case Track = "track"
    case Year = "year"

    static func getAll () -> [PlayableProperty] {
        return [.Album, .Artist, .AlbumArtist, .Composer, .Dislike, .Genre, .ItemType, .Language, .Like, .Name, .PlayCount, .Title, .Track, .Year]
    }
    
    static func getAllForSetExpression () -> [PlayableProperty] {
        return [.Album, .Composer, .Artist, .AlbumArtist, .Genre, .Year, .Name, .PlayCount, .Like, .Dislike, .ItemType, .Language, .Title, .Track]
    }
}

