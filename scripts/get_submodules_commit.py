#!/usr/bin/env python3
# coding: utf-8

import subprocess

# In case the current workspace has changes
def Remove_special_characters(seq):
    seq_type = type(seq)
    return seq_type().join(filter(seq_type.isalnum, seq))

def Get_git_submodule_status():
    try:
        # Run the shell command
        result = subprocess.run(
            ["git", "submodule", "status"],  # Command as a list
            capture_output=True,             # Capture stdout and stderr
            text=True,                       # Decode output as text
            check=True                       # Raise exception if command fails
        )
        # Return the output
        return result.stdout.strip().split('\n') # Strip extra whitespace and separate using \n
    except subprocess.CalledProcessError as e:
        # Handle errors (e.g., not a git repository)
        print(f"Error: {e.stderr}")
        return None

# Should be called from the main repository!
if __name__ == "__main__":
    submodule_status = Get_git_submodule_status()
    
    submodules_commit_list = list()
    for status in submodule_status:
        submodule_commit, submodule_name, submodule_branch = status.split(maxsplit=2)
        submodule_name = submodule_name.replace('-', '_') # Because docker compose do not handle '-'

        submodule_commit_string = submodule_name + "_commit=" + Remove_special_characters(submodule_commit) + "\n"
        submodules_commit_list.append(submodule_commit_string)

    with open(".env", "w") as f:
        f.writelines(submodules_commit_list)
