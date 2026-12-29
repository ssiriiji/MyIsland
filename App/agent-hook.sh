#!/bin/sh
# Called by Claude Code and Codex. Saves only the event, session, folder and time for MyIsland.
# Prompts, commands and replies are never written anywhere. It makes no decisions and always succeeds.
# For Codex it also saves the usage percentages, the only thing it takes from the session log.
dir="$HOME/Library/Application Support/MyIsland/Agents"
if [ -d "$dir" ]; then
  input=$(cat)
  out=$(printf '%s' "$input" | /usr/bin/jq -r --arg agent "$1" --argjson time "$(date +%s)" '
    select(.agent_id == null or .hook_event_name == "PermissionRequest")
    | (.session_id // "" | gsub("[^A-Za-z0-9-]"; "")) as $id | select($id != "")
    | $id, ({agent: $agent, session: $id, event: .hook_event_name, cwd: (.cwd // ""), time: $time} | tojson)' 2>/dev/null)
  if [ -n "$out" ] && tmp=$(mktemp "$dir/.tmp.XXXXXX"); then
    printf '%s\n' "$out" | tail -n 1 > "$tmp"
    mv -f "$tmp" "$dir/$1-$(printf '%s\n' "$out" | head -n 1).json"
  fi
  log=$(printf '%s' "$input" | /usr/bin/jq -r '.transcript_path // empty' 2>/dev/null)
  if [ "$1" = codex ] && [ -n "$out" ] && [ -f "$log" ]; then
    id=$(printf '%s\n' "$out" | head -n 1)
    usage=$(tail -c 400000 "$log" | grep '"token_count"' | tail -n 1 | /usr/bin/jq -c --arg id "$id" '
      select(.payload.type == "token_count") | .payload
      | {agent: "codex", session: $id,
         context: (if (.info.model_context_window // 0) > 0 and .info.last_token_usage.total_tokens
                   then ([100, 100 * .info.last_token_usage.total_tokens / .info.model_context_window] | min) else null end),
         limits: [(.rate_limits.primary, .rate_limits.secondary) | select(type == "object" and .used_percent != null)
                  | {minutes: .window_minutes, used: .used_percent, resets: .resets_at}]}' 2>/dev/null)
    if [ -n "$usage" ] && tmp=$(mktemp "$dir/.tmp.XXXXXX"); then
      printf '%s\n' "$usage" > "$tmp"
      mv -f "$tmp" "$dir/codex-$id.usage"
    fi
  fi
fi
# Codex expects JSON when a turn ends.
if [ "$1" = codex ]; then echo '{}'; fi
exit 0
