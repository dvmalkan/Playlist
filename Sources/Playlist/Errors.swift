//
//  Errors.swift
//  my-music-app
//
//  Created by Deepak Malkan on 10/9/24.
//

public enum ErrorPlaylistRename: Error {
    case AlreadyExists(String)
    case DoesNotExist(String)
    case CannotRenamePlaylist(String)
}

public enum ErrorPlaylistCreate: Error {
    case AlreadyExists(String)
    case NullName(String)
    case InvalidBasePlaylist(String)
}

public enum ErrorGroupByModel: Error {
    case CannotSetCurrentGroupBy(String)
}

public enum ErrorPlaylistSQLite: Error {
    case CannotOpenOrCreateDb(String)
    case CannotPrepareStatement(String)
    case CannotBind(String)
    case CannotRunStatement(String)
    case InvalidPlaylistName(String)
    case InvalidPlaylistType(String)
    case InvalidFilterExpression(String)
    case InvalidPlayableKey(String)
}

public enum ErrorFolderPlaylist : Error {
    case ExportError(String)
    case ImportError(String)
    case DeleteError(String)
}

public enum ErrorAction : Error {
    case PerformError(String)
    case PerformAsyncError(String)
}
