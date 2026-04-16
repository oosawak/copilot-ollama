# Copilot CLI + Ollama Server Launcher

A powerful launcher script for **GitHub Copilot CLI** that seamlessly connects to local or remote **Ollama LLM servers**. Features automatic server discovery via Tailscale or local network scanning.

Perfect for developers who want AI-powered coding assistance without relying on cloud services.

## Features

✨ **Auto-Discovery**
- Automatically discovers Ollama servers from Tailscale network
- Falls back to local network scanning (localhost + mDNS/Bonjour)
- Deduplicates server listings

🔗 **Tailscale Integration**
- Connect to Ollama servers across your Tailnet
- Works on macOS and Ubuntu
- Supports both direct Tailscale command and app integration

🎯 **Interactive Selection**
- Choose Ollama server from a clean, formatted list
- Select specific model per server
- Uses `fzf` for modern UI (falls back to standard menu)

⚡ **Performance Modes**
- **Standard mode**: Full context (24k/4k tokens)
- **`--fast` mode**: Speed-optimized (8k/1k tokens) for rapid iteration

🔄 **Smart Retry Logic**
- Automatically retries server selection if Ollama is unavailable
- Continues to next server if connection fails

📱 **Cross-Platform**
- macOS (Intel/Apple Silicon)
- Ubuntu 22.04+ LTS

## Quick Start

### Installation

1. Clone or download `copilot-ollama.sh`
2. Make it executable:
   ```bash
   chmod +x copilot-ollama.sh
   ```
3. Add to `$PATH` or run with `./copilot-ollama.sh`

### Usage

```bash
# Standard mode (full context)
./copilot-ollama.sh

# Speed-focused mode (reduced tokens)
./copilot-ollama.sh --fast

# Show help
./copilot-ollama.sh --help
```

### What Happens

1. Script searches for Ollama servers:
   - Tailscale nodes (if Tailscale is running)
   - Local network scan (localhost, common ports)
2. Displays a deduplicated list with server details
3. You select a server with arrow keys + Enter
4. Shows available models on that server
5. You select a model
6. Launches Copilot CLI with the selected server as LLM provider

## Requirements

### Core Requirements
- **Copilot CLI** - GitHub Copilot subscription
- **zsh** - Script written for zsh (not bash)
- **curl** - For Ollama API calls
- **jq** - For JSON parsing
- **fzf** - For interactive menu (optional; uses `select` if unavailable)

### LLM Setup
- **Ollama** - Running locally or accessible on your network
- **Ollama models** - At least one model downloaded (e.g., `qwen2.5-coder:7b`)

### Optional
- **Tailscale** - For network discovery across devices
  - macOS: Install via Homebrew or official app
  - Ubuntu: Install from official repository

## Platform-Specific Setup

### macOS

1. Install dependencies:
   ```bash
   brew install zsh curl jq fzf ollama
   ```

2. Ensure zsh is your shell:
   ```bash
   echo $SHELL
   # Should output: /bin/zsh or similar
   ```

3. Start Ollama:
   ```bash
   # Via Homebrew (background service)
   brew services start ollama
   
   # Or manually
   ollama serve
   ```

4. Pull a model:
   ```bash
   ollama pull qwen2.5-coder:7b
   ```

5. (Optional) Install Tailscale:
   ```bash
   brew install tailscale
   tailscale up
   ```

### Ubuntu (22.04 / 24.04 LTS)

See **[Ubuntu Setup Guide](docs/ubuntu-copilot-ollama-setup.md)** for detailed instructions including:
- Ollama installation via official script
- Tailscale setup
- GPU support (NVIDIA)
- Systemd service configuration
- Troubleshooting

## Environment Setup

The script reads environment variables to configure Copilot CLI:

```bash
export COPILOT_PROVIDER_BASE_URL=http://localhost:11434/v1
export COPILOT_PROVIDER_TYPE=openai
export COPILOT_MODEL=qwen2.5-coder:7b
```

These are typically set in your shell profile (`~/.zshrc`):

```bash
# ~/.zshrc
export COPILOT_PROVIDER_BASE_URL=http://localhost:11434/v1
export COPILOT_PROVIDER_TYPE=openai
export COPILOT_MODEL=qwen2.5-coder:7b
```

Then launch Copilot from the repo directory:

```bash
./copilot-ollama.sh --fast
```

## Server Discovery Process

### Tailscale Discovery
If Tailscale is running:
- Calls `tailscale status` (macOS) or `tailscale` command (Ubuntu)
- Parses output for nodes and their IP addresses
- Attempts to connect to port 11434 on each node

### Local Network Scanning
Fallback mechanism:
- Checks localhost (127.0.0.1)
- Scans common local addresses for Ollama API
- Uses mDNS/Bonjour resolution if available

### Deduplication
- Maintains a unique server list by IP + hostname
- Preserves order: Tailscale nodes first, then local
- Shows icon indicators:
  - 🆃 = Tailscale
  - 🔎 = Local network scan

## Performance Tips

### Speed Optimization
- Use `--fast` mode for faster response times
- Reduces token limits from 24k/4k to 8k/1k
- Best for quick refactoring or question-answering

### Token Limits
You can modify token limits in `copilot-ollama.sh`:

```bash
# Standard mode (around line 237)
local max_tokens=24000
local top_p=4000

# Fast mode (around line 240)
local max_tokens=8000
local top_p=1000
```

### Model Selection
Choose models based on your needs:
- **Lightweight**: `qwen2.5-coder:7b` - Fast, good for code
- **Standard**: `qwen3-coder-next:latest` - Better quality, slower
- **Large**: `qwen2.5-coder:32b` - Best quality, requires more VRAM

## Troubleshooting

### "Ollama service not running"
```bash
# macOS
brew services list ollama
brew services start ollama

# Ubuntu
systemctl status ollama
sudo systemctl start ollama
```

### Script hangs on server selection
- Ensure `fzf` is installed or revert to standard menu
- Check network connectivity to servers
- Verify firewall rules (port 11434)

### Slow responses from Copilot
- Reduce token limits with `--fast` mode
- Try a smaller model (7B instead of 32B)
- Check system resources: `top` or `Activity Monitor`

### Tailscale discovery not working
- Verify Tailscale is running: `tailscale status`
- Check connectivity to Tailnet: `ping <tailscale-ip>`
- Ensure Ollama is accessible on remote nodes on port 11434

See **[Ubuntu Setup Guide](docs/ubuntu-copilot-ollama-setup.md)** for additional Ubuntu-specific troubleshooting.

## Configuration Files

```
.
├── README.md                              # This file
├── copilot-ollama.sh                      # Main launcher script
└── docs/
    └── ubuntu-copilot-ollama-setup.md     # Ubuntu setup guide
```

## Examples

### Example 1: Local Development
```bash
# Terminal 1: Start Ollama
ollama serve

# Terminal 2: Launch Copilot with model selector
./copilot-ollama.sh --fast
# Select: localhost → qwen2.5-coder:7b
```

### Example 2: Tailscale Network
```bash
# Tailscale is running, connects to multiple machines
./copilot-ollama.sh

# Select: m4mini (tailscale) → qwen2.5-coder:7b
# Now using Ollama on your m4mini Mac mini
```

### Example 3: Fastest Iteration
```bash
# Use fast mode with reduced tokens
./copilot-ollama.sh --fast

# Great for debugging, refactoring, quick questions
```

## Architecture

The script follows this flow:

```
┌─────────────────────────────────┐
│  Start copilot-ollama.sh        │
└──────────────┬──────────────────┘
               │
       ┌───────▼────────┐
       │ Parse arguments│ (--fast, --help)
       └───────┬────────┘
               │
  ┌────────────┴────────────┐
  │                         │
  ▼                         ▼
Tailscale scan      Local network scan
  │                         │
  └────────────┬────────────┘
               │
       ┌───────▼─────────┐
       │ Deduplicate    │
       │ & Format list  │
       └───────┬─────────┘
               │
       ┌───────▼─────────────┐
       │ User selects server │
       └───────┬─────────────┘
               │
       ┌───────▼────────────┐
       │ Check Ollama alive │ (retry if fails)
       └───────┬────────────┘
               │
       ┌───────▼────────────┐
       │ Show model list    │
       └───────┬────────────┘
               │
       ┌───────▼────────────┐
       │ User selects model │
       └───────┬────────────┘
               │
       ┌───────▼─────────────────────┐
       │ Set env vars:              │
       │ COPILOT_PROVIDER_BASE_URL   │
       │ COPILOT_PROVIDER_TYPE       │
       │ COPILOT_MODEL              │
       └───────┬─────────────────────┘
               │
       ┌───────▼──────────┐
       │ Launch copilot   │
       └──────────────────┘
```

## System Requirements

| Component | macOS | Ubuntu |
|-----------|-------|--------|
| OS | 10.15+ | 22.04 LTS+ |
| Shell | zsh | zsh |
| Dependencies | curl, jq, fzf | curl, jq, fzf |
| Ollama | Local or remote | Local or remote |
| Tailscale | Optional | Optional |

## Contributing

Found a bug or have an idea? Feel free to open an issue or submit a pull request.

## License

MIT License - feel free to use and modify

## Related Projects

- [GitHub Copilot CLI](https://github.com/github/copilot-cli)
- [Ollama](https://ollama.com) - Local LLM runtime
- [Tailscale](https://tailscale.com) - Zero-config VPN
- [fzf](https://github.com/junegunn/fzf) - Command-line fuzzy finder

## Support

For issues or questions:
1. Check the [Ubuntu Setup Guide](docs/ubuntu-copilot-ollama-setup.md)
2. Verify your Ollama setup with `curl http://localhost:11434/api/tags`
3. Test Tailscale connectivity with `tailscale status`
4. Run with `--help` to see usage options

---

**Happy coding with local LLMs! 🚀**
