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
    case Composer = "composer"
    case Genre = "genre"
    case Language = "language"
    case Title = "title"
    case Track = "track"
    case Year = "year"
    
    static func getAll () -> [PlayableProperty] {
        return [.Album, .Artist, .Composer, .Genre, .Language, .Title, .Track, .Year]
    }
}

