//
//  NearbyInteractionService.swift
//  nbi
//
//  Created by hitto on 2025/11/28.
//

import Foundation
import NearbyInteraction
import Combine

/// NI更新イベントを通知するプロトコル
protocol NearbyInteractionServiceDelegate: AnyObject {
    func nearbyInteractionService(_ service: NearbyInteractionService, didUpdateNearbyObject object: NINearbyObject)
    func nearbyInteractionService(_ service: NearbyInteractionService, didInvalidateWithError error: Error)
    func nearbyInteractionServiceDidSuspend(_ service: NearbyInteractionService)
    func nearbyInteractionServiceDidResume(_ service: NearbyInteractionService)
}

/// Nearby Interaction セッションを管理するサービス
final class NearbyInteractionService: NSObject {
    private var session: NISession?
    private var peerToken: NIDiscoveryToken?

    weak var delegate: NearbyInteractionServiceDelegate?

    /// カメラアシストを有効にするかどうか（動く相手を追跡する場合はOFF推奨）
    var isCameraAssistanceEnabled: Bool = false

    /// Nearby Interaction がサポートされているかどうか
    static var isSupported: Bool {
        NISession.isSupported
    }

    /// カメラアシストがサポートされているかどうか
    static var supportsCameraAssistance: Bool {
        NISession.deviceCapabilities.supportsCameraAssistance
    }

    override init() {
        super.init()
        setupSession()
    }

    private func setupSession() {
        guard Self.isSupported else {
            print("NI: Nearby Interaction not supported on this device")
            return
        }

        print("NI: Creating NISession...")
        let session = NISession()
        session.delegate = self
        self.session = session

        // discoveryToken にアクセスして権限ダイアログをトリガー
        // nil の場合は権限が拒否されているか、まだ許可されていない
        if let token = session.discoveryToken {
            print("NI: discoveryToken available: \(token)")
        } else {
            print("NI: discoveryToken is nil - permission may be needed or denied")
        }
    }

    /// セッションを再作成（権限が後から許可された場合など）
    func recreateSession() {
        session?.invalidate()
        session = nil
        setupSession()
    }

    /// 自分の discoveryToken を取得
    var myDiscoveryToken: NIDiscoveryToken? {
        let token = session?.discoveryToken
        print("NI: myDiscoveryToken requested, value: \(token != nil ? "exists" : "nil")")
        return token
    }

    /// 相手から discoveryToken をもらったとき、セッションを開始
    func start(with peerToken: NIDiscoveryToken) {
        self.peerToken = peerToken
        guard let session else {
            print("NI: session is nil, cannot start")
            return
        }

        print("NI: Starting session with peer token")
        let config = NINearbyPeerConfiguration(peerToken: peerToken)

        // カメラアシスト設定を反映
        config.isCameraAssistanceEnabled = isCameraAssistanceEnabled
        print("NI: Camera assistance \(isCameraAssistanceEnabled ? "ENABLED" : "DISABLED")")

        session.run(config)
        print("NI: Session run called")
    }

    /// カメラアシスト設定を変更してセッションを再起動
    func setCameraAssistance(enabled: Bool) {
        print("NI: setCameraAssistance called - enabled: \(enabled), peerToken exists: \(peerToken != nil)")
        isCameraAssistanceEnabled = enabled
        // セッションが実行中なら再起動
        if let peerToken = peerToken {
            print("NI: Restarting session with new camera assistance setting")
            start(with: peerToken)
        } else {
            print("NI: No peer token, camera setting saved for next connection")
        }
    }

    /// セッションを無効化
    func invalidate() {
        session?.invalidate()
        session = nil
    }

    /// セッションを再開（中断後など）
    func resume() {
        if let config = session?.configuration {
            session?.run(config)
        }
    }

    /// 現在のピアトークン
    var currentPeerToken: NIDiscoveryToken? {
        peerToken
    }
}

// MARK: - NISessionDelegate

extension NearbyInteractionService: NISessionDelegate {
    func session(_ session: NISession, didUpdate nearbyObjects: [NINearbyObject]) {
        print("NI: didUpdate called with \(nearbyObjects.count) objects")
        guard let peerToken,
              let obj = nearbyObjects.first(where: { $0.discoveryToken == peerToken }) else {
            print("NI: No matching peer token found")
            return
        }

        print("NI: Found peer - distance: \(obj.distance ?? -1), direction: \(String(describing: obj.direction))")
        delegate?.nearbyInteractionService(self, didUpdateNearbyObject: obj)
    }

    func session(_ session: NISession, didInvalidateWith error: Error) {
        print("NI: Session invalidated with error: \(error)")
        delegate?.nearbyInteractionService(self, didInvalidateWithError: error)
    }

    func sessionWasSuspended(_ session: NISession) {
        print("NI: Session suspended")
        delegate?.nearbyInteractionServiceDidSuspend(self)
    }

    func sessionSuspensionEnded(_ session: NISession) {
        print("NI: Session suspension ended")
        delegate?.nearbyInteractionServiceDidResume(self)
        resume()
    }

    func session(_ session: NISession, didRemove nearbyObjects: [NINearbyObject], reason: NINearbyObject.RemovalReason) {
        print("NI: Objects removed, reason: \(reason)")
    }
}
