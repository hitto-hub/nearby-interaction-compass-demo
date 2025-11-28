//
//  NearbyArrowModel.swift
//  nbi
//
//  Created by hitto on 2025/11/28.
//

import Foundation
import NearbyInteraction
import MultipeerConnectivity
import Combine

/// 接続状態
enum ConnectionStatus: Equatable {
    case idle
    case searching
    case connecting
    case connected(peerName: String)
    case error(String)

    var displayText: String {
        switch self {
        case .idle:
            return "待機中"
        case .searching:
            return "相手を探しています..."
        case .connecting:
            return "接続中..."
        case .connected(let peerName):
            return "\(peerName) と接続中"
        case .error(let message):
            return "エラー: \(message)"
        }
    }
}

/// Nearby Interaction と Multipeer を統合して管理するモデル
@MainActor
final class NearbyArrowModel: ObservableObject {

    // MARK: - Published Properties

    /// 矢印の向き（ラジアン、0 = 上）
    @Published var azimuth: Float?

    /// 距離（メートル）
    @Published var distance: Float?

    /// 接続状態
    @Published var connectionStatus: ConnectionStatus = .idle

    /// NI がサポートされているかどうか
    @Published var isNISupported: Bool = false

    /// discoveryToken が利用可能かどうか（権限があるかの指標）
    @Published var hasDiscoveryToken: Bool = false

    /// 方位の最終更新時刻
    @Published var lastAzimuthUpdate: Date?

    /// 距離の最終更新時刻
    @Published var lastDistanceUpdate: Date?

    /// カメラアシストが有効かどうか（動く相手を追跡する場合はOFF推奨）
    @Published var isCameraAssistanceEnabled: Bool = false

    // MARK: - Private Properties

    /// NIセッションがピアと通信中かどうか
    private var isNISessionActive: Bool = false

    /// 接続したピア名（NIセッションが有効な間保持）
    private var connectedPeerName: String?

    // MARK: - Services

    private let niService: NearbyInteractionService
    private let multipeerService: MultipeerService

    // MARK: - Init

    init() {
        self.niService = NearbyInteractionService()
        self.multipeerService = MultipeerService()
        self.isNISupported = NearbyInteractionService.isSupported
        self.hasDiscoveryToken = niService.myDiscoveryToken != nil

        niService.delegate = self
        multipeerService.delegate = self

        print(">>> NearbyArrowModel init - isNISupported: \(isNISupported), hasDiscoveryToken: \(hasDiscoveryToken)")
    }

    // MARK: - Public Methods

    /// 権限を再確認（設定から戻ってきた後など）
    func recheckPermission() {
        niService.recreateSession()
        hasDiscoveryToken = niService.myDiscoveryToken != nil
        print(">>> recheckPermission - hasDiscoveryToken: \(hasDiscoveryToken)")
    }

    /// 接続を開始（アドバタイズ & ブラウズ）
    func startConnecting() {
        guard isNISupported else {
            connectionStatus = .error("Nearby Interaction はこのデバイスでサポートされていません")
            return
        }

        // 権限を再確認
        recheckPermission()

        guard hasDiscoveryToken else {
            connectionStatus = .error("近くのデバイスとの連携を許可してください")
            return
        }

        connectionStatus = .searching
        multipeerService.startHosting()
    }

    /// 接続を停止
    func stopConnecting() {
        multipeerService.stopHosting()
        multipeerService.disconnect()
        niService.invalidate()

        isNISessionActive = false
        connectedPeerName = nil
        azimuth = nil
        distance = nil
        connectionStatus = .idle
    }

    /// 切断
    func disconnect() {
        stopConnecting()
    }

    /// カメラアシストのON/OFFを切り替え
    func toggleCameraAssistance() {
        isCameraAssistanceEnabled.toggle()
        niService.setCameraAssistance(enabled: isCameraAssistanceEnabled)
    }
}

// MARK: - NearbyInteractionServiceDelegate

extension NearbyArrowModel: NearbyInteractionServiceDelegate {
    nonisolated func nearbyInteractionService(_ service: NearbyInteractionService, didUpdateNearbyObject object: NINearbyObject) {
        Task { @MainActor in
            // デバッグログ
            print(">>> NI Update - distance: \(object.distance ?? -1), direction: \(object.direction != nil ? "YES" : "nil"), horizontalAngle: \(object.horizontalAngle ?? -999)")

            // UWBからの生データ（direction）があるかどうか
            let hasUWBDirection = object.direction != nil

            // 距離を更新（UWBから取得）- distanceは常に更新
            if let d = object.distance {
                self.distance = d
                self.lastDistanceUpdate = Date()  // 距離は常にタイムスタンプ更新
            }
            // distanceがnilでも前回の値を維持

            // 方位角を更新
            if let az = object.azimuth {
                self.azimuth = az
                // UWBからの生データ（direction）がある場合のみタイムスタンプを更新
                // direction が nil の場合はカメラアシストからの推測値
                if hasUWBDirection {
                    self.lastAzimuthUpdate = Date()
                }
            }
            // azimuthがnilでも前回の値を維持（矢印が消えないように）
        }
    }

    nonisolated func nearbyInteractionService(_ service: NearbyInteractionService, didInvalidateWithError error: Error) {
        Task { @MainActor in
            print("NI invalidated: \(error)")
            self.isNISessionActive = false
            self.connectedPeerName = nil
            self.connectionStatus = .error("セッションが無効になりました")
        }
    }

    nonisolated func nearbyInteractionServiceDidSuspend(_ service: NearbyInteractionService) {
        Task { @MainActor in
            print("NI suspended")
        }
    }

    nonisolated func nearbyInteractionServiceDidResume(_ service: NearbyInteractionService) {
        Task { @MainActor in
            print("NI resumed")
        }
    }
}

// MARK: - MultipeerServiceDelegate

extension NearbyArrowModel: MultipeerServiceDelegate {
    nonisolated func multipeerService(_ service: MultipeerService, didReceiveDiscoveryToken token: NIDiscoveryToken, from peerID: MCPeerID) {
        Task { @MainActor in
            print(">>> Received discovery token from \(peerID.displayName)")
            print(">>> Starting NI session...")
            // 相手のトークンを受け取ったら NI セッションを開始
            self.isNISessionActive = true
            niService.start(with: token)
        }
    }

    nonisolated func multipeerService(_ service: MultipeerService, didChangeConnectionState state: MultipeerConnectionState, for peerID: MCPeerID) {
        Task { @MainActor in
            switch state {
            case .notConnected:
                print(">>> Multipeer: Disconnected")
                // NIセッションがアクティブなら接続状態を維持（トークン交換後はMultipeer不要）
                if !self.isNISessionActive {
                    self.connectionStatus = .searching
                    self.azimuth = nil
                    self.distance = nil
                } else {
                    print(">>> NI session still active, keeping connected state")
                }

            case .connecting:
                print(">>> Multipeer: Connecting...")
                self.connectionStatus = .connecting

            case .connected:
                print(">>> Multipeer: Connected to \(peerID.displayName)")
                self.connectedPeerName = peerID.displayName
                self.connectionStatus = .connected(peerName: peerID.displayName)
                // 接続したら自分の discoveryToken を送信
                if let myToken = niService.myDiscoveryToken {
                    print(">>> Sending my discovery token...")
                    multipeerService.sendDiscoveryToken(myToken)
                } else {
                    print(">>> ERROR: My discovery token is nil!")
                }
            }
        }
    }
}
