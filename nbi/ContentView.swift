//
//  ContentView.swift
//  nbi
//
//  Created by hitto on 2025/11/28.
//

import SwiftUI
import Combine

struct ContentView: View {
    @StateObject private var model = NearbyArrowModel()
    @Environment(\.scenePhase) private var scenePhase

    // 経過秒数表示用のタイマー
    @State private var currentTime = Date()
    let timer = Timer.publish(every: 0.1, on: .main, in: .common).autoconnect()

    var body: some View {
        NavigationStack {
            VStack(spacing: 32) {
                // 接続状態表示
                StatusBadge(status: model.connectionStatus)

                // カメラアシスト切り替え
                Toggle(isOn: Binding(
                    get: { model.isCameraAssistanceEnabled },
                    set: { _ in model.toggleCameraAssistance() }
                )) {
                    HStack {
                        Image(systemName: model.isCameraAssistanceEnabled ? "camera.fill" : "camera")
                        Text("カメラアシスト")
                    }
                }
                .toggleStyle(.button)
                .tint(model.isCameraAssistanceEnabled ? .green : .gray)

                // デバッグ情報
                VStack(spacing: 4) {
                    Text("NI Supported: \(model.isNISupported ? "✅" : "❌")")
                        .font(.caption)
                    Text("Token Available: \(model.hasDiscoveryToken ? "✅" : "❌")")
                        .font(.caption)
                    Text("Camera Assist: \(model.isCameraAssistanceEnabled ? "ON" : "OFF")")
                        .font(.caption)
                        .foregroundStyle(model.isCameraAssistanceEnabled ? .green : .orange)

                    // 方位情報（UWB）
                    HStack {
                        if let az = model.azimuth {
                            Text("Azimuth: \(az, specifier: "%.2f") rad")
                        } else {
                            Text("Azimuth: ---")
                        }
                        // UWBで最後に取得した時間
                        if let lastUpdate = model.lastAzimuthUpdate {
                            let elapsed = currentTime.timeIntervalSince(lastUpdate)
                            Text("(UWB: \(elapsed, specifier: "%.1f")秒前)")
                                .foregroundStyle(elapsed > 1.0 ? .red : .green)
                        } else {
                            Text("(UWB: 未取得)")
                                .foregroundStyle(.gray)
                        }
                    }
                    .font(.caption)

                    // 距離情報
                    HStack {
                        if let d = model.distance {
                            Text("Distance: \(d, specifier: "%.2f") m")
                        } else {
                            Text("Distance: ---")
                        }
                        if let lastUpdate = model.lastDistanceUpdate {
                            let elapsed = currentTime.timeIntervalSince(lastUpdate)
                            Text("(\(elapsed, specifier: "%.1f")秒前)")
                                .foregroundStyle(elapsed > 1.0 ? .red : .green)
                        }
                    }
                    .font(.caption)
                }
                .foregroundStyle(.secondary)

                // 権限がない場合は設定を開くボタンを表示
                if model.isNISupported && !model.hasDiscoveryToken {
                    VStack(spacing: 12) {
                        Text("「近くのデバイスとの連携」の\n権限が必要です")
                            .font(.subheadline)
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.orange)

                        Button("設定を開く") {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        }
                        .buttonStyle(.bordered)
                    }
                    .padding()
                    .background(Color.orange.opacity(0.1))
                    .cornerRadius(12)
                }

                Spacer()

                // 矢印ビュー
                ArrowView(azimuth: model.azimuth, distance: model.distance)

                Spacer()

                // 接続ボタン
                ConnectionButton(
                    connectionStatus: model.connectionStatus,
                    onConnect: { model.startConnecting() },
                    onDisconnect: { model.disconnect() }
                )
                .padding(.bottom, 40)
            }
            .padding()
            .navigationTitle("NI Arrow Demo")
            .navigationBarTitleDisplayMode(.inline)
        }
        .onReceive(timer) { time in
            currentTime = time
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                // アプリがフォアグラウンドに戻ったら権限を再確認
                model.recheckPermission()
            }
        }
    }
}

// MARK: - Status Badge

struct StatusBadge: View {
    let status: ConnectionStatus

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(statusColor)
                .frame(width: 10, height: 10)

            Text(status.displayText)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(
            Capsule()
                .fill(Color(.systemGray6))
        )
    }

    private var statusColor: Color {
        switch status {
        case .idle:
            return .gray
        case .searching, .connecting:
            return .orange
        case .connected:
            return .green
        case .error:
            return .red
        }
    }
}

// MARK: - Connection Button

struct ConnectionButton: View {
    let connectionStatus: ConnectionStatus
    let onConnect: () -> Void
    let onDisconnect: () -> Void

    private var isConnected: Bool {
        if case .connected = connectionStatus {
            return true
        }
        return false
    }

    private var isSearching: Bool {
        switch connectionStatus {
        case .searching, .connecting:
            return true
        default:
            return false
        }
    }

    var body: some View {
        Button {
            if isConnected || isSearching {
                onDisconnect()
            } else {
                onConnect()
            }
        } label: {
            HStack(spacing: 12) {
                if isSearching {
                    ProgressView()
                        .tint(.white)
                }

                Text(buttonTitle)
                    .fontWeight(.semibold)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 50)
        }
        .buttonStyle(.borderedProminent)
        .tint(isConnected ? .red : .blue)
    }

    private var buttonTitle: String {
        switch connectionStatus {
        case .idle, .error:
            return "相手と接続して開始"
        case .searching:
            return "検索中..."
        case .connecting:
            return "接続中..."
        case .connected:
            return "切断する"
        }
    }
}

#Preview {
    ContentView()
}
