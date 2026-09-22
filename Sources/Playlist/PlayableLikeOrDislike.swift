//
//  LikeOrDislike.swift
//  Playlist
//
//  Created by Deepak Malkan on 1/29/25.
//

import Foundation

/// PlayableLikeOrDislike is used to persist in the db. It is stored as an Int value.
///  It is presented in the user interface in two ways.
///  (1) as two separate toggle buttons - Like toggle button and Dislike toggle button.
///     Not liking a playable doesn't mean disliking it & vice-versa.
///     But liking a playable means one cannot dislike it & vice-versa.
///     Essentially the combination of like & dislike is a 3-state flag. The following combinations are valid:
///     None - (0) like = false, dislike = false. This represents the normal or default state,
///     Like - (1) like = true, dislike = false,
///     Dislike - (2) like = false, dislike = true.
///     The following combination is invalid - (3) like = true and dislike = true. It is not possible to both like and dislike a playable at the same time.
///  (2) as a single picker/drop-down that consists of three values - None, Like, Dislike
///     This form is available as an general purpose string based enum, declared in PlayableProperty.swift
public enum PlayableLikeOrDislike: Int {
    case None = 0
    case Like
    case Dislike
    
    public static func getStringValues () -> [String] {
        return ["none", "like", "dislike"]
    }
    
    public static func getDisplayStringValues () -> [String] {
        return ["None", "Like", "Dislike"]
    }
    public static func fromString (value: String) -> PlayableLikeOrDislike {
        switch value {
        case "none":
            return .None
        case "like":
            return .Like
        case "dislike":
            return .Dislike
        default:
            return .None
        }
    }
    
    public func getStringValue () -> String {
        return PlayableLikeOrDislike.getStringValues () [self.rawValue]
    }
    
    public func getDisplayStringValue () -> String {
        return PlayableLikeOrDislike.getDisplayStringValues () [self.rawValue]
    }
}
