//
//  Errors.swift
//  my-music-app
//
//  Created by Deepak Malkan on 10/9/24.
//

public enum CodeError: Error {
    case NotImplemented(String)
}

public enum ErrorPlaylist: Error {
    case RenameError(String)
    case CreateError(String)
    case DeleteError(String)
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

public enum ErrorSetProperty: Error {
    case InvalidProperty (String)
}

public enum ErrorFolderPlaylist: Error {
    case ExportError(String)
    case ImportError(String)
    case DeleteError(String)
}

public enum ErrorAction: Error {
    case PerformError(String)
    case PerformAsyncError(String)
}

public enum ErrorAVAudioFilePrepare: Error {
    case AudioFileFailure(String)
    case CannotInterruptOthers(String)
    case AudioEngineFailureUnknown(String)
}
