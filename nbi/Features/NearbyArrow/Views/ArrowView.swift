//
//  ArrowView.swift
//  nbi
//
//  Created by hitto on 2025/11/28.
//

import SwiftUI

/// 相手の方向を示す矢印コンポーネント
struct ArrowView: View {
    /// 方位角（ラジアン）
    let azimuth: Float?

    /// 距離（メートル）
    let distance: Float?

    /// 表示用に度数に変換
    private var azimuthDegrees: Double? {
        guard let az = azimuth else { return nil }
        return Double(az * 180 / .pi)
    }

    var body: some View {
        VStack(spacing: 24) {
            // 矢印とレーダー円
            ZStack {
                // 外側の円
                Circle()
                    .stroke(Color.secondary.opacity(0.3), lineWidth: 2)
                    .frame(width: 220, height: 220)

                // 方位を示すグリッド線
                ForEach(0..<8) { i in
                    Rectangle()
                        .fill(Color.secondary.opacity(0.2))
                        .frame(width: 1, height: 100)
                        .offset(y: -50)
                        .rotationEffect(.degrees(Double(i) * 45))
                }

                // 中心の小さい円
                Circle()
                    .fill(Color.secondary.opacity(0.2))
                    .frame(width: 20, height: 20)

                // 矢印
                if azimuth != nil {
                    ArrowShape()
                        .fill(
                            LinearGradient(
                                colors: [.blue, .cyan],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: 40, height: 100)
                        .rotationEffect(
                            Angle(radians: Double(azimuth ?? 0))
                        )
                        .animation(.easeInOut(duration: 0.15), value: azimuth)
                        .shadow(color: .blue.opacity(0.5), radius: 8, x: 0, y: 4)
                } else {
                    // 方向不明時のプレースホルダー
                    Image(systemName: "questionmark")
                        .font(.system(size: 40, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 220, height: 220)

            // 距離表示
            VStack(spacing: 8) {
                if let d = distance {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(String(format: "%.2f", d))
                            .font(.system(size: 48, weight: .bold, design: .rounded))
                            .foregroundStyle(.primary)
                        Text("m")
                            .font(.title2)
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Text("---")
                        .font(.system(size: 48, weight: .bold, design: .rounded))
                        .foregroundStyle(.secondary)
                }

                // 方位角（デバッグ用、オプション）
                if let deg = azimuthDegrees {
                    Text(String(format: "方位: %.0f°", deg))
                        .font(.subheadline)
                        .foregroundStyle(.tertiary)
                }
            }
        }
    }
}

/// カスタム矢印形状
struct ArrowShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()

        let width = rect.width
        let height = rect.height

        // 矢印の先端（上）
        path.move(to: CGPoint(x: width / 2, y: 0))

        // 右側の角
        path.addLine(to: CGPoint(x: width, y: height * 0.35))

        // 右側の内側
        path.addLine(to: CGPoint(x: width * 0.65, y: height * 0.35))

        // 右側の棒部分
        path.addLine(to: CGPoint(x: width * 0.65, y: height))

        // 下辺
        path.addLine(to: CGPoint(x: width * 0.35, y: height))

        // 左側の棒部分
        path.addLine(to: CGPoint(x: width * 0.35, y: height * 0.35))

        // 左側の内側
        path.addLine(to: CGPoint(x: 0, y: height * 0.35))

        // 戻る
        path.closeSubpath()

        return path
    }
}

// MARK: - Preview

#Preview("With Direction") {
    ArrowView(azimuth: 0.5, distance: 2.34)
        .padding()
}

#Preview("No Direction") {
    ArrowView(azimuth: nil, distance: nil)
        .padding()
}
