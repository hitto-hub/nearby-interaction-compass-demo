# NBI - Nearby Interaction Arrow Demo

iOSのNearby Interaction（UWB）を使用して、近くにいる相手の方向と距離を矢印で表示するデモアプリです。

## 機能

- 📍 **距離表示** - UWBによる高精度な距離測定（数cm精度）
- 🧭 **方向表示** - 相手の方向を矢印でリアルタイム表示
- 📱 **自動接続** - Multipeer Connectivityによる自動ピア検出・接続
- 📷 **カメラアシスト** - UWBで方向が取れない場合のカメラによる補完（オプション）

## 要件

- iOS 16.0以上
- iPhone 11以降（U1/U2チップ搭載デバイス）
- 2台のiPhone（相互通信のため）

## セットアップ

1. このリポジトリをクローン
   ```bash
   git clone https://github.com/hitto-hub/nearby-interaction-compass-demo.git
   cd nbi-arrow-demo

2.	Xcode 16 以降で nbi.xcodeproj（または .xcworkspace）を開く

3.	Target の Signing & Capabilities でチームを設定し、以下を有効化

- `Nearby Interaction`
- （カメラアシストを使う場合）`Camera`
- （必要なら）`Wireless Accessory Configuration`

4.	Info.plist を確認

- `NSNearbyInteractionAllowsMultiplePeersUsageDescription`
- `NSLocalNetworkUsageDescription`
- `NSBonjourServices`
- （カメラアシストを使う場合）`NSCameraUsageDescription`

5.	iPhone 2台を USB で接続し、それぞれの端末をビルドターゲットに選択

6.	両方の iPhone にビルド & インストールして実行

- 2台ともアプリを起動し、「接続する」ボタンをタップ

## 動作確認済みデバイス：

- iPhone 16 <-> iPhone 16 Pro

## 動作しなかったデバイス例：

- iPhone 16 <-> iPhone 14
  (接続はできるが direction が常に nil だった)

## アーキテクチャ

```
nbi/
├── Features/
│   └── NearbyArrow/
│       ├── Models/
│       │   └── NearbyArrowModel.swift    # メインのビジネスロジック
│       ├── Views/
│       │   └── ArrowView.swift           # 矢印UIコンポーネント
│       ├── Services/
│       │   ├── NearbyInteractionService.swift  # NISession管理
│       │   └── MultipeerService.swift          # ピア接続・トークン交換
│       └── Extensions/
│           └── NINearbyObject+Azimuth.swift    # 方位角計算
├── ContentView.swift                     # メイン画面
└── nbiApp.swift                          # アプリエントリーポイント
```

## 技術詳細

### UWB (Ultra-Wideband)

> documentatioonと同じ

| 項目 | 値 |
|------|-----|
| 有効範囲 | 約9m |
| 距離精度 | 数cm |
| 方向取得条件 | デバイス前面±45°以内 |

### Nearby Interaction データ

| プロパティ | 説明 |
|-----------|------|
| `distance` | 相手までの距離（メートル） |
| `direction` | 3D方向ベクトル（UWB） |
| `horizontalAngle` | 水平角（カメラアシスト使用時） |

### カメラアシストについて

カメラアシストは、UWBで方向が取れない場合にカメラで相手のデバイスを認識して方向を補完する機能です。

- **メリット**: UWBだけではカバーしづらい方向や範囲も、カメラの視野内であれば追跡し続けられる
- **デメリット**: 動く相手には不向き（古いデータを保持してしまう）

**推奨**: 動く相手を追跡する場合はカメラアシストをOFFに設定 その場合、方位を取得しずらい（できなかった）

#### 開発での所感

カメラアシストを実際に使ってみて感じたことをまとめます。

##### 期待と現実のギャップ

当初、カメラアシストは「UWBの弱点を補完する万能な機能」だと期待していましたが、実際には**かなり限定的なユースケース向け**であることがわかりました。

##### 問題点

1. **動く相手には使えない**
   - カメラアシストは**静止した対象物（AirTagなど）を想定**した設計
   - 相手が動くと、カメラが見失った時点の古いデータを保持し続ける
   - 結果として距離・方向データが現実と乖離する

2. **カメラで認識できないと意味がない**
   - `horizontalAngle = -999` が頻発（カメラが相手を認識できていない状態）
   - 認識には相手のデバイスがカメラの視野内にある必要がある
   - 暗い場所や障害物があると機能しない

3. **距離データにも影響**
   - カメラアシストON時、距離の更新が遅延・不正確になるケースがあった
   - UWBの生データのみ使用した方が距離は正確

3. **距離データにも影響**
   - カメラアシストON時、以下のような挙動が見られました：
     - 相手が大きく動いた直後、距離表示が 0.5〜10秒程度追従しない
     - 一度見失うと、最後に見えていた距離がそのまま表示され続ける
   - UWBの生データのみを使った方が、距離の更新は安定・高頻度でした。

##### 結論

| ユースケース | カメラアシスト |
|-------------|---------------|
| AirTagのような静止物を探す | ✅ 有効 |
| 人（動く対象）を追跡する | ❌ OFF推奨 |
| リアルタイム性が重要 | ❌ OFF推奨 |

**「探す」アプリのような人追跡アプリを作る場合は、カメラアシストをOFFにしてUWBの生データのみを使用することを強く推奨します。**

Appleのドキュメントにはこの制限が明確に書かれておらず、実際に試してみないとわからない落とし穴でした。

## 必要な権限

- **Nearby Interaction** - 近くのデバイスとの連携
- **Local Network** - Multipeer接続用

`Info.plist` に以下を設定済み：

```xml
<key>NSNearbyInteractionAllowsMultiplePeersUsageDescription</key>
<string>近くの相手の方向を表示するために使用します</string>
<key>NSLocalNetworkUsageDescription</key>
<string>近くのデバイスと接続するために使用します</string>
<key>NSBonjourServices</key>
<array>
    <string>_niarrow._tcp</string>
    <string>_niarrow._udp</string>
</array>
```

## 使い方

1. 2台のiPhoneでアプリを起動
2. 両方で「接続する」ボタンをタップ
3. 自動的に接続され、矢印が相手の方向を指します
4. 距離がメートル単位で表示されます
