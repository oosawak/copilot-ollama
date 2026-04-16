#!/usr/bin/env zsh
# Copilot launcher with Ollama server and model selector
# 
# Usage: ./copilot-ollama.sh [OPTIONS]
# 
# Options:
#   --fast         Use a speed-focused token preset
#   --help         Show this help message

set -e

# Parse arguments
ENABLE_SCAN=true
FAST_MODE=false
for arg in "$@"; do
  case "$arg" in
    --fast)
      FAST_MODE=true
      ;;
    --help)
      head -n 15 "$0" | tail -n 14
      exit 0
      ;;
  esac
done

# Find tailscale command
TAILSCALE_CMD=""
if [ -x "/Applications/Tailscale.app/Contents/MacOS/Tailscale" ]; then
  TAILSCALE_CMD="/Applications/Tailscale.app/Contents/MacOS/Tailscale"
elif command -v tailscale &> /dev/null; then
  TAILSCALE_CMD="tailscale"
fi

# Check if Ollama server is running
check_ollama_server() {
  local host="$1"
  curl -s --connect-timeout 1 --max-time 2 "http://${host}:11434/api/tags" > /dev/null 2>&1
}

# Emit display label and actual connect host separated by a tab.
print_server_entry() {
  local icon="$1"
  local label="$2"
  local host="$3"
  printf "%s   %s\t%s\n" "$icon" "$label" "$host"
}

# Get Tailscale nodes (including self)
get_tailscale_nodes() {
  if [ -z "$TAILSCALE_CMD" ]; then
    return 1
  fi
  
  if ! "$TAILSCALE_CMD" status &> /dev/null; then
    return 1
  fi
  
  # Parse tailscale status output (text format)
  # Format: IP    hostname    user    status    ...
  "$TAILSCALE_CMD" status 2>/dev/null | awk '
    NF > 1 {
      icon = "\033[36m🆃\033[0m"
      label = $2 " (" $1 ")"
      host = (NR == 1 ? "127.0.0.1" : $1)
      printf "%s   %s\t%s\n", icon, label, host
    }
  '
}

# Local entry for the current machine.
get_local_server() {
  if check_ollama_server "127.0.0.1"; then
    print_server_entry "🔎" "localhost (127.0.0.1)" "127.0.0.1"
  fi
}

# Scan local network
scan_local_network() {
  local current_ip
  
  # Get current IP
  if command -v ifconfig &> /dev/null; then
    current_ip=$(ifconfig 2>/dev/null | grep -A1 "^en" | grep "inet " | head -1 | awk '{print $2}' || echo "127.0.0.1")
  elif command -v ip &> /dev/null; then
    current_ip=$(ip route get 1 | awk '{print $(NF-2); exit}' 2>/dev/null || echo "127.0.0.1")
  else
    current_ip="127.0.0.1"
  fi
  
  local subnet="${current_ip%.*}"
  
  # Check localhost first
  if check_ollama_server "localhost"; then
    print_server_entry "🔎" "localhost (127.0.0.1)" "127.0.0.1"
  fi
  
  # Check 127.0.0.1
  if check_ollama_server "127.0.0.1"; then
    print_server_entry "🔎" "127.0.0.1 (127.0.0.1)" "127.0.0.1"
  fi
  
  # Scan subnet
  for i in {2..254}; do
    local host="${subnet}.${i}"
    if check_ollama_server "$host" 2>/dev/null; then
      print_server_entry "🔎" "${host} (${host})" "$host"
    fi
  done
}

# Main discovery
discover_servers() {
  local tailscale_nodes
  local servers=()
  local -A seen_servers
  local deduped_servers=()

  local localhost_entry
  localhost_entry=$(get_local_server)
  if [ -n "$localhost_entry" ]; then
    servers+=("$localhost_entry")
  fi
  
  # Try Tailscale first
  if tailscale_nodes=$(get_tailscale_nodes); then
    printf "Tailscale:\n" >&2
    while IFS= read -r node; do
      local host="${node#*$'\t'}"
      if check_ollama_server "$host" 2>/dev/null; then
        servers+=("$node")
      fi
    done <<< "$tailscale_nodes"
  else
    printf "Tailscale: not available\n" >&2
  fi
  
  # Local network scan (if enabled)
  if [ "$ENABLE_SCAN" = true ]; then
    printf "Local scan:\n" >&2
    while IFS= read -r server; do
      servers+=("$server")
    done < <(scan_local_network)
  fi

  for server in "${servers[@]}"; do
    if [ -n "$server" ] && [ -z "${seen_servers[$server]}" ]; then
      seen_servers[$server]=1
      deduped_servers+=("$server")
    fi
  done
  
  # Output servers only (to stdout)
  printf '%s\n' "${deduped_servers[@]}"
}

# Discover servers
printf "\n"
SERVERS=("${(f)$(discover_servers)}")
printf "\n"

if [ ${#SERVERS[@]} -eq 0 ]; then
  printf "No Ollama servers found\n"
  printf "Starting without custom models...\n"
  unset COPILOT_PROVIDER_BASE_URL COPILOT_PROVIDER_TYPE COPILOT_MODEL COPILOT_PROVIDER_MAX_PROMPT_TOKENS COPILOT_PROVIDER_MAX_OUTPUT_TOKENS
  exec copilot --resume
fi

# Select server and model loop
while true; do
  # Select server
  printf "Select an Ollama server:\n"
  printf "(Use arrow keys to navigate, Enter to select, Ctrl+C to cancel)\n\n"

  SELECTED_SERVER=""
  if command -v fzf &> /dev/null; then
    SELECTED_SERVER=$(printf '%s\n' "${SERVERS[@]}" | fzf --ansi --height 50% --reverse --bind "esc:abort" --delimiter=$'\t' --with-nth=1 2>/dev/null) || SELECTED_SERVER=""
  else
    select SELECTED_SERVER in "${SERVERS[@]}" "Cancel"; do
      if [ $? -ne 0 ] || [ "$SELECTED_SERVER" = "Cancel" ]; then
        SELECTED_SERVER=""
      fi
      [ -n "$SELECTED_SERVER" ] && [ "$SELECTED_SERVER" != "Cancel" ] && break
    done
  fi

  if [ -z "$SELECTED_SERVER" ]; then
    printf "Cancelled. Using standard GitHub models...\n"
    unset COPILOT_PROVIDER_BASE_URL COPILOT_PROVIDER_TYPE COPILOT_MODEL COPILOT_PROVIDER_MAX_PROMPT_TOKENS COPILOT_PROVIDER_MAX_OUTPUT_TOKENS
    exec copilot --resume
  fi

  SELECTED_LABEL="${SELECTED_SERVER%%$'\t'*}"
  SELECTED_HOST="${SELECTED_SERVER#*$'\t'}"

  printf "\nSelected: %s\n\n" "$SELECTED_LABEL"

  # Fetch models
  printf "Fetching models...\n"
  MODELS=$(curl -s "http://${SELECTED_HOST}:11434/api/tags" | jq -r '.models[].name' 2>/dev/null)

  if [ -z "$MODELS" ]; then
    printf "Error: Ollama is not running or has no models on this server\n"
    printf "Returning to server selection...\n\n"
    continue
  fi

  # Convert to array
  MODELS_ARRAY=("${(f)MODELS}")
  MODELS_ARRAY=("Use GitHub models (no custom LLM)" "${MODELS_ARRAY[@]}")

  printf "\nSelect a model:\n"
  printf "(Use arrow keys to navigate, Enter to select, Ctrl+C to cancel)\n\n"

  SELECTED=""
  if command -v fzf &> /dev/null; then
    SELECTED=$(printf '%s\n' "${MODELS_ARRAY[@]}" | fzf --height 50% --reverse --bind "esc:abort" 2>/dev/null) || SELECTED=""
  else
    select SELECTED in "${MODELS_ARRAY[@]}" "Cancel"; do
      if [ $? -ne 0 ] || [ "$SELECTED" = "Cancel" ]; then
        SELECTED=""
      fi
      [ -n "$SELECTED" ] && [ "$SELECTED" != "Cancel" ] && break
    done
  fi

  if [ -z "$SELECTED" ] || [ "$SELECTED" = "Use GitHub models (no custom LLM)" ]; then
    printf "Using standard GitHub models...\n"
    unset COPILOT_PROVIDER_BASE_URL COPILOT_PROVIDER_TYPE COPILOT_MODEL COPILOT_PROVIDER_MAX_PROMPT_TOKENS COPILOT_PROVIDER_MAX_OUTPUT_TOKENS
    exec copilot --resume
  fi

  # All good - break out of loop
  break
done

# Configure Copilot
export COPILOT_PROVIDER_BASE_URL="http://${SELECTED_HOST}:11434/v1"
export COPILOT_PROVIDER_TYPE=openai
export COPILOT_MODEL="$SELECTED"

if [ "$FAST_MODE" = true ]; then
  export COPILOT_PROVIDER_MAX_PROMPT_TOKENS=${COPILOT_PROVIDER_MAX_PROMPT_TOKENS:-8000}
  export COPILOT_PROVIDER_MAX_OUTPUT_TOKENS=${COPILOT_PROVIDER_MAX_OUTPUT_TOKENS:-1000}
else
  export COPILOT_PROVIDER_MAX_PROMPT_TOKENS=${COPILOT_PROVIDER_MAX_PROMPT_TOKENS:-24000}
  export COPILOT_PROVIDER_MAX_OUTPUT_TOKENS=${COPILOT_PROVIDER_MAX_OUTPUT_TOKENS:-4000}
fi

printf "\nStarting Copilot\n"
printf "  Server: %s\n" "$SELECTED_LABEL"
printf "  Model: %s\n" "$SELECTED"
if [ "$FAST_MODE" = true ]; then
  printf "  Mode: fast\n"
fi
printf "  Tokens: %d / %d\n\n" "$COPILOT_PROVIDER_MAX_PROMPT_TOKENS" "$COPILOT_PROVIDER_MAX_OUTPUT_TOKENS"

exec copilot --resume
