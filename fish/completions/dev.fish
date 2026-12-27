# Complete `dev` against the folders in your code folder (one level deep).
functions -q dev # loads dev.fish, which has __dev_dir
function __dev_complete_subdirs
    set -l token (commandline -ct)
    set -l base (__dev_dir)
    for path in $base/$token*/
        # Strip the base prefix and the trailing slash for display.
        set -l rel (string replace -- "$base/" "" "$path")
        echo (string trim --right --chars=/ -- $rel)
    end
end

complete -c dev -f -a "(__dev_complete_subdirs)" -d "project folder"
