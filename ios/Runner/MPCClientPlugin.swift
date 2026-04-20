import Flutter
import MultipeerConnectivity

/// Flutter plugin bridging MPC (Multipeer Connectivity) to Dart.
/// Service type: "cw-poc", encryption: .required
class MPCClientPlugin: NSObject, FlutterPlugin, FlutterStreamHandler {

    static let channelName = "com.classweave.mpc"
    static let eventChannelName = "com.classweave.mpc/events"
    private static let serviceType = "cw-poc"

    // Shared instance to prevent deallocation
    private static var sharedInstance: MPCClientPlugin?

    private var peerID: MCPeerID?
    private var session: MCSession?
    private var browser: MCNearbyServiceBrowser?

    private var eventSink: FlutterEventSink?

    // Track discovered peers by display name for invite lookup
    private var discoveredPeerMap: [String: MCPeerID] = [:]

    // MARK: - FlutterPlugin Registration

    static func register(with registrar: FlutterPluginRegistrar) {
        let instance = MPCClientPlugin()
        sharedInstance = instance  // prevent deallocation

        let methodChannel = FlutterMethodChannel(
            name: channelName,
            binaryMessenger: registrar.messenger()
        )
        registrar.addMethodCallDelegate(instance, channel: methodChannel)

        let eventChannel = FlutterEventChannel(
            name: eventChannelName,
            binaryMessenger: registrar.messenger()
        )
        eventChannel.setStreamHandler(instance)

        NSLog("[CW-MPC] Plugin registered")
    }

    // MARK: - FlutterStreamHandler

    func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        self.eventSink = events
        NSLog("[CW-MPC] EventChannel onListen — sink ready")
        return nil
    }

    func onCancel(withArguments arguments: Any?) -> FlutterError? {
        NSLog("[CW-MPC] EventChannel onCancel")
        self.eventSink = nil
        return nil
    }

    // MARK: - MethodChannel Handler

    func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        NSLog("[CW-MPC] MethodChannel call: \(call.method)")
        switch call.method {
        case "startBrowsing":
            startBrowsing(result: result)
        case "stopBrowsing":
            stopBrowsing(result: result)
        case "invitePeer":
            guard let args = call.arguments as? [String: Any],
                  let peerId = args["peerId"] as? String else {
                result(FlutterError(code: "INVALID_ARGS", message: "Missing peerId", details: nil))
                return
            }
            invitePeer(peerId: peerId, result: result)
        case "disconnect":
            disconnect(result: result)
        case "getState":
            getState(result: result)
        case "sendData":
            guard let args = call.arguments as? [String: Any],
                  let base64Data = args["data"] as? String,
                  let data = Data(base64Encoded: base64Data) else {
                result(FlutterError(code: "INVALID_ARGS", message: "Missing or invalid data", details: nil))
                return
            }
            sendData(data: data, result: result)
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    // MARK: - MCPeerID Persistence

    /// Create MCPeerID once and archive it. Reusing the same MCPeerID across
    /// sessions prevents the "Something is terribly wrong; no clist for remoteID"
    /// MPC framework error caused by identity mismatch.
    private static let peerIDKey = "com.classweave.mpc.peerID"

    private func getOrCreatePeerID() -> MCPeerID {
        if let peerID = self.peerID {
            return peerID
        }

        // Always create a fresh MCPeerID per app launch but keep it stable
        // within the same launch. Archiving across launches can cause
        // stale identity issues with MPC's internal caching.
        let deviceName = UIDevice.current.name
        let newPeer = MCPeerID(displayName: deviceName)
        NSLog("[CW-MPC] Created MCPeerID: \(deviceName)")
        self.peerID = newPeer
        return newPeer
    }

    // MARK: - MPC Operations

    private func startBrowsing(result: FlutterResult) {
        // Tear down any existing session/browser first
        browser?.stopBrowsingForPeers()
        browser?.delegate = nil
        session?.disconnect()
        session?.delegate = nil

        let peer = getOrCreatePeerID()
        NSLog("[CW-MPC] startBrowsing as '\(peer.displayName)'")

        let newSession = MCSession(
            peer: peer,
            securityIdentity: nil,
            encryptionPreference: .optional
        )
        newSession.delegate = self
        self.session = newSession

        let newBrowser = MCNearbyServiceBrowser(
            peer: peer,
            serviceType: MPCClientPlugin.serviceType
        )
        newBrowser.delegate = self
        self.browser = newBrowser

        discoveredPeerMap.removeAll()
        newBrowser.startBrowsingForPeers()
        result(nil)
    }

    private func stopBrowsing(result: FlutterResult) {
        browser?.stopBrowsingForPeers()
        result(nil)
    }

    private func invitePeer(peerId: String, result: FlutterResult) {
        guard let session = session else {
            NSLog("[CW-MPC] invitePeer failed: no session")
            result(FlutterError(code: "NO_SESSION", message: "No active session", details: nil))
            return
        }
        guard let targetPeer = discoveredPeerMap[peerId] else {
            NSLog("[CW-MPC] invitePeer failed: peer '\(peerId)' not in map. Known peers: \(discoveredPeerMap.keys)")
            result(FlutterError(code: "PEER_NOT_FOUND", message: "Peer not found: \(peerId)", details: nil))
            return
        }
        guard let browser = browser else {
            NSLog("[CW-MPC] invitePeer failed: no browser")
            result(FlutterError(code: "NO_BROWSER", message: "No active browser", details: nil))
            return
        }
        NSLog("[CW-MPC] Inviting peer '\(peerId)' (displayName: \(targetPeer.displayName))")
        browser.invitePeer(targetPeer, to: session, withContext: nil, timeout: 30)
        result(nil)
    }

    private func getState(result: FlutterResult) {
        let connectedCount = session?.connectedPeers.count ?? 0
        let peerNames = session?.connectedPeers.map { $0.displayName } ?? []
        let hasSink = eventSink != nil
        let info: [String: Any] = [
            "hasSession": session != nil,
            "connectedPeerCount": connectedCount,
            "connectedPeerNames": peerNames,
            "hasBrowser": browser != nil,
            "hasEventSink": hasSink,
            "discoveredPeerCount": discoveredPeerMap.count,
        ]
        NSLog("[CW-MPC] getState: \(info)")
        result(info)
    }

    private func disconnect(result: FlutterResult) {
        browser?.stopBrowsingForPeers()
        browser?.delegate = nil
        browser = nil

        session?.disconnect()
        session?.delegate = nil
        session = nil

        discoveredPeerMap.removeAll()
        NSLog("[CW-MPC] Disconnected and cleaned up")
        result(nil)
    }

    private func sendData(data: Data, result: FlutterResult) {
        guard let session = session else {
            NSLog("[CW-MPC] sendData failed: no session")
            result(FlutterError(code: "NOT_CONNECTED", message: "No session", details: nil))
            return
        }
        let peers = session.connectedPeers
        guard !peers.isEmpty else {
            NSLog("[CW-MPC] sendData failed: no connected peers")
            result(FlutterError(code: "NOT_CONNECTED", message: "No connected peers", details: nil))
            return
        }
        NSLog("[CW-MPC] sendData: \(data.count) bytes to \(peers.map { $0.displayName })")
        do {
            try session.send(data, toPeers: peers, with: .reliable)
            NSLog("[CW-MPC] sendData success")
            result(nil)
        } catch {
            NSLog("[CW-MPC] sendData error: \(error.localizedDescription)")
            result(FlutterError(code: "SEND_FAILED", message: error.localizedDescription, details: nil))
        }
    }

    // MARK: - Event Sending

    private func sendEvent(_ event: [String: Any]) {
        DispatchQueue.main.async {
            if let sink = self.eventSink {
                sink(event)
            } else {
                NSLog("[CW-MPC] WARNING: eventSink is nil, dropping event: \(event["type"] ?? "?")")
            }
        }
    }
}

// MARK: - MCSessionDelegate

extension MPCClientPlugin: MCSessionDelegate {

    func session(_ session: MCSession, peer peerID: MCPeerID, didChange state: MCSessionState) {
        let stateStr: String
        switch state {
        case .notConnected: stateStr = "notConnected"
        case .connecting: stateStr = "connecting"
        case .connected: stateStr = "connected"
        @unknown default: stateStr = "unknown"
        }
        NSLog("[CW-MPC] Session state changed: peer=\(peerID.displayName) state=\(stateStr) connectedPeers=\(session.connectedPeers.map { $0.displayName })")

        if state == .connected {
            // Native connectivity test: send a tiny ping after delays to find when channel is ready
            for delay in [0.5, 1.0, 2.0, 3.0] {
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                    guard !session.connectedPeers.isEmpty else {
                        NSLog("[CW-MPC] NATIVE-TEST @\(delay)s: no peers")
                        return
                    }
                    let testData = "{\"v\":1,\"msgId\":\"native-ping\",\"ts\":0,\"kind\":\"event\",\"domain\":\"system\",\"action\":\"native.ping\",\"seq\":0}".data(using: .utf8)!
                    do {
                        try session.send(testData, toPeers: session.connectedPeers, with: .reliable)
                        NSLog("[CW-MPC] NATIVE-TEST @\(delay)s: send ok (\(testData.count) bytes)")
                    } catch {
                        NSLog("[CW-MPC] NATIVE-TEST @\(delay)s: send FAILED - \(error)")
                    }
                }
            }
        }

        sendEvent([
            "type": "stateChanged",
            "state": stateStr,
            "peerId": peerID.displayName,
        ])
    }

    func session(_ session: MCSession, didReceive data: Data, fromPeer peerID: MCPeerID) {
        NSLog("[CW-MPC] Data received: \(data.count) bytes from \(peerID.displayName)")
        guard let jsonStr = String(data: data, encoding: .utf8) else {
            NSLog("[CW-MPC] WARNING: received non-UTF8 data")
            return
        }
        sendEvent([
            "type": "dataReceived",
            "data": jsonStr,
            "peerId": peerID.displayName,
        ])
    }

    func session(_ session: MCSession, didReceive stream: InputStream, withName streamName: String, fromPeer peerID: MCPeerID) {}
    func session(_ session: MCSession, didStartReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, with progress: Progress) {}
    func session(_ session: MCSession, didFinishReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, at localURL: URL?, withError error: Error?) {}
}

// MARK: - MCNearbyServiceBrowserDelegate

extension MPCClientPlugin: MCNearbyServiceBrowserDelegate {

    func browser(_ browser: MCNearbyServiceBrowser, foundPeer peerID: MCPeerID, withDiscoveryInfo info: [String: String]?) {
        NSLog("[CW-MPC] Found peer: \(peerID.displayName)")
        discoveredPeerMap[peerID.displayName] = peerID
        sendEvent([
            "type": "peerFound",
            "peerId": peerID.displayName,
            "displayName": peerID.displayName,
            "discoveryInfo": info ?? [:],
        ])
    }

    func browser(_ browser: MCNearbyServiceBrowser, lostPeer peerID: MCPeerID) {
        NSLog("[CW-MPC] Lost peer: \(peerID.displayName)")
        discoveredPeerMap.removeValue(forKey: peerID.displayName)
        sendEvent([
            "type": "peerLost",
            "peerId": peerID.displayName,
        ])
    }

    func browser(_ browser: MCNearbyServiceBrowser, didNotStartBrowsingForPeers error: Error) {
        NSLog("[CW-MPC] Browsing error: \(error.localizedDescription)")
        sendEvent([
            "type": "browsingError",
            "message": error.localizedDescription,
        ])
    }
}
