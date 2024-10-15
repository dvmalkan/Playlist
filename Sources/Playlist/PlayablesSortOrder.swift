//
//  SortOrder.swift
//  my-music-app
//
//  Created by Deepak Malkan on 9/20/24.
//

import Foundation

public enum PlayableSortOrder: Int {
    case Ascending = 0
    case Descending
    case Shuffle
    
    public func getNext () -> PlayableSortOrder {
        switch self {
        case PlayableSortOrder.Ascending:
            return PlayableSortOrder.Descending
        case PlayableSortOrder.Descending:
            return PlayableSortOrder.Shuffle
        case PlayableSortOrder.Shuffle:
            return PlayableSortOrder.Ascending
        }
    }
    
    public func getDisplayImageName () -> String {
        switch self {
        case PlayableSortOrder.Ascending:
            return "arrowshape.down.circle.fill"
        case PlayableSortOrder.Descending:
            return "arrowshape.up.circle.fill"
        case PlayableSortOrder.Shuffle:
            return "shuffle.circle.fill"
        }
    }
}
