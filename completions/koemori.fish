complete -c koemori -f
for c in status on off config devices presets load save delete rename import export backup restore undo redo quit help; complete -c koemori -a $c; end
complete -c koemori -a load -d 'Preset' -xa '(koemori presets 2>/dev/null)'
