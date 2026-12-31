_koemori_presets() { koemori presets 2>/dev/null | sed 's/^..//; s/  — .*//'; }
_koemori() {
    local cur=${COMP_WORDS[COMP_CWORD]} cmd=${COMP_WORDS[1]} IFS=$'\n' words=""
    COMPREPLY=()
    if [ "$COMP_CWORD" -eq 1 ]; then
        words=$(printf '%s\n' status on off config set devices presets load save delete rename note pin unpin \
            import export backup restore undo redo quit help --headless --verbose)
    elif [ "$COMP_CWORD" -eq 2 ]; then
        case $cmd in
            load|save|delete|rename|note|pin|unpin) words=$(_koemori_presets) ;;
            set|config) words=$(printf '%s\n' gainDb agc agcDb nr nrAmount pitch gate gateDb deess deessDb comp compDb compRatio \
                compAtk compRel limiter limiterDb mute source enabled preset) ;;
            import|export|backup|restore) COMPREPLY=($(compgen -f -- "$cur")); return ;;
        esac
    elif [ "$COMP_CWORD" -eq 3 ] && [[ $cmd = set || $cmd = config ]]; then
        case ${COMP_WORDS[2]} in
            source) words=$(echo auto; koemori devices 2>/dev/null | tail -n +2 | cut -f1) ;;
            preset) words=$(_koemori_presets) ;;
            agc|nr|gate|deess|comp|limiter|mute|enabled) words=$(printf 'on\noff') ;;
        esac
    fi
    local w
    for w in $words; do [[ $w = "$cur"* ]] && COMPREPLY+=("$(printf %q "$w")"); done
}
complete -F _koemori koemori
