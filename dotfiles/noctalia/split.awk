# Noctalia's merged export writes one setting per line. Keep each table
# header with its keys, including repeated [[capsule_group]] entries.
/^[[:space:]]*\[/ {
    header = $0
    section = $1
    host = section ~ /^\[(accessibility|lockscreen_widgets|desktop_widgets)(\.|\])/ ||
           section ~ /^\[(bar\.[^.]+\.monitor|wallpaper\.monitors?)\./
    printed[shared] = printed[profile] = 0
    next
}

NF {
    localKey = (section == "[bar.default]" && $1 ~ /^(position|margin_ends|thickness|padding|font_scale)$/) ||
               (section == "[widget.audio_visualizer]" && $1 == "width") ||
               (section == "[notification]" && $1 == "monitors") ||
               (section == "[hooks]" && $1 == "wallpaper_changed")
    file = (host || localKey) ? profile : shared
    if (!printed[file]++) {
        if (started[file]++) print "" > file
        if (header != "") print header > file
    }
    print > file
}
