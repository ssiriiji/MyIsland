#!/bin/sh
# Claude Code's status line. Saves only percentages and reset times for MyIsland, then prints them.
dir="$HOME/Library/Application Support/MyIsland/Agents"
out=$(/usr/bin/jq -r '
  def pct: if type == "number" then . else null end;
  def limit($m): select(type == "object" and (.used_percentage | type) == "number")
    | {minutes: $m, used: .used_percentage, resets: (.resets_at | pct)};
  (.session_id // "" | gsub("[^A-Za-z0-9-]"; "")) as $id
  | (.context_window.used_percentage | pct) as $context
  | [(.rate_limits.five_hour | limit(300)), (.rate_limits.seven_day | limit(10080))] as $limits
  | $id, ({agent: "claude", session: $id, context: $context, limits: $limits} | tojson),
    ([(if $context then "context \($context | round)%" else empty end),
      ($limits[] | "\(if .minutes == 300 then "5h" else "7d" end) \(.used | round)%")] | join(" · "))' 2>/dev/null)
id=$(printf '%s\n' "$out" | sed -n 1p)
json=$(printf '%s\n' "$out" | sed -n 2p)
file="$dir/claude-$id.usage"
# Written only when a number changed, because this runs often.
if [ -d "$dir" ] && [ -n "$id" ] && [ "$json" != "$(cat "$file" 2>/dev/null)" ] && tmp=$(mktemp "$dir/.tmp.XXXXXX"); then
  printf '%s\n' "$json" > "$tmp"
  mv -f "$tmp" "$file"
fi
printf '%s\n' "$out" | sed -n 3p
