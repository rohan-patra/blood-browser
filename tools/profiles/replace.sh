# Sourced by generate.sh and update.sh.
#
#   replace_all STAGE ROOT FILE...  puts STAGE/FILE at ROOT/FILE. Each is written beside its destination and renamed
#                                   into place, so none is ever half written.
#   undo_replace                    from the caller's EXIT trap: after a failure or a signal in replace_all, or later
#                                   on, brings back what was there. `replaced=` says that the new files are to stay.
replaced=

replace_all() {
    replace_stage=$1 replace_root=$2
    shift 2
    replace_files="$*"
    for f; do
        mkdir -p "$replace_stage/.old/$(dirname "$f")"
        cp -p "$replace_root/$f" "$replace_stage/.old/$f"
    done
    replaced=1
    for f; do cp "$replace_stage/$f" "$replace_root/$f.new.$$"; done
    for f; do mv -f "$replace_root/$f.new.$$" "$replace_root/$f"; done
}

undo_replace() {
    test -n "$replaced" || return 0
    for f in $replace_files; do
        rm -f "$replace_root/$f.new.$$"
        cmp -s "$replace_stage/.old/$f" "$replace_root/$f" && continue
        cp -p "$replace_stage/.old/$f" "$replace_root/$f.new.$$" && mv -f "$replace_root/$f.new.$$" "$replace_root/$f"
    done
}
