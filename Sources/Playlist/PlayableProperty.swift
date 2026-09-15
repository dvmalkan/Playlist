//
//  PlayableProperty.swift
//  my-music-app
//
//  Created by Deepak Malkan on 9/25/24.
//

import SetExpression

// MARK: - Playable Property
/// PlayableProperty is a enumeration of common properties.
/// There are multiple different ways to get the list of properties depending on the context.
/// For one, it is a CaseIterable. getAll can be combined with a few filters such as isSessionEditable, isUserEditable.
/// Then further there are methods to a targeted list of properties, such as those can be used in a SetExpression, etc. There are separate methods for each.
public enum PlayableProperty: String, CaseIterable {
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
    
    public var type: PlayablePropertyType {
        switch self {
        case .Album, .Artist, .AlbumArtist, .Composer, .Genre, .UserSource, .Language, .Name, .Title:
            return .Text
        case .Dislike, .Like:
            return .Boolean
        case .PlayCount, .Track, .Year, .DiscCount, .DiscNumber:
            return .Integer
        case .CreateTime:
            return .Date
        }
    }
    
    public var category: PlayablePropertyCategory {
        switch self {
        case .Album, .Artist, .AlbumArtist, .Composer, .Genre, .UserSource, .Language, .Name, .Title, .Track, .Year, .DiscCount, .DiscNumber:
            return .Tag
        case .Dislike, .Like:
            return .AppUserManaged
        case .PlayCount, .CreateTime:
            return .AppComputed
        }
    }

    public var displayName: String {
        switch self {
        case .Album:
            return "Album"
        case .Artist:
            return "Artist"
        case .AlbumArtist:
            return "Album Artist"
        case .Composer:
            return "Composer"
        case .Dislike:
            return "Dislike"
        case .Genre:
            return "Genre"
        case .Language:
            return "Language"
        case .Like:
            return "Like"
        case .Title:
            return "Title"
        case .Track:
            return "Track"
        case .Year:
            return "Year"
        case .DiscCount:
            return "Disc Count"
        case .DiscNumber:
            return "Disc Number"
        default:
            return rawValue
        }
    }
    
    /// Returns a list of properties that can be edited.
    ///
    /// A property is considered editable if it can be changed by the user.
    /// For example, .Album` can be changed on a `Playable` by the user.
    ///
    /// The order of the properties in the returned array represents the order by which the properties will be presented in the Tag Editor.
    ///
    /// .PlayCount is not listed as editable. This is maintained/changed by the app. The user has no control over this property, except by playing the song.
    public static func getAllEditable () -> [PlayableProperty] {
        return [.Title, .Album, .Composer, .Artist, .AlbumArtist, .Genre, .Year, .Like, .Dislike, .Language, .Track]
    }
    
    /// Check if property can be edited.
    public func isEditable () -> Bool {
        return PlayableProperty.getAllEditable().contains (self)
    }
    
    /// Check if property can be multi-edited in the Tag Editor. This case occurs if the user selects >1 Playable to edit. Not all properties can be then edited by the user to the same value.
    public func canBeMultiEdited () -> Bool {
        switch self {
        case .Title:
            return false
        default:
            return isEditable ()
        }
    }
    
    /// Returns all `PlayableProperty` values that can be matched against a simple `"value"` expression.
    static func getAllForSetExpression () -> [PlayableProperty] {
        return [.Album, .Composer, .Artist, .AlbumArtist, .Genre, .Year, .Name, .UserSource, .Language, .Title, .Track]
    }
    
    /// Returns all `PlayableProperty` values that can be matched against a range expression.
    static func getAllForRangeExpression () -> [PlayableProperty] {
        return [.Year, .PlayCount]
    }
    
    /// Returns all `PlayableProperty` values that can be matched against a `propertyName:value` expression.
    static func getAllForPropertySetExpression () -> [PlayableProperty] {
        return [.Album, .Composer, .Artist, .AlbumArtist, .Genre, .Year, .Name, .PlayCount, .Like, .Dislike, .UserSource, .Language, .Title, .Track, .DiscCount, .DiscNumber]
    }
    
    func getSetExpressionPropertyType () -> SetExpressionPropertyType {
        switch type
        {
        case .Text:
            return .Text
        case .Integer:
            return .Integer
        case .Boolean:
            return .Boolean
        case .Date:
            return .Date
        }
    }
    
    /// Returns property definitions for properties supported by property set expressions.
    ///
    /// This should stay aligned with `getAllForPropertySetExpression()`.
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
} // PlayableProperty

// MARK: - Playable Property Type
public enum PlayablePropertyType {
    case Text
    case Integer
    case Boolean
    case Date
}

// MARK: - Playable Property Category
public enum PlayablePropertyCategory {
    case Tag            // Expected come from the music file
    case AppUserManaged // Created and owned by the App, but can be modified by the user (such as Like/Dislike)
    case AppComputed    // Created, owned and computed by the App. Cannot be modified by the user (such as PlayCount)
}
