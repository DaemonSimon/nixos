# modules/home/update-preview.nix
# update-preview: shows which packages a flake update would change (biggest first). Runs as user, no root.
{ pkgs, ... }:
let
  update-preview = pkgs.writeShellScriptBin "update-preview" ''
    set -u
    export PATH=${pkgs.lib.makeBinPath [ pkgs.nix pkgs.jq pkgs.rsync pkgs.coreutils pkgs.gnugrep ]}:$PATH
    out="''${XDG_CACHE_HOME:-$HOME/.cache}/update-preview.json"
    mkdir -p "$(dirname "$out")"
    tmp=$(mktemp -d)
    trap 'chmod -R u+w "$tmp" 2>/dev/null; rm -rf "$tmp"' EXIT
    for d in old new; do
      mkdir "$tmp/$d"
      rsync -a --exclude=.git --exclude=result "''${UPDATE_PREVIEW_SRC:-/etc/nixos}/" "$tmp/$d/"
    done
    tok=$(gh auth token 2>/dev/null || true)
    nix ''${tok:+--option access-tokens "github.com=$tok"} flake update --flake "path:$tmp/new" >&2 || exit 1

    APPLY='c: let
      pk = c.environment.systemPackages ++ c.home-manager.users.simon.home.packages;
      r = p: let n = p.name or ""; d = builtins.parseDrvName n; in {
        name = p.pname or d.name; version = p.version or d.version; out = p.outPath; };
      t = map (p: builtins.tryEval (let v = r p; in builtins.deepSeq v v)) pk;
    in map (x: x.value) (builtins.filter (x: x.success) t)'

    ev() { nix eval --json "path:$1#nixosConfigurations.nixos.config" --apply "$APPLY"; }
    ev "$tmp/old" > "$tmp/old.json" || exit 1
    ev "$tmp/new" > "$tmp/new.json" || exit 1

    # changed / new / removed (by name)
    jq -n --slurpfile o "$tmp/old.json" --slurpfile n "$tmp/new.json" '
      def idx: reduce .[] as $p ({}; .[$p.name] = $p);
      ($o[0]|idx) as $O | ($n[0]|idx) as $N
      | [ $N | to_entries[] | select(($O[.key].version // null) != .value.version)
          | {name: .key, old: ($O[.key].version // null), new: .value.version, out: .value.out} ]
        + [ $O | to_entries[] | select($N[.key] == null)
          | {name: .key, old: .value.version, new: null, out: null} ]' > "$tmp/ch.json"

    # sizes from the binary cache (no download); unknown for unfree / uncached
    : > "$tmp/sized.jsonl"
    jq -c '.[]' "$tmp/ch.json" | while read -r row; do
      p=$(jq -r '.out // empty' <<<"$row")
      sz=null
      if [ -n "$p" ]; then
        s=$(nix path-info --json --store https://cache.nixos.org "$p" 2>/dev/null \
            | jq -r 'if type=="array" then .[0] else (to_entries[0].value) end | .narSize // empty' 2>/dev/null)
        [ -n "$s" ] && sz=$s
      fi
      jq -c --argjson s "$sz" 'del(.out) + {size: $s}' <<<"$row" >> "$tmp/sized.jsonl"
    done

    jq -s --argjson now "$(date +%s)" '
      {generated: $now,
       changes: (sort_by([(if .size == null then 1 else 0 end), -(.size // 0), .name])),
       total: length}' "$tmp/sized.jsonl" > "$out.tmp" && mv "$out.tmp" "$out"
  '';
in
{
  home.packages = [ update-preview ];
}
