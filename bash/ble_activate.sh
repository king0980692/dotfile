# Source at the Bash prompt, outside the Readline callback.
[[ $- == *i* ]] || return 0
[[ ${BLE_ATTACHED-} ]] && return 0

_blesh_native_editing_mode=emacs
[[ -o vi ]] && _blesh_native_editing_mode=vi

if [[ ! ${BLE_VERSION-} ]]; then
    source -- "$HOME/.local/share/blesh/ble.sh" --attach=none || return
    source "$HOME/.config/bash/ble_config.sh"
    source "$HOME/.config/bash/ble_widget.sh"
    source "$HOME/.config/bash/ble_statusline.sh"
    ble-import integration/zoxide

    # Let ble.sh restore Readline and the terminal. Replace its recovery text
    # with the original input only for the F8 detach path.
    ble/function#copy ble-edit/bind/.check-detach _blesh_check_detach
    ble/function#copy ble-detach/message _blesh_detach_message
    function ble-detach/message {
        if [[ ${_blesh_detach_line+x} ]]; then
            _blesh_detach_message
        else
            _blesh_detach_message "$@"
        fi
    }
    function ble-edit/bind/.check-detach {
        if [[ ! ${_blesh_detach_line+x} || $_ble_edit_detach_flag != detach ]]; then
            _blesh_check_detach "$@"
            return $?
        fi
        _blesh_check_detach "$@" >/dev/null || return
        set -o "$_blesh_native_editing_mode"
        READLINE_LINE=$_blesh_detach_line
        READLINE_POINT=$_blesh_detach_point
        unset _blesh_detach_line _blesh_detach_point
    }
    function ble/widget/leon/detach {
        _blesh_detach_line=$_ble_edit_str
        _blesh_detach_point=$_ble_edit_ind
        ble/widget/execute-command ble-detach
    }
    ble-bind -m emacs -f f8 leon/detach
    ble-bind -m vi_imap -f f8 leon/detach
    ble-bind -m vi_nmap -f f8 leon/detach

    # Keep the existing mode label without forcing the vi module to load early.
    _blesh_vi_normal_label=$'\e[1m-- NORMAL --\e[m'
    blehook/eval-after-load keymap_vi 'bleopt keymap_vi_mode_string_nmap="$_blesh_vi_normal_label"'

    if declare -F __atuin_history >/dev/null; then
        # Interrupt Atuin's suggestion search as soon as another key arrives.
        function ble/complete/auto-complete/source:atuin-history {
            local suggestion
            ble/util/assign suggestion '
                ble/util/conditional-sync \
                    "ATUIN_QUERY=\$_ble_edit_str exec atuin search --cmd-only --limit 1 --search-mode prefix" \
                    "! ble/decode/has-input" 32 progressive-weight' 2>/dev/null || return 1
            [[ $suggestion == "$_ble_edit_str"?* ]] || return 0
            ble/complete/auto-complete/enter h 0 "${suggestion:${#_ble_edit_str}}" '' "$suggestion"
        }
    fi
    if declare -F _atuin_ai_question_mark >/dev/null; then
        ble-bind -m vi_imap -x '?' _atuin_ai_question_mark
    fi

    _blesh_restore_readline() {
        [[ ${_blesh_saved_line+x} ]] || return 0
        ble-edit/content/reset-and-check-dirty "$_blesh_saved_line"
        _ble_edit_ind=$_blesh_saved_point
        unset _blesh_saved_line _blesh_saved_point
    }
    blehook ATTACH+=_blesh_restore_readline
    if command -v curl >/dev/null; then
        _blesh_show_notice
        _blesh_daily_update
    fi
fi

set -o vi
ble-attach
