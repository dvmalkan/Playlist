//
//  FolderPlaylist.swift
//  Playlist
//
//  Created by Deepak Malkan on 3/16/26.
//

import SwiftUI
import MyUtilLib

public enum ExportPolicy: String, CaseIterable, Identifiable {
    case SkipExisting
    case ReplaceExisting
    case KeepBoth

    public var id: Self { self }

    private static let saveSettingsKey = "ExportPolicy"
    
    public static var current: ExportPolicy {
        get {
            guard let rawValue = UserDefaults.standard.string (forKey: saveSettingsKey) else { return .SkipExisting }
            
            let policy = ExportPolicy (rawValue: rawValue)
            return policy ?? .SkipExisting
        }
        
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: saveSettingsKey)
        }
    }

    public var title: String {
        switch self {
        case .SkipExisting:
            return "Skip Existing"
        case .ReplaceExisting:
            return "Replace Existing"
        case .KeepBoth:
            return "Keep Both"
        }
    }
    
    
}

fileprivate let DEFAULT_IMAGE_NAME = "arrow.up.right.square"

/// A FolderPlaylist is a non-persistent playlist that represents a Playlist created by loading music files in a Folder.o
/// By virtue of being non-persistent, it means it is not an user created playlist.
/// It is used to load all music files shared with the app. These music files are stored in a single folder managed by the app.
/// The user cannot delete a FolderPlaylist. Playables are added into it when a music file is shared with the app. The user has the ability to delete a Playable, in which case the physical
/// music file is also deleted.
/// We can consider the following future enhancements to Playables in a FolderPlaylist:
/// (1) Provide ways to add/edit properties. For now, properties need to be setup in the meta-data stored in the file.
/// (2) Provide an ability to point to a cloud folder (such as on iCloud, OneDrive) and sync with music files on the cloud folder.
@available(macOS 12.0, *)
@available(iOS 15.0, *)
public class FolderPlaylist: Playlist {
    
    // For a FolderPlaylist, 'url' represents the folder where the music files reside.
    private let url: URL
    
    // The playlistDb (if not nil) is used to register the attributes of individual playables of the Playlist in the Db.
    private var playlistDb: PlaylistDb?
    
    // Set this to true, if a music file was added or removed from the underlying folder.
    private var needsRefresh: Bool

    // Description is optional when initializing.
    public init (url: URL, playlistDb: PlaylistDb?, name: String, description: String = "") throws {
        self.url = url
        self.playlistDb = playlistDb
        self.needsRefresh = true
        try super.init (name: name, description: description, imageName: DEFAULT_IMAGE_NAME, isReadOnly: true, canBeRenamed: false, canBeDeleted: false, isLocal: true)
    }
    
    private func refreshIfNeeded () {
        if self.needsRefresh {
            
            // Completely rebuild self.playables
            self.playables = FolderPlaylist.buildPlayablesFromURL (folderURL: url, playlistDb: playlistDb)
            
            self.needsRefresh = false
        }
    }
    
    public override func getPlayables () -> [Playable]? {
        self.refreshIfNeeded ()
        return self.playables
    }
    
    public override func getPlayableFor (playableKey: PlayableKey) -> Playable? {
        self.refreshIfNeeded ()
        return super.getPlayableFor (playableKey: playableKey)
    }
    
    // Delete has the effect of deleting the music file associated with the Playable from the URL.
    // Also the appropriate db item is also removed.
    // Return true if delete is successful.
    @discardableResult
    public func delete (playableKey: PlayableKey, propagateChange: Bool = false) -> Bool {
        guard let playables = self.getPlayables () else { return false }
        guard let playable = getPlayableFor (playableKey: playableKey) else { return false }

        // The playable should be fileURLPlayableItem
        guard let fileURLPlayableItem = playable.playableItem as? FileURLPlayableItem else { return false }
        guard let index = playables.firstIndex (of: playable) else { return false }
        
        let fileURL = fileURLPlayableItem.fileURL // fileURL equals filename (no extension handling).
        do {
            try FileManager.default.removeItem (at: fileURL)
            
            // Update in-memory cache
            self.playables?.remove (at: index)
            
            if let playlistDb {
                do {
                    try playlistDb.deletePlayable (playableKey: playableKey)
                } catch {
                    // If delete from playlistDb fails, then do nothing
                }
            }
            
            self.updatePlayablesTimeStamp ()
            if propagateChange {
                NotificationCenter.default.post (name: .playlistChange, object: self)
                let folderPlaylistChangeStruct = FolderPlaylistChangeStruct (folderPlaylistID: self.id)
                NotificationCenter.default.post (name: .folderPlaylistChange, object: folderPlaylistChangeStruct)
            }
            
            return true
        } catch {
            AppLog.info ("Failed to delete shared music file at: \(fileURL). Error: \(error)")
            return false
        }
    }
    
    private static func baseFilePathName (for fileURL: URL, in folderURL: URL) -> String? {
        let filePath = fileURL.standardizedFileURL.path
        var folderPath = folderURL.standardizedFileURL.path

        if !folderPath.hasSuffix("/") {
            folderPath += "/"
        }

        guard filePath.hasPrefix (folderPath) else { return nil }

        return String (filePath.dropFirst (folderPath.count))
    }
    
    private static func buildPlayableFromURL (fileURL: URL, sourceFolderURL: URL, playlistDb: PlaylistDb?) -> Playable? {
        let fileString = fileURL.absoluteString
        do {
            let fileAttributes = try fileURL.resourceValues (forKeys:[.isRegularFileKey])
            if fileAttributes.isRegularFile! {
                for suffix in SUPPORTED_AUDIO_EXTENSIONS {
                    if (fileString.hasSuffix (suffix)) {
                        if let baseFilePathName = baseFilePathName (for: fileURL, in: sourceFolderURL) {
                            
                            let playableKey = PlayableKey (dbSource: .LOCAL_FOLDER, primaryID: baseFilePathName)
                            let playableItem = FileURLPlayableItem (playableKey:playableKey, fileURL: fileURL, playlistDb: playlistDb)
                            let playable = Playable (playableItem: playableItem)
                            return playable
                        }
                    }
                }
            }
        } catch {
            AppLog.error ("Error in building Playable from URL: \(fileURL), error = \(error)")
        }
        return nil
    }
    
    private static func buildPlayablesFromURL (folderURL: URL, playlistDb: PlaylistDb?) -> [Playable] {
        var playables = [Playable] ()
        
        do {
            let fileManager = FileManager.default
            if let enumerator = fileManager.enumerator (at: folderURL,
                includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles, .skipsPackageDescendants]) {
                for case let fileURL as URL in enumerator {
                    if let playable = buildPlayableFromURL (fileURL: fileURL, sourceFolderURL: folderURL, playlistDb: playlistDb) {
                        playables.append (playable)
                    }
                }
            }
        }
        
        return playables
    }
    
    // This append func is very specific to importURL. It is used to incrementally update self.playables.
    // The alternative to an incremental update is to set 'needsRefresh' to true.
    private func append (playable: Playable, copiedOver: Bool) {
        // guard let playable else { return }
        if self.playables == nil {
            self.playables = []
        }
        if copiedOver {
            // Remove a playable in self.playables with the same key
            let playableKey = playable.playableItem.playableKey
            var index = 0
            for currentPlayable in self.playables! {
                if currentPlayable.matchesKey (playableKey: playableKey) {
                    playables!.remove (at: index)
                    break
                }
                index += 1
            }
        } else { // if not copiedOver then a new playable is added. So updatePlayablesTimeStamp.
            self.updatePlayablesTimeStamp ()
        }
        
        self.playables!.append (playable)
    }

    // Import file represented by 'sourceURL' into folder of FolderPlaylist
    // Return destination URL, if import is successful, else nil.
    public func importAudioFile (sourceURL: URL, propagateChange: Bool = false) async throws {
        if let (importedURL, copiedOver) = try await sourceURL.copy (destinationFolderURL: self.url) {
            if let playable = FolderPlaylist.buildPlayableFromURL (fileURL: importedURL, sourceFolderURL: self.url, playlistDb: self.playlistDb) {
                do {
                    try playlistDb?.updateLocalPlayableCreateTime (playableKey: playable.playableItem.playableKey)
                }
                catch {
                    // If updateLocalPlayableCreateTime fails, do nothing. Do not throw error.
                    AppLog.error ("Update Create Time failed for Playable \(playable.playableItem.getTitle ())")
                }
                self.append (playable: playable, copiedOver: copiedOver)
            }
            
            // Raise two notifications - (1) a generic .playlistChange, (2) a .folderPlaylistChange with the newURL passed thru'.
            if propagateChange {
                NotificationCenter.default.post (name: .playlistChange, object: self)
                
                let playlistID = self.id
                await MainActor.run {
                    let folderPlaylistChangeStruct = FolderPlaylistChangeStruct (folderPlaylistID: playlistID, newURL: importedURL, copiedOver: copiedOver)
                    NotificationCenter.default.post (name: .folderPlaylistChange, object: folderPlaylistChangeStruct)
                }
            }
        }
    }
    
    private func uniqueDestinationURL (for originalURL: URL, fileManager: FileManager) -> URL {

        guard fileManager.fileExists (atPath: originalURL.path) else { return originalURL }

        let folder = originalURL.deletingLastPathComponent ()
        let baseName = originalURL.deletingPathExtension ().lastPathComponent
        let ext = originalURL.pathExtension

        var index = 2
        while true {
            let filename: String
            if ext.isEmpty {
                filename = "\(baseName) (\(index))"
            } else {
                filename = "\(baseName) (\(index)).\(ext)"
            }

            let candidate = folder.appendingPathComponent (filename)

            if !fileManager.fileExists (atPath: candidate.path) {
                return candidate
            }
            index += 1
        }
    }
    
    public func exportAudioFile (playableKey: PlayableKey, destinationFolder: URL, exportPolicy: ExportPolicy) throws {
        guard let playable = getPlayableFor (playableKey: playableKey) else { return }
        guard let sourceURL = playable.playableItem.url else { return }

        let fileManager = FileManager.default

        guard destinationFolder.startAccessingSecurityScopedResource () else {
            AppLog.error ("Failed to access destination Folder for export \(destinationFolder)")
            throw ErrorFolderPlaylist.ExportError ("Failed to access destination folder")
        }
        defer { destinationFolder.stopAccessingSecurityScopedResource () }

        var destinationURL = destinationFolder.appendingPathComponent (sourceURL.lastPathComponent)
        switch exportPolicy {
        case .ReplaceExisting:
            if fileManager.fileExists (atPath: destinationURL.path) {
                do {
                    try fileManager.removeItem (at: destinationURL)
                } catch {
                    AppLog.error ("Failed to remove existing file at \(destinationURL). System Error = \(error)")
                    throw ErrorFolderPlaylist.ExportError ("Failed to remove existing file")
                }
            }
            
        case .SkipExisting:
            if fileManager.fileExists (atPath: destinationURL.path) {
                AppLog.error ("File already exists. Cannot export file \(playable.playableItem.getTitle ()) to \(destinationURL)")
                throw ErrorFolderPlaylist.ExportError ("File already exists")
            }
            
        case .KeepBoth:
            destinationURL = uniqueDestinationURL (for: destinationURL, fileManager: fileManager)
        }
            
        do {
            try fileManager.copyItem (at: sourceURL, to: destinationURL)
        } catch {
            AppLog.error ("Failed to copy file \(playable.playableItem.getTitle ()) to \(destinationURL). System Error = \(error)")
            throw ErrorFolderPlaylist.ExportError ("Failed to copy file")
        }
    }
    
    public func playPreview (playable: Playable) {
        playable.prepareToPlay ()
        playable.play ()
        NotificationCenter.default.post (name: .previewPlayablePlay, object: playable)
    }
    
    public func stopPreview (playable: Playable) {
        playable.stop ()
        NotificationCenter.default.post (name: .previewPlayableStop, object: playable)
    }

} // FolderPlaylist

@available(macOS 12.0, *)
@available(iOS 15.0, *)
public struct FolderPlaylistChangeStruct {
    public let folderPlaylistID: UUID
    public let newURL: URL?
    public let copiedOver: Bool
    
    public init (folderPlaylistID: UUID, newURL: URL? = nil, copiedOver: Bool = false) {
        self.folderPlaylistID = folderPlaylistID
        self.newURL = newURL
        self.copiedOver = copiedOver
    }
}

public extension Notification.Name {
    static let folderPlaylistChange = Notification.Name ("folderPlaylistChange")
    static let previewPlayablePlay = Notification.Name ("previewPlayablePlay")
    static let previewPlayableStop = Notification.Name ("previewPlayableStop")
}

@available(macOS 12.0, *)
@available(iOS 15.0, *)
extension URL {
    
    // Copy file represented by 'sourceURL' into a folder represented by 'destinationFolderURL'.
    // Copy file represented by 'sourceURL' into a folder represented by 'destinationFolderURL'.
    // Different URL formats are:
    // | Scheme          | Example                                                        | Meaning                                         |
    // | --------------- | -------------------------------------------------------------- | ----------------------------------------------- |
    // | `file`          | `file:///Users/deepak/Music/song.mp3`                          | Local file                                      |
    // | `http`          | `http://example.com/song.mp3`                                  | Web resource (unencrypted)                      |
    // | `https`         | `https://example.com/song.mp3`                                 | Secure web resource                             |
    // | `ftp`           | `ftp://ftp.example.com/song.mp3`                               | FTP server (less common today)                  |
    // | `ftps`          | `ftps://...`                                                   | Secure FTP                                      |
    // | `sftp`          | `sftp://...`                                                   | SSH File Transfer (not handled by `URLSession`) |
    // | `mailto`        | `mailto:user@example.com`                                      | Email address                                   |
    // | `tel`           | `tel:+18005551234`                                             | Telephone number                                |
    // | `sms`           | `sms:+18005551234`                                             | SMS                                             |
    // | `data`          | `data:image/png;base64,...`                                    | Embedded data                                   |
    // | `blob`          | Browser-generated object URLs (not typically used in iOS apps) |                                                 |
    // | `itms-services` | Apple enterprise app installation                              |                                                 |
    // | Custom          | `yoplay://import?id=123`                                       | App-defined deep links                          |
    //
    // Currently we support only 'file', 'http' & 'https'.
    //
    // Return destination URL, if import is successful, else nil.
    // Also returns if the destination URL was copied over an existing file.
    func copy (destinationFolderURL: URL) async throws -> (URL,Bool)? {
        switch self.scheme?.lowercased () {
        case "file":
            return try self.copyFile (destinationFolderURL: destinationFolderURL)
        case "http", "https":
            return try await self.copyHttp (destinationFolderURL: destinationFolderURL)
        default:
            return nil
        }
    }
    
    private func copyFile (destinationFolderURL: URL) throws -> (URL, Bool)? {
        let destinationURL = destinationFolderURL.appendingPathComponent (self.lastPathComponent)
        let fileManager = FileManager.default
        
        guard self.startAccessingSecurityScopedResource () else {
            AppLog.error ("Failed to access destination Folder for import \(destinationFolderURL)")
            throw ErrorFolderPlaylist.ImportError ("Failed to access local Folder")
        }
        defer { self.stopAccessingSecurityScopedResource () }
        
        let copyOver = destinationURL.deleteFileIfExists ()
        
        // Copy the self file to the destinationURL file
        do {
            try fileManager.copyItem (at: self, to: destinationURL)
            
            AppLog.info ("Audio file \(self) successfully copied")
            return (destinationURL, copyOver)
        } catch {
            AppLog.error ("Error importing file: \(error.localizedDescription)")
            throw ErrorFolderPlaylist.ImportError ("Failed to import file")
        }
    }
    
    private func copyHttp (destinationFolderURL: URL) async throws -> (URL, Bool)? {
        do {
            let (tempURL, _) = try await URLSession.shared.download (from: self)
            let destinationURL = destinationFolderURL.appendingPathComponent (self.lastPathComponent)
            
            let fileManager = FileManager.default
            let copyOver = destinationURL.deleteFileIfExists ()
            
            // Move the tempURL file to the destinationURL file
            try fileManager.moveItem (at: tempURL, to: destinationURL)
            
            AppLog.info ("Audio file \(self) successfully copied")
            return (destinationURL, copyOver)
        } catch {
            AppLog.error ("Error importing URL: \(error.localizedDescription)")
            throw ErrorFolderPlaylist.ImportError ("Failed to import URL")
        }
    }
    
    // Delete file associated 'self', if it exists. Returns true if the file is deleted, else false.
    private func deleteFileIfExists () -> Bool {
        do {
            let fileManager = FileManager.default
            if fileManager.fileExists (atPath: self.path) {
                // Remove existing file if it exists
                try fileManager.removeItem (at: self)
                return true
            }
        } catch {
            // No existing file found or error removing existing file.
        }
        return false
    }
    
} // URL Extension

/*
@available(macOS 12.0, *)
@available(iOS 15.0, *)
public class PersistentFolderMusicPlaylist: FolderPlaylist {
    private var playlistDb: PlaylistDb
    
    // Initializer when loading from a database.
    init (playlistDb: PlaylistDb, key: String, description: String = "") throws {
        self.playlistDb = playlistDb
        try super.init (key: key, description: description)
    }

    // Initializer when creating a new FolderMusic playlist, which is then required to be saved to the database.
    init (playlistDb: PlaylistDb, key: String, name: String, description: String = "") throws {
        self.playlistDb = playlistDb
        try super.init (key: key, name: name, description: description)
        
        let dbKey = self.getDbKey ()
        let persistentID = try playlistDb.saveFolderMusicPlaylist (dbKey: dbKey)
        self.set (persistentID: persistentID)
            
        let createTime = try playlistDb.updatePlaylistCreateTime (playlistName: dbKey)
        self.set (createTime: createTime)
    }
    
    public override func getDbKey () -> String {
        return getFolderMusicPlaylistKeyWithPrefix (keyWithoutPrefix: self.key)
    }
    

}

*/
