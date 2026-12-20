# Helper function to list existing sandboxes
function __fish_sbx_sandboxes
    set -q XDG_CONFIG_HOME || set XDG_CONFIG_HOME $HOME/.config
    path filter -d $XDG_CONFIG_HOME/sbx/containers/* | path basename
end

# Helper function to list running sandboxes and their PIDs
function __fish_sbx_running
    sbx ps 2>/dev/null | tail -n +2 | while read -l pid name
        printf '%s\t%s\n' $name $pid $pid $name
    end
end

# Helper function to list templates or images, <name>.yml or
# <name>/config.yml, the user's and those installed with sbx
function __fish_sbx_configs -a kind
    set -q XDG_CONFIG_HOME || set XDG_CONFIG_HOME $HOME/.config
    set -l lib (path resolve (command -s sbx) | path dirname)
    test -d $lib/../lib/sbx && set lib $lib/../lib/sbx # Else a checkout
    set -l files $XDG_CONFIG_HOME/sbx/$kind/{*.yml,*/config.yml} \
        $lib/$kind/{*.yml,*/config.yml} # No error if none
    string replace -r '(/config)?\.yml$' '' $files | path basename | sort -u
end

# Helper function to list the rules available
function __fish_sbx_rules
    sbx list-rules 2>/dev/null | string replace -r ' .*' ''
end

# Helper function to count the subcommand's arguments before the cursor,
# without options and their values
function __fish_sbx_nargs
    set -l n -1 # The subcommand
    set -l skip 0
    for arg in (commandline -opc)[2..-1]
        if test $skip = 1
            set skip 0
            continue
        end
        switch $arg
            case -t --template -r --rule -c --config -C --command --cgroup-parent --usage
                set skip 1
            case '-*'
            case '*'
                set n (math $n + 1)
        end
    end
    echo $n
end

# Common options
complete -f -c sbx -s h -l help -d 'Display help and exit'
complete -f -c sbx -s v -l verbose -d 'Enable verbose logging' -n __fish_use_subcommand

# Subcommands
complete -x -c sbx -n __fish_use_subcommand -a create -d 'Create a new sandbox'
complete -x -c sbx -n __fish_use_subcommand -a delete -d 'Delete an existing sandbox'
complete -x -c sbx -n __fish_use_subcommand -a edit -d 'Edit sandbox config'
complete -x -c sbx -n __fish_use_subcommand -a list -d 'List existing sandboxes'
complete -x -c sbx -n __fish_use_subcommand -a list-rules -d 'List available rules'
complete -x -c sbx -n __fish_use_subcommand -a ps -d 'List running sandboxes'
complete -x -c sbx -n __fish_use_subcommand -a rename -d 'Rename an existing sandbox'
complete -x -c sbx -n __fish_use_subcommand -a run -d 'Run an existing sandbox'
complete -x -c sbx -n __fish_use_subcommand -a show -d 'Print sandbox config and exit'
complete -x -c sbx -n __fish_use_subcommand -a update -d 'Update the images a sandbox binds, e.g. its program'
complete -x -c sbx -n __fish_use_subcommand -a image -d 'Manage images'
complete -x -c sbx -n __fish_use_subcommand -a grant -d 'List, revoke or edit grants'
complete -x -c sbx -n __fish_use_subcommand -a enter -d 'Enter a running sandbox'
complete -x -c sbx -n __fish_use_subcommand -a template -d 'Create a template from an existing sandbox'

# 'create': options, a new name, then the command and its arguments
complete -x -c sbx -n '__fish_seen_subcommand_from create' -s r -l rule -d 'Rule or rules to apply, in addition to the template\'s' -a '(__fish_sbx_rules)'
complete -r -c sbx -n '__fish_seen_subcommand_from create' -s t -l template -d 'Template to import, or a path' -a '(__fish_sbx_configs templates)'
complete -f -c sbx -n '__fish_seen_subcommand_from create; and test (__fish_sbx_nargs) = 0'
complete -x -c sbx -n '__fish_seen_subcommand_from create; and test (__fish_sbx_nargs) = 1' -a '(__fish_complete_command)'

# Options for 'delete' and 'template'
complete -f -c sbx -n '__fish_seen_subcommand_from delete' -s f -l force -d 'Delete without asking'
complete -f -c sbx -n '__fish_seen_subcommand_from template' -s f -l force -d 'Overwrite existing template'

# Options for 'list-rules'
complete -r -c sbx -n '__fish_seen_subcommand_from list-rules' -s c -l config -d 'Template or path to list the rules of' -a '(__fish_sbx_configs templates)'

# Options for 'run'
complete -x -c sbx -n '__fish_seen_subcommand_from run' -s C -l command -d 'Override the sandbox command' -a '(__fish_complete_command)'
complete -r -c sbx -n '__fish_seen_subcommand_from run' -l cgroup-parent -d 'cgroup to create the run\'s cgroup in'
complete -r -c sbx -n '__fish_seen_subcommand_from run' -l usage -d 'Write the run\'s resource usage to this file'

# Subcommands that take a sandbox name first
for cmd in delete edit rename run show template update
    complete -x -c sbx -n "__fish_seen_subcommand_from $cmd; and test (__fish_sbx_nargs) = 0" -a "(__fish_sbx_sandboxes)" -d Sandbox
end

# 'image': its subcommand, then image names
complete -x -c sbx -n '__fish_seen_subcommand_from image; and test (__fish_sbx_nargs) = 0' -a update -d 'Install or update images'
complete -x -c sbx -n '__fish_seen_subcommand_from image; and test (__fish_sbx_nargs) = 0' -a list -d 'List images, installed or defined'
complete -x -c sbx -n '__fish_seen_subcommand_from image; and test (__fish_sbx_nargs) = 0' -a delete -d 'Delete installed images'
complete -x -c sbx -n '__fish_seen_subcommand_from image; and __fish_seen_subcommand_from update delete; and test (__fish_sbx_nargs) -ge 1' -a '(sbx image list 2>/dev/null | tail -n +2 | string replace -r " .*" "")' -d Image
complete -f -c sbx -n '__fish_seen_subcommand_from image; and __fish_seen_subcommand_from delete' -s f -l force -d 'Delete without asking'

# 'grant': its subcommand, then a sandbox
complete -x -c sbx -n '__fish_seen_subcommand_from grant; and test (__fish_sbx_nargs) = 0' -a list -d 'List grants'
complete -x -c sbx -n '__fish_seen_subcommand_from grant; and test (__fish_sbx_nargs) = 0' -a revoke -d 'Revoke grants'
complete -x -c sbx -n '__fish_seen_subcommand_from grant; and test (__fish_sbx_nargs) = 0' -a edit -d 'Edit grants'
complete -x -c sbx -n '__fish_seen_subcommand_from grant; and test (__fish_sbx_nargs) = 1' -a '(__fish_sbx_sandboxes)' -d Sandbox

# 'enter': a running sandbox or PID, then the command and its arguments
complete -x -c sbx -n '__fish_seen_subcommand_from enter; and test (__fish_sbx_nargs) = 0' -a '(__fish_sbx_running)'
complete -x -c sbx -n '__fish_seen_subcommand_from enter; and test (__fish_sbx_nargs) = 1' -a '(__fish_complete_command)'
