import Testing
@testable import Playlist

@Suite("Playlist")
struct Playlist {
    
    private func getAllPlaylist () -> StaticPlaylist {
        return extractMusicItemsFromPath (path:"/Users/deepakmalkan/Music/Music/Media.localized")
    }
    
    private func getPlaylistManager () -> PlaylistManager {
        let allPlaylist = getAllPlaylist ()
        
        return PlaylistManager (allPlaylist: allPlaylist)
    }
    
    @Test func testAllPlaylist () async throws {
        let allPlaylist = getAllPlaylist ()
        #expect (allPlaylist.getPlayables() != nil)
    }
    
    @Test func testPlaylistManager () async throws {
        let playlistManager = getPlaylistManager ()
        #expect (playlistManager != nil)
    }
    
    @Test func testDynamicPlaylist () async throws {
        let playlistManager = getPlaylistManager ()
        #expect (playlistManager != nil)
        
        let allPlaylist = playlistManager.allPlaylist
        #expect (allPlaylist != nil)
        
        if #available(iOS 15, *) {
            await allPlaylist.loadMetadata ()
        } else {
            // No fallback on earlier versions
            #expect (Bool(false))
        }
        
        let dynamicPlaylist = DynamicPlaylist (name: "Lata", basePlaylist: allPlaylist, filterExpression: "Lata")
        let dynamicPlayables = dynamicPlaylist.getPlayables ()
        #expect(dynamicPlayables != nil)
        #expect(dynamicPlayables!.count > 0)
        
        let playable = dynamicPlayables![0]
        #expect(playable != nil)
        playable.play ()
    }
    
    private func openOrCreateDb () throws -> PlaylistDb {
        let playlistDb = PlaylistDb (dbName: "/Users/deepakmalkan/testdata/playlistdb")
        try playlistDb.openOrCreate ()
        
        return playlistDb
    }
    
    @Test func testCreateDb () async throws {
        do {
            let playlistDb = try openOrCreateDb ()
            playlistDb.close ()
        } catch {
            #expect (Bool(false))
        }
        
    }
    
    @Test func createEmptyStaticPlaylistDb () async throws {
        do {
            let playlistDb = try openOrCreateDb ()
            try playlistDb.insertStaticPlaylistRowInMainPlaylistTable (playlistName: "sss")
            playlistDb.close ()
        } catch {
            #expect (Bool(false))
        }
    }
    
    @Test func createEmptyDynamicPlaylistDb () async throws {
        do {
            let playlistDb = try openOrCreateDb ()
            try playlistDb.insertDynamicPlaylistRowInMainPlaylistTable (playlistName: "ddd")
            playlistDb.close ()
        } catch {
            #expect (Bool(false))
        }
    }
    
    @Test func createStaticPlaylistDb () async throws {
        do {
            let playlistDb = try openOrCreateDb ()
            try playlistDb.insertStaticPlaylistRowInMainPlaylistTable (playlistName: "s1")
            try playlistDb.insertStaticPlaylistTableRow (playlistName: "s1", playableName: "track01")
            try playlistDb.insertStaticPlaylistTableRow (playlistName: "s1", playableName: "track02")
            
            try playlistDb.insertStaticPlaylistRowInMainPlaylistTable (playlistName: "s2")
            try playlistDb.insertStaticPlaylistTableRow (playlistName: "s2", playableName: "track01")
            try playlistDb.insertStaticPlaylistTableRow (playlistName: "s2", playableName: "track03")
            playlistDb.close ()
        } catch {
        #expect (Bool(false))
        }
    }
    
    @Test func createDynamicPlaylistDb () async throws {
        do {
            let playlistDb = try openOrCreateDb ()
            try playlistDb.insertDynamicPlaylistRowInMainPlaylistTable (playlistName: "d1")
            try playlistDb.insertDynamicPlaylistTableRow (playlistName: "d1", filterExpression: "fff")
            
            try playlistDb.insertStaticPlaylistRowInMainPlaylistTable (playlistName: "d2")
            try playlistDb.insertDynamicPlaylistTableRow (playlistName: "d2", filterExpression: "ddd")
            playlistDb.close ()
        } catch {
        #expect (Bool(false))
        }
    }
}
