import Testing
@testable import Playlist

@Suite("Playlist")
struct Playlist {
    
    private func getAllPlaylist () -> StaticPlaylist? {
        return extractMusicItemsFromPath (path:"/Users/deepakmalkan/Music/Music/Media.localized")
    }
    
    private func getPlaylistProvider () -> PlaylistProvider {
        let allPlaylist = getAllPlaylist ()
        #expect (allPlaylist != nil)
        
        return PlaylistProvider (allPlaylist: allPlaylist!)
    }
    
    @Test func testAllPlaylist () async throws {
        let allPlaylist = getAllPlaylist ()
        #expect (allPlaylist != nil)
    }
    
    @Test func testPlaylistProvider () async throws {
        let playlistProvider = getPlaylistProvider ()
        #expect (playlistProvider != nil)
    }
    
    @Test func testDynamicPlaylist () async throws {
        let playlistProvider = getPlaylistProvider ()
        #expect (playlistProvider != nil)
        
        let allPlaylist = playlistProvider.allPlaylist
        #expect (allPlaylist != nil)
        
        await allPlaylist!.loadMetadata ()
        
        let dynamicPlaylist = DynamicPlaylist (name: "Lata", basePlaylist: allPlaylist!, filterExpression: "Lata")
        let dynamicPlayables = dynamicPlaylist.getPlayables ()
        #expect(dynamicPlayables != nil)
        #expect(dynamicPlayables!.count > 0)
        
        let playable = dynamicPlayables![0]
        #expect(playable != nil)
        playable.play ()
    }
}
