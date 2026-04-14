//
//  Constants.swift
//  Playlist
//
//  Created by Deepak Malkan on 3/15/26.
//

public let ALL_PLAYLIST_ID = Int64(-2)
public let NIL_PLAYLIST_ID = Int64(-1)

public let STATIC_PLAYLIST_DESCRIPTION = "Handpicked Playlist"
public let DYNAMIC_PLAYLIST_DESCRIPTION = "Smart Playlist"
public let AUTO_GENERATED_PLAYLIST_DESCRIPTION = "Auto Generated Playlist"
public let APPLE_MUSIC_PLAYLIST_DESCRIPTION = "External Apple Music Playlist"

public let ALL_PLAYLIST_NAME = "All"
public let ALL_PLAYLIST_DESCRIPTION = "All Songs"
public let ALL_LIBRARY_PLAYLIST_NAME = "All"
public let ALL_LIBRARY_PLAYLIST_DESCRIPTION = "All Songs in User Library"
public let ALL_SHARED_PLAYLIST_NAME = "Shared"
public let ALL_SHARED_PLAYLIST_DESCRIPTION = "All Songs shared with User"
public let ALL_EMBEDDED_PLAYLIST_NAME = "All"
public let ALL_EMBEDDED_PLAYLIST_DESCRIPTION = "All Songs Embedded in App"

public let APPLE_MUSIC_ITEM_TYPE = "Apple Music"
public let USER_ITEM_TYPE = "User"
public let LOCAL_ITEM_TYPE = "Local"

public let DEBOUNCE_INTERVAL = 0.3

// Common audio extensions
public let SUPPORTED_AUDIO_EXTENSIONS: Set<String> = [
    // Natively supported by AVFoundation
    "mp3", "m4a", "aac", "wav", "aif", "aiff", "caf"
    ]

