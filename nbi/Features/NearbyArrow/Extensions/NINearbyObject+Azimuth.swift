//
//  NINearbyObject+Azimuth.swift
//  nbi
//
//  Created by hitto on 2025/11/28.
//

import NearbyInteraction

extension NINearbyObject {
    /// デバイス正面を 0rad とした左右方向の角度
    /// horizontalAngle があればそれを使い、無ければ direction ベクトルから算出
    var azimuth: Float? {
        // iOS 17 以降は horizontalAngle が生えてるのでそれを優先
        if let horizontalAngle {
            return horizontalAngle
        }
        // 無い場合は direction ベクトルから計算
        guard let direction else { return nil }
        // device 座標の x 軸が左右なので、それを使ってざっくり方位角にする
        return asin(direction.x)
    }
}
