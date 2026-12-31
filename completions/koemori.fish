# fish completion for koemori
function __koemori_presets
    koemori presets 2>/dev/null | string sub -s 3 | string replace -r '  — .*$' ''
end
set -l cmds status on off config set devices presets load save delete rename note pin unpin import export backup restore undo redo quit help
set -l keys gainDb agc agcDb nr nrAmount pitch gate gateDb deess deessDb comp compDb compRatio compAtk compRel limiter limiterDb mute source enabled preset
complete -c koemori -f
complete -c koemori -n "not __fish_seen_subcommand_from $cmds" -a "$cmds"
complete -c koemori -n "not __fish_seen_subcommand_from $cmds" -l headless -d 'Run the effects without a window'
complete -c koemori -n "not __fish_seen_subcommand_from $cmds" -l verbose -d 'Also print what Koemori is doing'
complete -c koemori -n "__fish_seen_subcommand_from load save delete rename note pin unpin; and test (count (commandline -opc)) -eq 2" -a "(__koemori_presets)"
complete -c koemori -n "__fish_seen_subcommand_from set config; and test (count (commandline -opc)) -eq 2" -a "$keys"
complete -c koemori -n "__fish_seen_subcommand_from import export backup restore" -F
