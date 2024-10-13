//
//  SortOrder.swift
//  my-music-app
//
//  Created by Deepak Malkan on 9/20/24.
//

import Foundation

enum SortOrder: Int {
    case Ascending = 0
    case Descending
    case Shuffle
    
    func getNext () -> SortOrder {
        switch self {
        case SortOrder.Ascending:
            return SortOrder.Descending
        case SortOrder.Descending:
            return SortOrder.Shuffle
        case SortOrder.Shuffle:
            return SortOrder.Ascending
        }
    }
    
    func getDisplayImageName () -> String {
        switch self {
        case SortOrder.Ascending:
            return "arrowshape.down.circle.fill"
        case SortOrder.Descending:
            return "arrowshape.up.circle.fill"
        case SortOrder.Shuffle:
            return "shuffle.circle.fill"
        }
        
    }
}
