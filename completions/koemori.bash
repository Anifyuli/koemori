_koemori() {
    local cur prev
    COMPREPLY=()
    cur="${COMP_WORDS[COMP_CWORD]}"
    prev="${COMP_WORDS[COMP_CWORD-1]}"
    case "$prev" in
        load|save|set) COMPREPLY=( $(compgen -W "Natural Clean Podcast Gaming Quiet Loud Soft" -- "$cur") ); return ;;
        devices) COMPREPLY=( $(koemori devices 2>/dev/null | tail -n +2 | awk '{print $1}') ); return ;;
    esac
    case "$cur" in
        -*) COMPREPLY=( $(compgen -W "--help --verbose" -- "$cur") ) ;;
        *) COMPREPLY=( $(compgen -W "status on off load save set config devices backup restore show quit" -- "$cur") ) ;;
    esac
}
complete -F _koemori koemori
