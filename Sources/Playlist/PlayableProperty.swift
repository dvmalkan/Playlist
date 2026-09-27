//
//  PlayableProperty.swift
//  my-music-app
//
//  Created by Deepak Malkan on 9/25/24.
//

import SetExpression

// MARK: - Playable Property

/// PlayableProperty is an enumeration of common properties.
///
/// There are multiple different ways to get the list of properties depending
/// on the context. For one, it is a CaseIterable. getAllEditable() can be
/// combined with filters such as isEditable().
///
/// Some properties, such as LikeDislike, are logical properties used by the
/// Tag Editor and may represent more than one underlying Playable property.
///
/// The rawValue is a persistent identifier for the property and must not be changed.
/// For such properties the rawValue is used as the JSON key in the override metadata.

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
    case LikeDislike = "likedislike"
    case PlayCount = "playCount"
    case Title = "title"
    case Track = "track"
    case Year = "year"
    case DiscCount = "discCount"
    case DiscNumber = "discNumber"
    case DateAdded = "dateAdded"
    
    /// The type of value represented by the property.
    public var type: PlayablePropertyType {
        switch self {
        case .Album, .Artist, .AlbumArtist, .Composer,
                .Genre, .UserSource, .Language, .Title:
            return .Text
        case .Dislike, .Like:
            return .Boolean
        case .LikeDislike:
            return .Enum
        case .PlayCount, .Track, .Year, .DiscCount, .DiscNumber:
            return .Integer
        case .DateAdded:
            return .Date
        }
    }
    
    /// The category of the property.
    public var category: PlayablePropertyCategory {
        switch self {
        case .Album, .Artist, .AlbumArtist, .Composer,
                .Genre, .UserSource, .Language, .Title,
                .Track, .Year, .DiscCount, .DiscNumber:
            return .Tag
        case .Dislike, .Like, .LikeDislike:
            return .AppUserManaged
        case .PlayCount, .DateAdded:
            return .AppComputed
        }
    }
    
    /// The display name used by the Tag Editor.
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
        case .LikeDislike:
            return "Like / Dislike"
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
    
    /// Returns the possible values for an enumeration property.
    ///
    /// An empty array is returned for properties that are not enumeration
    /// properties.
    public func getEnumValues () -> [String] {
        switch self {
        case .LikeDislike:
            return PlayableLikeOrDislike.getStringValues ()
        default:
            return []
        }
    }
    
    public func getEnumDisplayValue (value: String) -> String {
        switch self {
        case .LikeDislike:
            return PlayableLikeOrDislike.fromString (value: value).getDisplayStringValue ()
        default:
            return value
        }
    }
    
    /// Returns a list of properties that can be edited.
    ///
    /// A property is considered editable if it can be changed by the user.
    ///
    /// The order of the properties in the returned array represents the
    /// order in which they are presented in the Tag Editor.
    ///
    /// .PlayCount is not listed as editable. This is maintained/changed by
    /// the app. The user has no control over this property, except by
    /// playing the song.
    public static func getAllEditable () -> [PlayableProperty] {
        return [.Title, .Album, .Artist, .AlbumArtist, .Composer, .Genre, .Year, .LikeDislike, .Language, .Track]
    }
    
    /// Check if the property can be edited.
    public func isEditable () -> Bool {
        return PlayableProperty.getAllEditable ().contains (self)
    }
    
    /// Check if the property can be multi-edited in the Tag Editor.
    ///
    /// This case occurs if the user selects more than one Playable to edit.
    /// Not all properties can then be edited by the user to the same value.
    public func canBeMultiEdited () -> Bool {
        switch self {
        case .Title:
            // There is no particular reason why a .Title cannot be multi-edited. But we force to edit it one at a time.
            // It is more of a GUI thing, as it stops the user from changing the title of a host of songs to the same one in
            // a single interaction.
            return false
        default:
            return isEditable ()
        }
    }
    
    /// Returns a list of properties that can be matched against a simple
    /// `"value"` expression.
    static func getAllForSetExpression () -> [PlayableProperty] {
        
        return [.Album, .Composer, .Artist, .AlbumArtist, .Genre, .DateAdded, .Year, .UserSource, .Language, .Title, .Track]
    }
    
    /// Returns a list of properties that can be matched against a range expression.
    static func getAllForRangeExpression () -> [PlayableProperty] {
        return [.Year, .PlayCount, .DateAdded]
    }
    
    /// Returns a list of properties that can be matched against a propertyName:value` expression.
    static func getAllForPropertySetExpression () -> [PlayableProperty] {
        return [.Album, .Composer, .Artist, .AlbumArtist, .Genre, .DateAdded, .Year, .PlayCount, .Like, .Dislike, .UserSource, .Language, .Title, .Track, .DiscCount, .DiscNumber]
    }
    
    /// Returns the SetExpression property type for this property.
    func getSetExpressionPropertyType () -> SetExpressionPropertyType {
        switch type {
        case .Text:
            return .Text
        case .Integer:
            return .Integer
        case .Boolean:
            return .Boolean
        case .Date:
            return .Date
        case .Enum:
            // LikeDislike is a Tag Editor abstraction and is not supported
            // by SetExpression. Return .Text simply for compilation purposes, as there is no .Invalid type
            return .Text
        }
    }
    
    /// Returns property definitions for properties supported by property
    /// set expressions.
    ///
    /// This should stay aligned with getAllForPropertySetExpression().
    static func getPlayablePropertyDefinitions () -> [SetExpressionPropertyDefinition] {
        return [
            SetExpressionPropertyDefinition (name: PlayableProperty.Album.rawValue, type: .Text),
            SetExpressionPropertyDefinition (name: PlayableProperty.Composer.rawValue, type: .Text),
            SetExpressionPropertyDefinition (name: PlayableProperty.Artist.rawValue, type: .Text),
            SetExpressionPropertyDefinition (name: PlayableProperty.AlbumArtist.rawValue, type: .Text),
            SetExpressionPropertyDefinition (name: PlayableProperty.Genre.rawValue, type: .Text),
            SetExpressionPropertyDefinition (name: PlayableProperty.DateAdded.rawValue, type: .Date),
            SetExpressionPropertyDefinition (name: PlayableProperty.Year.rawValue, type: .Integer),
            SetExpressionPropertyDefinition (name: PlayableProperty.PlayCount.rawValue, type: .Integer),
            SetExpressionPropertyDefinition (name: PlayableProperty.Like.rawValue, type: .Boolean),
            SetExpressionPropertyDefinition (name: PlayableProperty.Dislike.rawValue, type: .Boolean),
            SetExpressionPropertyDefinition (name: PlayableProperty.UserSource.rawValue, type: .Text),
            SetExpressionPropertyDefinition (name: PlayableProperty.Language.rawValue, type: .Text),
            SetExpressionPropertyDefinition (name: PlayableProperty.Title.rawValue, type: .Text),
            SetExpressionPropertyDefinition (name: PlayableProperty.Track.rawValue, type: .Integer),
            SetExpressionPropertyDefinition (name: PlayableProperty.DiscCount.rawValue, type: .Integer),
            SetExpressionPropertyDefinition (name: PlayableProperty.DiscNumber.rawValue, type: .Integer)
        ]
    }
}

// MARK: - Playable Property Type

public enum PlayablePropertyType {
    case Text
    case Integer
    case Boolean
    case Enum
    case Date
}

// MARK: - Playable Property Category

public enum PlayablePropertyCategory {
    case Tag                  // Expected to come from the music file
    case AppUserManaged       // Created and owned by the App, but can be modified by the user
    case AppComputed          // Created, owned and computed by the App
}
