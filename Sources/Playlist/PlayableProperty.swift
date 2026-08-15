//
//  PlayableProperty.swift
//  my-music-app
//
//  Created by Deepak Malkan on 9/25/24.
//

import SetExpression

/// List of common properties
public enum PlayableProperty: String {
    case Album = "album"
    case Artist = "artist"
    case AlbumArtist = "albumartist"
    case Composer = "composer"
    case Dislike = "dislike"
    case Genre = "genre"
    case UserSource = "usersource"
    case Language = "language"
    case Like = "like"
    case Name = "name"
    case PlayCount = "playCount"
    case Title = "title"
    case Track = "track"
    case Year = "year"
    case DiscCount = "discCount"
    case DiscNumber = "discNumber"
    case CreateTime = "createTime"

    
    // Returns true if the property can be edited within a run of the music player.
    // A property is considered editable if it can be changed by the user. For example .Like can be set on a Playable by the user.
    // A property is also considered editable if it is changed by the App. For example .PlayCount is updated when a Playable is played completely by the user.
    func isSessionEditable () -> Bool {
        return [.Like, .Dislike, .PlayCount].contains(self)
    }
    
    // Get all PlayableProperty's that can be matched against a simple "value" expression
    static func getAllForSetExpression () -> [PlayableProperty] {
        return [.Album, .Composer, .Artist, .AlbumArtist, .Genre, .Year, .Name, .UserSource, .Language, .Title, .Track]
    }
    
    // Get all PlayableProperty's that can be matched against a range
    static func getAllForRangeExpression () -> [PlayableProperty] {
        return [.Year, .PlayCount]
    }
    
    // Get all PlayableProperty's that can be matched against propertyname:value expression
    static func getAllForPropertySetExpression () -> [PlayableProperty] {
        return [.Album, .Composer, .Artist, .AlbumArtist, .Genre, .Year, .Name, .PlayCount, .Like, .Dislike, .UserSource, .Language, .Title, .Track, .DiscCount, .DiscNumber]
    }
    
    func getSetExpressionPropertyType () -> SetExpressionPropertyType {
        switch self {
        case .Album:
            return .Text
        case .Artist:
            return .Text
        case .AlbumArtist:
            return .Text
        case .Composer:
            return .Text
        case .Dislike:
            return .Boolean
        case .Genre:
            return .Text
        case .UserSource:
            return .Text
        case .Language:
            return .Text
        case .Like:
            return .Boolean
        case .Name:
            return .Text
        case .PlayCount:
            return .Integer
        case .Title:
            return .Text
        case .Track:
            return .Integer
        case .Year:
            return .Integer
        case .DiscCount:
            return .Integer
        case .DiscNumber:
            return .Integer
        case .CreateTime:
            return .Date
        }
    }
    
    // This should line up with the getAllForPropertySetExpression
    static func getPlayablePropertyDefinitions () -> [SetExpressionPropertyDefinition] {
        return [
            SetExpressionPropertyDefinition (name: PlayableProperty.Album.rawValue,       type: .Text),
            SetExpressionPropertyDefinition (name: PlayableProperty.Composer.rawValue,    type: .Text),
            SetExpressionPropertyDefinition (name: PlayableProperty.Artist.rawValue,      type: .Text),
            SetExpressionPropertyDefinition (name: PlayableProperty.AlbumArtist.rawValue, type: .Text),
            SetExpressionPropertyDefinition (name: PlayableProperty.Genre.rawValue,       type: .Text),
            SetExpressionPropertyDefinition (name: PlayableProperty.Year.rawValue,        type: .Integer),
            SetExpressionPropertyDefinition (name: PlayableProperty.Name.rawValue,        type: .Text),
            SetExpressionPropertyDefinition (name: PlayableProperty.PlayCount.rawValue,   type: .Integer),
            SetExpressionPropertyDefinition (name: PlayableProperty.Like.rawValue,        type: .Boolean),
            SetExpressionPropertyDefinition (name: PlayableProperty.Dislike.rawValue,     type: .Boolean),
            SetExpressionPropertyDefinition (name: PlayableProperty.UserSource.rawValue,  type: .Text),
            SetExpressionPropertyDefinition (name: PlayableProperty.Language.rawValue,    type: .Text),
            SetExpressionPropertyDefinition (name: PlayableProperty.Title.rawValue,       type: .Text),
            SetExpressionPropertyDefinition (name: PlayableProperty.Track.rawValue,       type: .Integer),
            SetExpressionPropertyDefinition (name: PlayableProperty.DiscCount.rawValue,   type: .Integer),
            SetExpressionPropertyDefinition (name: PlayableProperty.DiscNumber.rawValue,  type: .Integer),
    ]
    }
}

