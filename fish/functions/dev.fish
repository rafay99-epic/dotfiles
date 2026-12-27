function dev --description "cd into your code folder or a subdirectory beneath it"
    # Join argv with spaces so `dev full stack` -> ~/Code/full stack.
    cd (string join / (__dev_dir) "$argv")
end

# The folder you chose in the installer. Its answers are saved for bash.
function __dev_dir
    bash -c '. "$HOME/.local/bin/lib/dotfiles-config.sh" && printf %s "$CODE_DIR"' 2>/dev/null; or echo $HOME/Code
end
