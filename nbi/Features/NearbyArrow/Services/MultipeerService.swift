//
//  MultipeerService.swift
//  nbi
//
//  Created by hitto on 2025/11/28.
//

import Foundation
import MultipeerConnectivity
import NearbyInteraction

/// Multipeer接続状態
enum MultipeerConnectionState {
    case notConnected
    case connecting
    case connected
}

/// MultipeerService のイベント通知用プロトコル
protocol MultipeerServiceDelegate: AnyObject {
    func multipeerService(_ service: MultipeerService, didReceiveDiscoveryToken token: NIDiscoveryToken, from peerID: MCPeerID)
    func multipeerService(_ service: MultipeerService, didChangeConnectionState state: MultipeerConnectionState, for peerID: MCPeerID)
}

/// discoveryToken 交換用の MultipeerConnectivity サービス
final class MultipeerService: NSObject {

    // MARK: - Properties

    private let serviceType = "niarrow" // Bonjour サービスタイプ（Info.plist と一致させる）
    private var myPeerID: MCPeerID
    private var session: MCSession?
    private var advertiser: MCNearbyServiceAdvertiser?
    private var browser: MCNearbyServiceBrowser?

    weak var delegate: MultipeerServiceDelegate?

    /// 現在の接続状態
    private(set) var connectionState: MultipeerConnectionState = .notConnected

    /// 接続中のピアID
    private(set) var connectedPeerID: MCPeerID?

    // MARK: - Init

    override init() {
        self.myPeerID = MCPeerID(displayName: UIDevice.current.name)
        super.init()
        setupSession()
    }

    private func setupSession() {
        let session = MCSession(peer: myPeerID, securityIdentity: nil, encryptionPreference: .required)
        session.delegate = self
        self.session = session
    }

    // MARK: - Public Methods

    /// アドバタイズと探索を開始
    func startHosting() {
        // アドバタイズ開始（他のデバイスから見つかるようにする）
        let advertiser = MCNearbyServiceAdvertiser(peer: myPeerID, discoveryInfo: nil, serviceType: serviceType)
        advertiser.delegate = self
        advertiser.startAdvertisingPeer()
        self.advertiser = advertiser

        // ブラウズ開始（他のデバイスを探す）
        let browser = MCNearbyServiceBrowser(peer: myPeerID, serviceType: serviceType)
        browser.delegate = self
        browser.startBrowsingForPeers()
        self.browser = browser

        print("MultipeerService: Started hosting as \(myPeerID.displayName)")
    }

    /// アドバタイズと探索を停止
    func stopHosting() {
        advertiser?.stopAdvertisingPeer()
        browser?.stopBrowsingForPeers()
        advertiser = nil
        browser = nil
        print("MultipeerService: Stopped hosting")
    }

    /// 接続を切断
    func disconnect() {
        session?.disconnect()
        connectedPeerID = nil
        connectionState = .notConnected
    }

    /// discoveryToken を送信
    func sendDiscoveryToken(_ token: NIDiscoveryToken) {
        guard let session,
              !session.connectedPeers.isEmpty else {
            print("MultipeerService: No connected peers to send token")
            return
        }

        do {
            let data = try NSKeyedArchiver.archivedData(withRootObject: token, requiringSecureCoding: true)
            try session.send(data, toPeers: session.connectedPeers, with: .reliable)
            print("MultipeerService: Sent discovery token to \(session.connectedPeers.count) peer(s)")
        } catch {
            print("MultipeerService: Failed to send discovery token: \(error)")
        }
    }
}

// MARK: - MCSessionDelegate

extension MultipeerService: MCSessionDelegate {
    func session(_ session: MCSession, peer peerID: MCPeerID, didChange state: MCSessionState) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }

            switch state {
            case .notConnected:
                self.connectionState = .notConnected
                self.connectedPeerID = nil
                print("MultipeerService: Disconnected from \(peerID.displayName)")

            case .connecting:
                self.connectionState = .connecting
                print("MultipeerService: Connecting to \(peerID.displayName)")

            case .connected:
                self.connectionState = .connected
                self.connectedPeerID = peerID
                print("MultipeerService: Connected to \(peerID.displayName)")

            @unknown default:
                break
            }

            self.delegate?.multipeerService(self, didChangeConnectionState: self.connectionState, for: peerID)
        }
    }

    func session(_ session: MCSession, didReceive data: Data, fromPeer peerID: MCPeerID) {
        // discoveryToken を受信
        do {
            guard let token = try NSKeyedUnarchiver.unarchivedObject(ofClass: NIDiscoveryToken.self, from: data) else {
                print("MultipeerService: Failed to decode discovery token")
                return
            }

            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                print("MultipeerService: Received discovery token from \(peerID.displayName)")
                self.delegate?.multipeerService(self, didReceiveDiscoveryToken: token, from: peerID)
            }
        } catch {
            print("MultipeerService: Failed to unarchive discovery token: \(error)")
        }
    }

    func session(_ session: MCSession, didReceive stream: InputStream, withName streamName: String, fromPeer peerID: MCPeerID) {
        // 未使用
    }

    func session(_ session: MCSession, didStartReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, with progress: Progress) {
        // 未使用
    }

    func session(_ session: MCSession, didFinishReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, at localURL: URL?, withError error: Error?) {
        // 未使用
    }
}

// MARK: - MCNearbyServiceAdvertiserDelegate

extension MultipeerService: MCNearbyServiceAdvertiserDelegate {
    func advertiser(_ advertiser: MCNearbyServiceAdvertiser, didReceiveInvitationFromPeer peerID: MCPeerID, withContext context: Data?, invitationHandler: @escaping (Bool, MCSession?) -> Void) {
        // 招待を自動的に受け入れる
        print("MultipeerService: Received invitation from \(peerID.displayName)")
        invitationHandler(true, session)
    }

    func advertiser(_ advertiser: MCNearbyServiceAdvertiser, didNotStartAdvertisingPeer error: Error) {
        print("MultipeerService: Failed to start advertising: \(error)")
    }
}

// MARK: - MCNearbyServiceBrowserDelegate

extension MultipeerService: MCNearbyServiceBrowserDelegate {
    func browser(_ browser: MCNearbyServiceBrowser, foundPeer peerID: MCPeerID, withDiscoveryInfo info: [String : String]?) {
        print("MultipeerService: Found peer \(peerID.displayName)")

        // 自動的に招待を送る
        browser.invitePeer(peerID, to: session!, withContext: nil, timeout: 30)
    }

    func browser(_ browser: MCNearbyServiceBrowser, lostPeer peerID: MCPeerID) {
        print("MultipeerService: Lost peer \(peerID.displayName)")
    }

    func browser(_ browser: MCNearbyServiceBrowser, didNotStartBrowsingForPeers error: Error) {
        print("MultipeerService: Failed to start browsing: \(error)")
    }
}
