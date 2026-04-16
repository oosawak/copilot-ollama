# Ubuntu サーバー向け Copilot CLI + Ollama セットアップ手順書

## 前提条件

- Ubuntu 22.04 / 24.04 LTS
- sudo 権限のあるユーザー
- インターネット接続（初回セットアップ時）
- GPU がある場合は NVIDIA ドライバー導入済み（なくても CPU で動作可）

---

## 1. Ollama のインストール

```bash
curl -fsSL https://ollama.ai/install.sh | sh
```

### 起動確認

```bash
systemctl status ollama
# active (running) であること

# API 疎通確認
curl http://localhost:11434/api/tags
```

### モデルのダウンロード

```bash
# 推奨: 軽量コーディングモデル
ollama pull qwen2.5-coder:7b

# 大きいモデル（GPU メモリに余裕がある場合）
ollama pull qwen3-coder-next:latest
ollama pull gemma4:latest

# インストール済みモデル確認
ollama list
```

---

## 2. 必須ツールのインストール

```bash
sudo apt update
sudo apt install -y curl jq fzf zsh
```

---

## 3. Tailscale のインストール（推奨）

同じ Tailnet 内の Ubuntu / macOS / Windows マシン上の Ollama を候補に出したい場合は、Tailscale を入れておくと便利です。

```bash
curl -fsSL https://tailscale.com/install.sh | sh
sudo tailscale up
```

### 起動確認

```bash
tailscale status
```

> Ubuntu では `tailscale` コマンドがそのまま使われます。macOS のような `/Applications/.../Tailscale` のパス指定は不要です。

---

## 4. GitHub Copilot CLI のインストール

```bash
curl -fsSL https://gh.io/copilot-install | bash
```

### PATH の確認

```bash
# インストール先を確認（通常 ~/.local/bin/copilot）
which copilot || echo "PATH に追加が必要"

# 必要なら追加
echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.bashrc
source ~/.bashrc
```

### ログイン

```bash
copilot
# 初回起動時に /login を実行して GitHub アカウントで認証
```

---

## 5. 環境変数の設定

`~/.bashrc` の末尾に以下を追加:

```bash
cat >> ~/.bashrc << 'EOF'

# ===== Copilot + Ollama (BYOK) =====
export COPILOT_PROVIDER_BASE_URL=http://localhost:11434/v1
export COPILOT_PROVIDER_TYPE=openai
export COPILOT_MODEL=qwen2.5-coder:7b
export COPILOT_PROVIDER_MAX_PROMPT_TOKENS=24000
export COPILOT_PROVIDER_MAX_OUTPUT_TOKENS=4000
EOF

source ~/.bashrc
```

> **注意:** `COPILOT_MODEL` はランチャー起動後に選択したモデルで上書きされます。ここではデフォルト値を置いています。

---

## 6. ランチャースクリプトの配置

```bash
# 例: macOS 側からコピーしてくる
cp /path/to/your/mac/copilot-ollama.sh ~/copilot-ollama.sh
chmod +x ~/copilot-ollama.sh
```

> そのまま同じスクリプトを Ubuntu に持ってきて使えます。  
> Ubuntu では `#!/usr/bin/env zsh` で起動するため、前段の `zsh` インストールが必要です。

もし Ubuntu 上で直接作る場合は、現在使っている `copilot-ollama.sh` の内容をそのまま貼り付けてください。

### エイリアス追加（任意）

```bash
echo "alias copilot-ollama='~/copilot-ollama.sh'" >> ~/.bashrc
source ~/.bashrc
```

### 使い方

```bash
# 標準起動
~/copilot-ollama.sh

# 速度重視プリセット
~/copilot-ollama.sh --fast

# ヘルプ
~/copilot-ollama.sh --help
```

### ランチャーの動作

1. `localhost (127.0.0.1)` を候補に追加
2. Tailscale が使えれば Tailnet 内のノードを列挙
3. ローカルネットワークをスキャン
4. サーバー選択後、そのサーバーの Ollama モデル一覧を取得
5. モデル選択後に Copilot CLI を起動

`--fast` では以下に切り替わります。

| 項目 | 通常 | `--fast` |
|---|---:|---:|
| `COPILOT_PROVIDER_MAX_PROMPT_TOKENS` | 24000 | 8000 |
| `COPILOT_PROVIDER_MAX_OUTPUT_TOKENS` | 4000 | 1000 |

---

## 7. 動作確認

```bash
# Step 1: Ollama が動いているか
curl -s http://localhost:11434/v1/models | jq '.data[].id'

# Step 2: Tailscale が使えるか（任意）
tailscale status

# Step 3: ランチャーで起動
~/copilot-ollama.sh

# Step 4: Copilot 内で確認
# /env で Provider が表示されれば成功
```

---

## 8. トラブルシューティング

### Model not found (HTTP 404)

```bash
# BASE_URL に /v1 がついているか確認
echo $COPILOT_PROVIDER_BASE_URL
# ✅ http://localhost:11434/v1
# ❌ http://localhost:11434
```

### Ollama が起動しない

```bash
sudo systemctl restart ollama
journalctl -u ollama --no-pager -n 20
```

### Tailscale が検出されない

```bash
which tailscale
tailscale status
```

Tailscale が使えない場合でも、ランチャーは `localhost` とローカルネットワークスキャンで候補を探します。

### Copilot CLI が遅い

```bash
# 速度重視プリセットで起動
~/copilot-ollama.sh --fast

# Ollama 側の実行状況確認
ollama ps
```

`ollama run` より Copilot CLI が遅いのは普通です。Copilot CLI は system prompt、ツール定義、会話履歴も一緒に送るため、推論量が増えます。

### GPU が認識されない

```bash
nvidia-smi          # ドライバー確認
ollama run qwen2.5-coder:7b "hello"  # 手動テスト
```

### copilot コマンドが見つからない

```bash
export PATH="$HOME/.local/bin:$PATH"
which copilot
```

---

## 環境変数一覧（リファレンス）

| 変数 | 値 | 説明 |
|---|---|---|
| `COPILOT_PROVIDER_BASE_URL` | `http://localhost:11434/v1` | Ollama の OpenAI 互換エンドポイント |
| `COPILOT_PROVIDER_TYPE` | `openai` | プロバイダー種別 |
| `COPILOT_MODEL` | `qwen2.5-coder:7b` | 使用モデル名（ollama list と一致） |
| `COPILOT_PROVIDER_MAX_PROMPT_TOKENS` | `24000` | プロンプト最大トークン数 |
| `COPILOT_PROVIDER_MAX_OUTPUT_TOKENS` | `4000` | 出力最大トークン数 |
| `COPILOT_OFFLINE` | `true`（任意） | オフラインモードで起動 |
