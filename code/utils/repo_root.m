function path = repo_root()
current_dir = fileparts(mfilename('fullpath'));
path = fileparts(fileparts(current_dir));
end