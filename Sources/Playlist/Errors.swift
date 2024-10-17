//
//  Errors.swift
//  my-music-app
//
//  Created by Deepak Malkan on 10/9/24.
//

public enum ErrorPlaylistCreate: Error {
    case AlreadyExists(String)
}

public enum ErrorPlaylistSQLite: Error {
    case CannotOpenOrCreateDb(String)
    case CannotPrepareStatement(String)
    case CannotCreateTable(String)
    case CannotBindText(String)
}
